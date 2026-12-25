extends SceneTree
## Render each imported mesh in isolation under a key and rim light. One
## optional unmodified capture per view. --headless checks GLB structure.

const OUTPUT := "res://../build/gauntlet/relics"
const SPECS := [
	["iron_loop", 3.42, Vector3(-.34,.25,0)],
	["astrolabe", 5.22, Vector3(0,.37,0)],
]
const POSTS := [
	["supply_chest", 2.02, Vector3(-.217,.403,.039)],
	["lean_to", 5.27, Vector3(.0,1.49,.0)],
	["watchtower", 20.70, Vector3(.0,9.,.0)],
	["windrag", 5.55, Vector3(.0,-2.34,.0)],
	["waylight", 3.12, Vector3(.36,1.32,.0)],
	["guardrail", 2.96, Vector3(.0,.64,.05)],
]
const LOOKOUTS := [
	["alarm_bell", 3.68, Vector3(.03,1.55,.0)],
	["wind_vane", 3.83, Vector3(.05,1.59,.0)],
	["rope_winch", 1.69, Vector3(-.035,.41,.0)],
]
const Finish := preload("res://scripts/outpost_finish.gd")
const RIDGE := [
	["fir",12.04,Vector3(.0,4.86,.0)],
	["crooked_fir",12.69,Vector3(.0,4.82,.0)],
	["bluff",66.,Vector3(.0,-17.,.0)],
	["watch_rock",101.,Vector3(8.,-28.,.0)],
]
const VIEWS := [Vector3(.01,.04,1.),Vector3(.76,.18,.84),Vector3(-.23,-.17,-1.)]
const SHADER := preload("res://shaders/iron.gdshader")


func _initialize():
	_review.call_deferred()


func _review():
	var dir := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("beb7a7")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4dafa")
	env.ambient_light_energy = .43
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var key := DirectionalLight3D.new()
	root.add_child(key)
	key.rotation_degrees = Vector3(-43,-36,0)
	key.light_color = Color("fff2d5")
	key.light_energy = 2.
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 35.
	var edge := DirectionalLight3D.new()
	root.add_child(edge)
	edge.light_color = Color("fff1cf")
	edge.rotation_degrees = Vector3(-18,149,0)
	edge.light_energy = 1.58
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var specs := SPECS
	var lookouts := "--lookouts" in OS.get_cmdline_user_args()
	var standards := "--standards" in OS.get_cmdline_user_args()
	if standards or lookouts or "--outpost" in OS.get_cmdline_user_args():
		specs = LOOKOUTS if lookouts else POSTS
		if standards:
			specs = []
			for mark in Finish.MARKS:
				specs.append([mark[0],5.22,Vector3(.0,-2.1,.0),specs.size()])
		material = Finish.new()
		material.set_shader_parameter("dusk",.7)
	elif "--ridge" in OS.get_cmdline_user_args():
		specs = RIDGE
		key.directional_shadow_max_distance = 183.
	material.set_shader_parameter("wind",0.)
	root.msaa_3d = Viewport.MSAA_4X
	for spec in specs:
		var prop: Node3D
		if specs==RIDGE:
			var ridge := preload("res://scripts/ridge.gd").new()
			root.add_child(ridge)
			ridge.needles.set_shader_parameter("wind",.0)
			ridge.water.set_shader_parameter("stream",.0)
			match spec[0]:
				"bluff": ridge.bluff(Vector3.ZERO,.0,1.)
				"watch_rock": ridge.outcrop(Vector3.ZERO,.0,1.)
				"fir": ridge.piece(ridge.FIR,ridge.needles,Vector3.ZERO)
				"crooked_fir": ridge.piece(ridge.CROOK,ridge.needles,Vector3.ZERO)
			prop = ridge
		else:
			var filename: String = "windrag" if standards else spec[0]
			prop = load("res://assets/models/%s.glb" % filename).instantiate()
			root.add_child(prop)
			var meshes := prop.find_children("*","MeshInstance3D",true,false)
			if lookouts and (meshes.size()!=1 or meshes[0].mesh.get_surface_count()!=1):
				push_error("%s must use one painted surface for the whole model." % spec[0])
				quit(1)
				return
			var piece := meshes[0] as MeshInstance3D
			piece.material_override = material
			if standards:
				Finish.paint(piece,spec[3])
				piece.set_instance_shader_parameter("hem",Vector2(.13,1.11))
			piece.set_instance_shader_parameter("phase",.6)
		if spec[0] in ["lean_to","waylight","alarm_bell","wind_vane"]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(-.802,1.341,.852) if spec[0]=="lean_to" else Vector3(.79,1.71,.0)
			lamp.light_color = Color("ffb052")
			lamp.light_energy = 1.4
			lamp.omni_range = 2.84
			prop.add_child(lamp)
		var center: Vector3 = spec[2]
		camera.size = spec[1]
		for i in VIEWS.size():
			var offset: Vector3 = VIEWS[i]
			if specs==POSTS:
				offset.y = .29 if i==1 else .099
			if lookouts:
				if i==1:
					offset.x = -.76
				offset.y = .44 if i==1 else .12
			if specs==RIDGE:
				offset.y = .34 if i==1 else .096
			camera.position = center+offset*maxf(6.,camera.size)
			camera.look_at(center)
			camera.reset_physics_interpolation()
			for j in 4:
				await process_frame
				if DisplayServer.get_name()!="headless":
					RenderingServer.force_draw(false)
			if DisplayServer.get_name()=="headless":
				continue
			var image := root.get_texture().get_image()
			var file := dir.path_join("%s-%d.png" % [spec[0], i])
			if image.save_png(file) != OK:
				push_error("Could not save "+file)
				quit(1)
				return
			print(file)
		prop.free()
	print("Model review passed across ",specs.size()*VIEWS.size()," views.")
	quit()
