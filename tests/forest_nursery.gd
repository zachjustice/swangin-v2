extends SceneTree
## Standalone material and silhouette check for the small understory meshes.
const Plants := preload("res://scripts/forest_plants.gd")
const Oak := preload("res://scripts/forest_tree.gd")
const Forest := preload("res://scripts/forest.gd")
const OUTPUT := "res://../build/forest/nursery"
const MODELS := [["fern", "ivy", "grass", "reed", "tuft", "soil"], ["duff", "oak", "crown"]]


func _initialize():
	render.call_deferred()


func render():
	var kit := Plants.new()
	var tree := Oak.new()
	tree.rng.seed = 42
	tree._bouquet(Vector3.ZERO, Vector3.BACK, 1.3, 6, true)
	var oak := Forest.material(Forest.LEAVES, {"spray": preload("res://assets/forest/oak.png")})
	oak.set_shader_parameter("wind", .0)
	kit.models.oak = tree.broad.surface(oak)
	tree._bouquet(Vector3.ZERO, Vector3.BACK, 2.8, 8, false)
	var crown := Forest.material(Forest.LEAVES, {"spray": Forest.CLUSTER})
	crown.set_shader_parameter("wind", .0)
	kit.models.crown = tree.crown.surface(crown)
	tree.free()
	var dir := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("687582")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d3e4ff")
	env.ambient_light_energy = .49
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.
	var key := DirectionalLight3D.new()
	root.add_child(key)
	key.rotation_degrees = Vector3(-44, 32, 0)
	key.light_color = Color("ffefd2")
	key.light_energy = .89
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 21
	var fill := DirectionalLight3D.new()
	root.add_child(fill)
	fill.rotation_degrees = Vector3(-18, 153, 0)
	fill.light_color = Color("ffe6a3")
	fill.light_energy = 1.63
	kit.material.set_shader_parameter("wind", 0.)
	root.msaa_3d = Viewport.MSAA_4X
	var views := [
		Vector3(.0, .12, 1.),
		Vector3(.95, -.22, .63),
		Vector3(-.48, .62, -.69),
	]
	for i in views.size() * MODELS.size():
		var models: Array = MODELS[i / views.size()]
		camera.position = views[i % views.size()] * 12.
		camera.look_at(Vector3.ZERO)
		camera.reset_physics_interpolation()
		var display := Node3D.new()
		root.add_child(display)
		for j in models.size():
			var label: String = models[j]
			var mesh: Mesh = kit.models[label]
			var box := mesh.get_aabb()
			var obj := MeshInstance3D.new()
			obj.mesh = mesh
			display.add_child(obj)
			var size := 2.06 / box.size[box.size.max_axis_index()]
			if label in ["duff", "soil"]:
				# Reject an edge-on camera for flat ground cover.
				obj.rotation = [Vector3(.5, .0, .0), Vector3(.78, -.11, -.81), Vector3(.0, .31, .0)][
					i % 3
				]
			obj.scale = Vector3.ONE * size
			obj.position = (
				camera.basis * Vector3((j % 3 - 1) * 2.77, (.5 - j / 3) * 2.41, 0)
				- obj.basis * box.get_center()
			)
		for frame in 4:
			await process_frame
			RenderingServer.force_draw(false)
		var path := dir.path_join("plants-%d.png" % i)
		var image := root.get_texture().get_image()
		if image.save_png(path) != OK:
			quit(1)
			return
		print(path)
		display.free()
	quit()
