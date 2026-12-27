extends CompositorEffect
## Transparent cues like the flight path have no velocity of their own.
## Blur the opaque scene first so they never inherit the motion behind them.

const SHADER := preload("res://shaders/motion_blur.glsl")
const FORMAT := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT

var _device: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID
var _cut := true


func _init():
	_device = RenderingServer.get_rendering_device()
	if not _device or RenderingServer.get_current_rendering_method() != "forward_plus":
		enabled = false
		return
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	needs_motion_vectors = true
	RenderingServer.call_on_render_thread(_prepare)


func _prepare():
	_shader = _device.shader_create_from_spirv(SHADER.get_spirv(), "Motion blur")
	if _shader.is_valid():
		_pipeline = _device.compute_pipeline_create(_shader)
		_sampler = _device.sampler_create(RDSamplerState.new())
	if not _pipeline.is_valid() or not _sampler.is_valid():
		enabled = false
		push_warning("Motion blur unavailable on this renderer.")


func _notification(what):
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_device):
		# Shader dependents (pipeline and uniform sets) are released together.
		if _shader.is_valid():
			_device.free_rid(_shader)
		if _sampler.is_valid():
			_device.free_rid(_sampler)


func reset():
	# Order camera cuts with the draws queued on the rendering thread.
	if _device:
		RenderingServer.call_on_render_thread(_mark_cut)


func _mark_cut():
	_cut = true


func _binding(slot: int, texture: RID, sampled: bool) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.binding = slot
	if sampled:
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		uniform.add_id(_sampler)
	else:
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform.add_id(texture)
	return uniform


func _render_callback(stage: int, data: RenderData):
	if stage != EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT or not _pipeline.is_valid():
		return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or not buffers.has_texture(&"render_buffers", &"velocity"):
		return
	var size := buffers.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return
	# Owned by the viewport and automatically recreated on resize or AA changes.
	if not buffers.has_texture(&"motion_blur", &"result"):
		if buffers.get_texture_format(&"render_buffers", &"color").format != FORMAT:
			return
		buffers.create_texture(&"motion_blur", &"result", FORMAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
				RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
		_cut = true
	if _cut:
		_cut = false
		return
	var result := buffers.get_texture(&"motion_blur", &"result")
	if not result.is_valid():
		return
	for view in buffers.get_view_count():
		var bindings := UniformSetCacheRD.get_cache(_shader, 0, [
			_binding(0, buffers.get_color_layer(view), false),
			_binding(1, result, false),
			_binding(2, buffers.get_depth_layer(view), true),
			_binding(3, buffers.get_velocity_layer(view), true),
		])
		if not bindings.is_valid():
			continue
		var list := _device.compute_list_begin()
		_device.compute_list_bind_compute_pipeline(list, _pipeline)
		_device.compute_list_bind_uniform_set(list, bindings, 0)
		for pass_index in 2:
			if pass_index == 1:
				_device.compute_list_add_barrier(list)
			var params := PackedInt32Array([size.x, size.y, pass_index, 0]).to_byte_array()
			_device.compute_list_set_push_constant(list, params, params.size())
			_device.compute_list_dispatch(list, ceili(size.x/8.), ceili(size.y/8.), 1)
		_device.compute_list_end()
