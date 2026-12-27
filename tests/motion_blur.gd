extends SceneTree
## Compare identical final poses after moving a striped wall or the camera.
## Keep a green post between them to catch colour leaking across depth edges.

const MotionBlur := preload("res://scripts/motion_blur.gd")
var failed := false


func _initialize():
	run.call_deferred()


func plane(width: float, z: float, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width,20.)
	instance.mesh = quad
	instance.position.z = z
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	instance.material_override = paint
	root.add_child(instance)
	return instance


func draw():
	await process_frame
	RenderingServer.force_draw(false)


func compare(reference: Image, motion: bool, label: String):
	var image := root.get_texture().get_image()
	var changed := 0
	var spill := .0
	var y := image.get_height()/2
	for x in image.get_width():
		var before := reference.get_pixel(x,y)
		var after := image.get_pixel(x,y)
		changed += int(absf(before.r-after.r)>.01)
		spill = maxf(spill,absf((before.g-before.r)-(after.g-after.r)))
	# Only the green post and the magenta cue have G != R.
	if spill>.01 or (changed<image.get_width()/8 if motion else image.get_data()!=reference.get_data()):
		failed = true
		push_error("%s: %d pixels changed, %.3f colour spill"%[label,changed,spill])


func run():
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		push_error("Motion blur review needs a Forward+ display")
		quit(1)
		return
	# Isolate the velocity pass from temporal history and interpolation.
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.use_taa = false
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var camera := Camera3D.new()
	var blur := MotionBlur.new()
	camera.compositor = Compositor.new()
	camera.compositor.compositor_effects = [blur]
	root.add_child(camera)
	var wall := plane(20.,-5.,Color.WHITE)
	plane(.75,-2.,Color.GREEN)
	# This narrow mark uses the transparent pass like the swing trace.
	# It should stay crisp even when the wall behind it moves.
	# A plain patch avoids mixing stripes into the cue when upscaling.
	var patch := plane(.6,-2.5,Color.WHITE)
	patch.position.x = -1.
	patch.reparent(wall)
	var cue := plane(.03,-1.8,Color.MAGENTA)
	cue.position.x = -.7
	cue.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var stripes := Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	stripes.fill(Color.BLACK)
	for x in range(0,128,8):
		stripes.fill_rect(Rect2i(x,0,4,128),Color.WHITE)
	var paint := wall.material_override as StandardMaterial3D
	paint.albedo_texture = ImageTexture.create_from_image(stripes)
	paint.uv1_scale = Vector3(8,8,1)
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for scale in [1.,.73]:
		root.scaling_3d_scale = scale
		for i in 5:
			await draw()
		var reference := root.get_texture().get_image()
		for moving: Node3D in [wall,camera]:
			moving.position.x = -.46
			await draw()
			moving.position.x = 0.
			await draw()
			compare(reference,true,"Moving "+moving.get_class())
			await draw()
			compare(reference,false,"At rest")
		camera.position.x = .46
		await draw()
		blur.reset()
		camera.position.x = .0
		await draw()
		compare(reference,false,"Camera cut")
	print("Motion blur review ", "failed" if failed else "passed")
	quit(int(failed))
