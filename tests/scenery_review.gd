extends SceneTree
## Repeatable camera set for the live arena. Save unmodified game renders.

const Grove := preload("res://scripts/grove.gd")
const Chase := preload("res://scripts/chase.gd")
const OUTPUT := "res://../build/gauntlet/scenery"
var arena := Grove.new()
var camera := Camera3D.new()
var folder := ProjectSettings.globalize_path(OUTPUT)
var failed := false


func _initialize():
	capture.call_deferred()


func shot(title: String, pos: Vector3, angle: Vector3, fov: float):
	camera.fov = fov
	camera.position = pos
	camera.rotation = angle
	camera.reset_physics_interpolation()
	for i in 6:
		await process_frame
		RenderingServer.force_draw(false)
	var result := root.get_texture().get_image().save_png(folder.path_join(title+".png"))
	print(title," draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if result!=OK:
		failed = true
		push_error("Could not save "+title)


func view(title: String, eye: Vector3, target: Vector3, fov: float):
	await shot(title,eye,Basis.looking_at(target-eye).get_euler(),fov)


func capture():
	if DisplayServer.get_name()=="headless":
		push_error("Use a renderer with a display for visual reviews.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.add_child(arena)
	root.add_child(camera)
	camera.far = 1200.
	camera.near = .074
	var angle := Vector3(Chase.PITCH,Chase.YAW,.0)
	var basis := Basis.from_euler(angle)
	var at: Vector3 = Grove.STATIONS[0]+Vector3.UP*Chase.EYE+basis.x*Chase.SHOULDER+basis.z*Chase.ARM
	await shot("opening",at,angle,Chase.LENS)
	for i in arena.outposts.banners.size():
		var cloth := arena.outposts.banners[i].cloth
		var facing := cloth.basis.z.normalized()
		var fly := cloth.position + Vector3.DOWN * 1.65
		await view("signal%d"%i,fly+facing*6.+Vector3.RIGHT*2.8+Vector3.UP*.88,fly,56.)
	if "--quick" in OS.get_cmdline_user_args():
		quit(1 if failed else 0)
		return
	# Match the wide and close views used to review the playable map.
	await view("above",Vector3(30,54,0),Vector3(-4,4,0),46.)
	await view("tilt",Vector3(48,27,0),Vector3(-6,5,0),48.)
	await view("face",Vector3(44,7,5),Vector3(-5,7,0),48.)
	await view("launch",Vector3(1,2,25),Vector3(0,6,0),69.)
	await view("fork",Vector3(2,6,2),Vector3(-3,5,-18),70.)
	await view("dive",Vector3(0,-9,12),Vector3(-4,3,-5),78.)
	await shot("high",Vector3(4.36,9.2,11.7),Vector3(-.39,.07,.0),66.)
	await shot("ravine",Vector3(.8,-5.4,3.),Vector3(-.23,-.53,.0),65.)
	await shot("flight",Vector3(-2.9,3.04,14.7),Vector3(-.089,-.29,.0),62.)
	await shot("sunward",Vector3(13.,1.45,-7.),Vector3(.11,-.555,.0),61.)
	await shot("canopy",Vector3(4.,6.,6.),Vector3(1.04,.38,.0),68.)
	for i in range(1,Grove.STATIONS.size()):
		var station: Vector3 = Grove.STATIONS[i]
		var yaw := atan2(station.x,station.z)
		var eye := Vector3(.31,1.76,.62)
		await shot("deck%d"%i,station+eye.rotated(Vector3.UP,yaw),Vector3(.10,yaw,0),60.)
	await view("gorge",Vector3(.0,-4.,.0),Vector3(18.,-15.,-35.),63.)
	await view("watch",Vector3(4.,2.5,-28.4),Grove.Ridge.WATCH + Vector3.UP*4.,51.)
	var stream := arena.ridge._watch_rock.to_global(Vector3(15.,-26.,14.))
	await view("falls",stream+Vector3(-10.,2.8,32.),stream,42.)
	await view("falls3q",stream+Vector3(-22.,5.2,15.),stream,45.)
	await view("fallsTop",stream+Vector3(-4.7,23.,19.),stream,48.)
	await view("railing",Vector3(1.5,1.76,23.41),Vector3(3.86,.62,24.71),50.)
	await view("railingOut",Vector3(7.2,1.22,23.),Vector3(3.86,.61,24.71),42.)
	await view("north",Vector3(9.31,8.8,8.87),Vector3(2.52,1.09,-21.6),42.)
	await view("chest",Vector3(1.83,1.52,-22.37),Grove.STATIONS[1]+Grove.Outposts.BOX+Vector3.UP*.84,48.)
	for i in 4:
		arena.valley.set_light(i,true)
		await shot("light%d"%i,Vector3(1.23,3.8,15.6),Vector3(-.083,-.127,.0),62.)
	arena.valley.set_light(2,true)
	await shot("opening2",at,angle,Chase.LENS)
	await view("twilight",Vector3(-3.7,3.45,-4.7),Vector3(-15.,1.56,-13.),56.)
	await view("fall",Vector3(-14.,-8.3,9.8),Vector3(1.,-10.,-4.),68.)
	await view("gorge2",Vector3(.0,-4.,.0),Vector3(18.,-15.,-35.),63.)
	await view("watch2",Vector3(4.,2.5,-28.4),Grove.Ridge.WATCH + Vector3.UP*4.,51.)
	await view("chest2",Vector3(1.83,1.52,-22.37),Grove.STATIONS[1]+Grove.Outposts.BOX+Vector3.UP*.84,48.)
	await view("hillside",Vector3(4.06,3.33,-9.12),Vector3(.0,2.,-22.),54.)
	await view("vault",Vector3(2.,6.,-4.),Vector3(12.,4.,-13.),65.)
	quit(1 if failed else 0)
