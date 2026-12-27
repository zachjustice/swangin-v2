extends Node3D
## Blend sky, haze and key light smoothly to keep ropes and rivals readable.

signal lighting(haze: Color, energy: float, phase: Vector3)

const SKY := preload("res://shaders/aerie.gdshader")
const LIGHT := [
	[Color("ffebc5"),1.26,Color("d5e6ee"),.76,Color("a5cfc9"),1.,Vector3(-41.,143.,0.),Color("ffe4be"),Vector3.ZERO],
	[Color("ffb774"),1.23,Color("efd1d7"),.77,Color("f0b995"),.91,Vector3(-19.,152.,0.),Color("ffc9ac"),Vector3(1.,.0,.0)],
	[Color("bfddff"),.84,Color("a4bada"),.79,Color("759abe"),.61,Vector3(-18.63,189.32,0.),Color("95beee"),Vector3(.0,1.,.0)],
	[Color("fff1bb"),1.09,Color("d7eeee"),.8,Color("b7ddd1"),.98,Vector3(-24.,131.,0.),Color("c1ece1"),Vector3(.0,.0,1.)]
]

var environment := Environment.new()
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var sky := ShaderMaterial.new()
var rim := DirectionalLight3D.new()
var key := DirectionalLight3D.new()
var shafts := ShaderMaterial.new()
var mood := 0
var _colors: Array = LIGHT[0].duplicate()
var _tween: Tween
var _portrait := .0


func _ready():
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sky.shader = SKY
	sky.set_shader_parameter("high_sun",preload("res://assets/sky/high_sun.exr"))
	sky.set_shader_parameter("low_sun",preload("res://assets/sky/low_sun.exr"))
	sky.set_shader_parameter("ridge",preload("res://assets/sky/ridge.png"))
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	# The sun moves throughout each crossing. Filter a small cubemap on
	# changes only, with no camera position or time input in the sky shader.
	environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_256
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = .78
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ssr_enabled = true
	environment.ssr_max_steps = 24
	environment.ssr_depth_tolerance = .18
	# Resolve small moving contacts between boots, ropes and planks. The
	# deck atlas and cascaded sun shadows cover offscreen occluders.
	environment.ssao_enabled = true
	environment.ssao_radius = .52
	environment.ssao_intensity = 1.65
	environment.ssao_power = 1.36
	environment.ssao_detail = .65
	environment.ssao_light_affect = .22
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 5.5
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_intensity = .19
	environment.glow_hdr_threshold = 1.05
	environment.glow_hdr_scale = .92
	environment.glow_bloom = .025
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# Keep the nearest flight and the next bough legible against the mist.
	environment.fog_depth_begin = 16.
	environment.fog_depth_end = 145.
	environment.fog_depth_curve = 1.42
	environment.fog_density = .90
	environment.fog_sun_scatter = .16
	environment.fog_aerial_perspective = .22
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 1.1
	sun.directional_shadow_max_distance = 66.
	sun.directional_shadow_split_1 = .125
	sun.directional_shadow_split_2 = .295
	sun.directional_shadow_split_3 = .545
	sun.directional_shadow_fade_start = .85
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	fill.rotation_degrees = Vector3(-31.,-31.,0.)
	add_child(fill)
	key.light_cull_mask = 2
	rim.light_cull_mask = 2
	key.rotation_degrees = Vector3(-28.,-40.,0.)
	rim.rotation_degrees = Vector3(-19.,115.,0.)
	add_child(key)
	add_child(rim)
	_sunbreak()
	set_light(0,true)


func set_light(index: int, immediate := false):
	mood = index
	if _tween and _tween.is_valid():
		_tween.kill()
	if immediate:
		_blend(1.,_colors.duplicate())
		return
	_tween = create_tween()
	_tween.tween_method(_blend.bind(_colors.duplicate()),.0,1.,2.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _blend(t: float, start: Array):
	for i in _colors.size():
		_colors[i] = lerp(start[i],LIGHT[mood][i],t)
	sun.light_color = _colors[0]
	sun.light_energy = _colors[1]
	environment.ambient_light_color = _colors[2]
	environment.ambient_light_energy = _colors[3]
	environment.fog_light_color = _colors[4]
	environment.fog_light_energy = _colors[5]
	sun.rotation_degrees = _colors[6]
	fill.light_color = _colors[7]
	fill.light_energy = .09
	_actor_light()
	var shades: Vector3 = _colors[8]
	environment.tonemap_exposure = .68+.2*shades.y
	var opening := sun.transform.basis.z
	sky.set_shader_parameter("light",shades)
	sky.set_shader_parameter("sun",opening)
	shafts.set_shader_parameter("sunlight",opening)
	shafts.set_shader_parameter("moon",shades.y)
	shafts.set_shader_parameter("gain",.15-.11*shades.y+.08*shades.x)
	shafts.set_shader_parameter("tint",sun.light_color)
	lighting.emit(environment.fog_light_color,environment.fog_light_energy,shades)


func portrait(t: float):
	if _portrait!=t:
		_portrait = t
		_actor_light()


func _actor_light():
	var shades: Vector3 = _colors[8]
	var soft := fill.light_color.lerp(Color.WHITE,.22).lerp(Color("ffe6ce"),.48*shades.y)
	var window := Color("f6f4fa").lerp(Color("ffecd3"),shades.y)
	var side := Vector3(-32.+shades.y*3.,-69.+shades.y*6.,.0)
	key.rotation_degrees = Vector3(-28.,-40.,.0).lerp(side,_portrait)
	key.light_color = soft.lerp(window,_portrait)
	key.light_energy = lerpf(.15+.31*shades.y,.34+.41*shades.y,_portrait)
	var edge := sun.light_color.lerp(Color.WHITE,.1).lerp(Color("99ccff"),shades.y*.71)
	rim.light_color = edge.lerp(Color("ffdbad").lerp(Color("9bc1fc"),shades.y),_portrait)
	rim.light_energy = lerpf(.1+.16*shades.y,.19+.21*shades.y,_portrait)
	rim.rotation_degrees = Vector3(-19.+_portrait,115.+11.*_portrait,.0)


func _sunbreak():
	var effect := MeshInstance3D.new()
	shafts.shader = preload("res://shaders/sunbreak.gdshader")
	shafts.render_priority = 80
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2,2)
	effect.mesh = mesh
	effect.material_override = shafts
	effect.name = "Shafts"
	effect.extra_cull_margin = 16384
	effect.ignore_occlusion_culling = true
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(effect)
