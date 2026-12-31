extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Flight := preload("res://scripts/sunreach_pass.gd")
const CaptureInput := preload("../tests/capture_input.gd")
var world: Canopy
var out := "res://../build/evidence/sunreach-pair/"
var frame := 457
var size := Vector2i(3840,2160)
var flight := []


func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var dims := arg.trim_prefix("--size=").split("x")
			size = Vector2i(int(dims[0]),int(dims[1]))
		if arg.begins_with("--frame="):
			frame = int(arg.trim_prefix("--frame="))
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	out = ProjectSettings.globalize_path(out)
	if DirAccess.make_dir_recursive_absolute(out)!=OK or frame<0 or frame>=Flight.FRAMES:
		push_error("Invalid Sunreach output or frame")
		quit(1)
		return
	play.call_deferred()


func play():
	seed(47)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size = Vector2i(1280,720)
	world = load("res://scenes/main.tscn").instantiate()
	world.controller.playback = true
	root.add_child(world)
	current_scene = world
	var gate := CaptureInput.new()
	root.add_child(gate)
	gate.set_process(true)
	world.hud.hide()
	world.session.player.tuning.current_path = false
	if world.sounds:
		world.sounds.set_music(false)
	var input := Flight.new(root,world)
	var hero := world.session.player
	for i in 60:
		await physics_frame
	for i in frame+1:
		if i==maxi(0,frame-12):
			root.content_scale_size = size
		flight.append([hero.global_position,hero.velocity,hero.swing_pivot,world.camera.global_transform,world.camera.fov])
		input.circuit(i)
		if i<frame:
			await physics_frame
	await RenderingServer.frame_post_draw
	capture()


func matched(clay: bool) -> bool:
	var rig := world.rigs[0]
	var rope := world.lines[0].rope
	var tree := world.arena as Canopy.Sunreach
	flight.append([tree.skyline.SUN,tree.skyline.breeze,world.camera.get_camera_transform(),
			rig.get_global_transform_interpolated(),rope.global_transform,size])
	for i in rig.skeleton.get_bone_count():
		flight.append(rig.skeleton.get_bone_global_pose(i))
	var path := out.path_join("Flight.bin")
	var data := var_to_bytes(flight)
	if clay:
		return FileAccess.get_file_as_bytes(path)==data
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(data)
	file.close()
	return true


func capture():
	var tree := world.arena as Canopy.Sunreach
	var hero := world.session.player
	var rope := world.lines[0].rope
	if not tree or not hero.hooked or not hero.is_visible_in_tree() or not rope.is_visible_in_tree():
		push_error("Expected the ranger mid-swing in Sunreach")
		world.shutdown(1)
		return
	print("Tick ",frame,"  ranger ",hero.position,"  speed ",hero.velocity.length(),
			"  swing pivot ",hero.swing_pivot,"  eye ",world.camera.global_transform,"  FOV ",world.camera.fov,
			"  sun ",tree.skyline.SUN.normalized(),"  wind ",tree.skyline.breeze)
	var hand := world.rigs[0].interpolated_hand()
	if hand.distance_to(rope.global_position-rope.global_basis.y*.5)>.002:
		push_error("Line is detached from the hand")
		world.shutdown(1)
		return
	var clay := "--clay" in OS.get_cmdline_user_args()
	if not matched(clay):
		push_error("Could not verify the matched flight and pose")
		world.shutdown(1)
		return
	var image := root.get_texture().get_image()
	var path := out.path_join("Clay.png" if clay else "Cel.png")
	if image.get_size()!=size or image.save_png(path)!=OK:
		push_error("Could not save "+path+" at "+str(size)+", viewport "+str(image.get_size()))
		world.shutdown(1)
		return
	print(path," ",size)
	world.shutdown()
