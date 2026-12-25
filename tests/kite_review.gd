extends SceneTree
## Inspect the deformation shader and the imported raptor together.

const SOURCE := preload("res://assets/models/red_kite.glb")
const DIR := "res://../build/gauntlet/kite"
const VIEWS := [
	[Vector3(.0,1.,.01),2.23,.0,.0],
	[Vector3(.71,.41,-.67),1.86,.0,.0],
	[Vector3(.0,-1.,-.01),2.23,.0,.0],
	[Vector3(.01,.13,-1.),2.18,.0,.0],
	[Vector3(1.,.1,-.058),1.78,.37,.79],
	[Vector3(.56,.36,.89),2.02,2.61,.78],
]

func _initialize():
	render.call_deferred()


func render():
	var folder := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(folder)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c2b4ac")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d7e4f3")
	env.ambient_light_energy = .58
	root.add_child(world)
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-41,-48,0)
	key.light_color = Color("ffecd3")
	key.light_energy = 2.1
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 5.
	key.shadow_bias = .044
	key.shadow_normal_bias = .53
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-22.,145,.0)
	rim.light_color = Color("ffede0")
	rim.light_energy = 1.42
	root.add_child(rim)
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(48,157,.0)
	bounce.light_color = Color("ffeee3")
	bounce.light_energy = .98
	root.add_child(bounce)
	var kite := SOURCE.instantiate()
	var bird := kite.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var plumage := ShaderMaterial.new()
	plumage.shader = preload("res://shaders/kite.gdshader")
	bird.material_override = plumage
	bird.lod_bias = 32.
	root.add_child(kite)
	for i in VIEWS.size():
		var view: Array = VIEWS[i]
		bird.set_instance_shader_parameter("stroke",view[3])
		bird.set_instance_shader_parameter("beat",view[2])
		camera.position = view[0]*3.2+Vector3(.0,.0,.008)
		camera.look_at(Vector3(.0,.0,.008))
		camera.size = view[1]
		if i==4:
			camera.position.y += .311
		if i==5:
			camera.position.y -= .252
		camera.reset_physics_interpolation()
		for j in 5:
			await process_frame
		if DisplayServer.get_name()!="headless":
			RenderingServer.force_draw(false)
			var capture := root.get_texture().get_image()
			if capture.save_png(folder.path_join("kite-%d.png"%i))!=OK:
				quit(1)
				return
	print("Red kite checked across ",VIEWS.size()," views.")
	quit()
