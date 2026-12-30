extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const CaptureInput := preload("../tests/capture_input.gd")
const DRILLS := [
	["limb",0,0.,.0,72],
	["exterior",0,0.,.0,102],
	["hollow",0,0.,.0,208],
	["landing",1,PI,deg_to_rad(8.),235],
]
const HOLD := 48
var world: Canopy
var pad: Playback
var observer := Camera3D.new()
var caption := Label.new()
var trace: FileAccess
var line_frames := 0
var line_error := .0
var hero: Canopy.Duel.Climber
var out := "res://../build/evidence/sunreach-scale/current"


func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	play.call_deferred()


func play():
	seed(47)
	out = ProjectSettings.globalize_path(out)
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	trace = FileAccess.open(out.path_join("route.csv"),FileAccess.WRITE)
	if not trace:
		quit(1)
		return
	trace.store_csv_line(["drill","tick","x","y","z","speed","ground","wall","roof","hook",
		"grip_x","grip_y","grip_z","bends","boot_gap","visible","face_px","eye_x","eye_y","eye_z"])
	world = load("res://scenes/main.tscn").instantiate()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(960,540)
	root.add_child(world)
	current_scene = world
	world.controller.playback = true
	world.session.player.tuning.current_path = false
	root.add_child(CaptureInput.new())
	root.add_child(observer)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 18.
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",22)
	caption.add_theme_color_override("font_shadow_color",Color.BLACK)
	caption.add_theme_constant_override("shadow_outline_size",8)
	if world.sounds:
		world.sounds.set_music(false)
		AudioServer.set_bus_mute(0,true)
	pad = Playback.new(root,world)
	hero = world.session.player
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.connect(check_line)
	for drill: Array in DRILLS:
		await replay(drill)
	trace.close()
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.disconnect(check_line)
		print("Rendered rope frames ",line_frames,", maximum attachment error ",line_error," m")
		if line_frames==0 or line_error>.002:
			push_error("Could not verify rope attachment in rendered frames")
			world.shutdown(1)
			return
	print("Sunreach scale replay complete: ",out)
	world.shutdown()


func replay(drill: Array):
	world.start(false)
	var perch: Vector3 = world.arena.spawn_points[drill[1]]
	hero.spawn(perch+Vector3.UP*.07)
	world.camera.start(false)
	world.camera.yaw = drill[2]
	world.camera.pitch = drill[3]
	var title := {"limb":"Broad limb","exterior":"Exterior swing","hollow":"Hollow transfer","landing":"Uphill landing"}
	caption.text = title[drill[0]]
	observer.position = perch+Vector3(2.1,2.65,5.7).rotated(Vector3.UP,drill[2])
	observer.look_at(perch+Vector3.UP*.85+Vector3.FORWARD.rotated(Vector3.UP,drill[2])*2.3)
	observer.fov = 69.
	if DisplayServer.get_name()!="headless":
		observer.make_current()
	for i in HOLD:
		await physics_frame
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(out.path_join(drill[0]+"-start.png"))
		world.camera.make_current()
	for tick: int in drill[4]:
		input(drill[0],tick)
		await physics_frame
		sample(drill[0],tick)
	pad.key(KEY_W,false)
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)


func input(drill: String, tick: int):
	match drill:
		"limb":
			if tick==0:
				pad.key(KEY_W,true)
			if tick==35:
				pad.key(KEY_W,false)
		"exterior":
			if tick==0:
				pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
				pad.press(KEY_T)
		"hollow":
			if tick==0:
				pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
				pad.press(KEY_Z)
			if tick in [99,160]:
				pad.press(KEY_W)
		"landing":
			match tick:
				0: pad.key(KEY_W,true)
				6:
					pad.key(KEY_W,false)
					pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
					pad.press(KEY_W)
				92: pad.press(KEY_W)
				192:
					pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
					pad.key(KEY_W,true)


func sample(drill: String, tick: int):
	var rig := world.rigs[0]
	var eye := world.camera
	var p := hero.position
	var a := hero.bends.grip(hero.anchor) if hero.hooked else Vector3.INF
	var sole := rig.landing_sole()
	var ground := world.session._ray(sole+Vector3.UP*.35,sole-Vector3.UP*.35) if sole.is_finite() else {}
	var boot_gap := sole.distance_to(ground.position) if ground else INF
	var visible := eye.hero_visible and not eye.is_position_behind(hero.chest()) and (
		eye.get_viewport().get_visible_rect().has_point(eye.unproject_position(hero.chest())))
	var face_px := eye.unproject_position(rig.interpolated_face()).distance_to(eye.unproject_position(p)) if visible else .0
	trace.store_csv_line(PackedStringArray([drill,tick,p.x,p.y,p.z,hero.velocity.length(),int(hero.grounded),
		int(hero.is_on_wall()),int(hero.is_on_ceiling()),int(hero.hooked),a.x,a.y,a.z,hero.bends.points.size(),
		boot_gap,int(visible),face_px,eye.position.x,eye.position.y,eye.position.z]))


func check_line():
	var tether := world.lines[0]
	var line := tether.rope
	if hero.hooked and line.is_visible_in_tree() and tether._time>.13:
		line_frames += 1
		var hand := world.rigs[0].interpolated_hand()
		line_error = maxf(line_error,hand.distance_to(line.position-line.basis.y*.5))
