extends SceneTree
## Six lower-valley views with the game’s lighting and procedurally planted slopes.

const Basin := preload("res://scripts/basin.gd")
const Valley := preload("res://scripts/valley.gd")
const OUTPUT := "res://../build/gauntlet"
const VIEWS := [
	[Vector3(1,2,17), Vector3(-3,-35,-23), 0],
	[Vector3(-17,-8,-9), Vector3(29,-34,9), 0],
	[Vector3(-10,36,-41), Vector3(0,-53,-21), 0],
	[Vector3(33,-8,12), Vector3(-10,-38,-21), 1],
	[Vector3(.5,-6,-12), Vector3(-10,-41,17), 2],
	[Vector3(.26,-14,10), Vector3(-12,-37,-35), 3],
]


func _initialize():
	shoot.call_deferred()


func shoot():
	var basin := Basin.new()
	var light := Valley.new()
	var camera := Camera3D.new()
	root.add_child(light)
	root.add_child(basin)
	root.add_child(camera)
	var folder := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(folder)
	basin.build()
	basin.seal()
	light.lighting.connect(basin.weather)
	camera.fov = 62.
	for i in VIEWS.size():
		var view: Array = VIEWS[i]
		light.set_light(view[2],true)
		camera.position = view[0]
		camera.look_at(view[1])
		camera.reset_physics_interpolation()
		for j in 18:
			await process_frame
		if DisplayServer.get_name()=="headless":
			continue
		RenderingServer.force_draw(false)
		var image := root.get_texture().get_image()
		if image.save_png(folder.path_join("basin%d.png"%i))!=OK:
			push_error("Basin sheet write failed")
			quit(1)
			return
	quit()
