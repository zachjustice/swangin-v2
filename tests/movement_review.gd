extends SceneTree
## godot --path game --no-focus --fixed-fps 60 --disable-render-loop --audio-driver Dummy --resolution 1280x720 --script ../tests/movement_review.gd -- --no-save
## Append --flight, --brake, --impact or --climb. Add --game-only to skip external views.

const Canopy := preload("res://scripts/canopy.gd")
const CaptureInput := preload("./capture_input.gd")
const Playback := preload("res://scripts/playback.gd")
const SwingPath := preload("res://scripts/swing_path.gd")
const Mode := Canopy.Duel.Climber.SurfaceGrip.Mode
const OUTPUT := "res://../build/line-review"
const SWING_FRAMES := [12,38,65,78,90,112,136,156]
var world: Canopy
var pad: Playback
var hero: Canopy.Duel.Climber
var lens := Camera3D.new()
var folder := ProjectSettings.globalize_path(OUTPUT)
var headless := DisplayServer.get_name()=="headless"
var failed := false
var count := 0


func _initialize():
	_review.call_deferred()


func _ticks(frames: int):
	for tick in frames:
		await physics_frame


func _check(valid: bool, message: String):
	if not valid:
		push_error(message)
		failed = true


func _render(name: String):
	# Explicit draws also work when the window is covered. Switching cameras
	# between draws keeps the same physics tick, pose and rope in every view.
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path := folder.path_join(name+".png")
	_check(image.save_png(path)==OK,"Could not write "+path)
	if name in ["impact-trunk-wide","impact-landing-wide","hover-swing-wide"]:
		_check_line(image,name)
	count += 1


func _check_line(image: Image, label: String):
	# In these wide views the middle of the arc is in open air. Sample
	# between the physics points too, so dots or a lone endpoint fail.
	var route := SwingPath.predict(hero).points
	var hits := 0
	var radius := ceili(image.get_height()/480.)
	for i in 50:
		var k := (route.size()-1)*lerpf(.22,.78,i/49.)
		var p := route[floori(k)].lerp(route[ceili(k)],k-floorf(k))
		var pixel := Vector2i(root.get_final_transform()*lens.unproject_position(p))
		if _has_ink(image,pixel,radius,world.trace.blocked):
			hits += 1
	_check(hits>=46,"%s solid line visible at only %d/50 locations"%[label,hits])


func _has_ink(image: Image, pixel: Vector2i, radius: int, red: bool) -> bool:
	for x in range(maxi(0,pixel.x-radius),mini(image.get_width(),pixel.x+radius+1)):
		for y in range(maxi(0,pixel.y-radius),mini(image.get_height(),pixel.y+radius+1)):
			var c := image.get_pixel(x,y)
			if red and c.r>.8 and c.g<.44 and c.b<.5:
				return true
			if not red and c.g>.84 and c.b>.74 and c.g>c.r+.05:
				return true
	return false


func _angle(name: String, target: Vector3, offset: Vector3, fov: float):
	lens.fov = fov
	lens.look_at_from_position(target+offset,target)
	lens.force_update_transform()
	_render(name)


func _capture(name: String, yaw := .0):
	print(name,"  feet ",hero.position.snapped(Vector3.ONE*.01),"  v ",hero.velocity.snapped(Vector3.ONE*.01))
	if headless:
		return
	_render(name+"-game")
	if "--game-only" in OS.get_cmdline_user_args():
		return
	world.hud.hide()
	lens.make_current()
	var target := hero.get_global_transform_interpolated().origin+hero.CHEST_OFFSET
	if name.begins_with("climb-"):
		# Stay outside the wood when inspecting hand and foot contacts.
		var deck := name.begins_with("climb-deck")
		if name=="climb-deck-lift":
			target.y -= .44 # Keep the trailing foot in view during the crouch.
		var profile := Vector3(1.34,.35,-3.7) if deck else Vector3(.76,.24,3.7)
		_angle(name+"-side",target,profile,41.)
		_angle(name+"-oblique",target,Vector3(2.35,1.7,2.9),39.)
		var overview := Vector3(6.,-.5,1.) if name.begins_with("climb-trunk") else Vector3(6.,3.,-3.)
		_angle(name+"-wide",target,overview,55.)
	else:
		var view := Basis(Vector3.UP,yaw)
		_angle(name+"-side",target,view*Vector3(4,.3,.2),38.)
		_angle(name+"-front",target,view*Vector3(1.9,.45,-3.6),38.)
		var wide := Vector3(11,4,7) if name=="impact-trunk" else Vector3(14,5,2)
		_angle(name+"-wide",target+view*Vector3(0,1,-4),view*wide,57.)
	world.camera.make_current()
	world.hud.show()


func _swing():
	# Cross both gaps with real key events, then release into free flight.
	var first := Vector3.INF
	for frame in SWING_FRAMES[-1]+1:
		match frame:
			0:
				pad.key(KEY_ALT,true)
				pad.key(KEY_W,true)
			80: pad.key(KEY_W,false)
			82: pad.key(KEY_W,true)
			145: pad.key(KEY_ALT,false)
			149: pad.key(KEY_W,false)
		await physics_frame
		if frame not in SWING_FRAMES:
			continue
		_check(not hero.dead and hero.hooked==(frame<145),"Unexpected swing state at %d"%frame)
		if frame==12:
			first = hero.anchor
		if frame==90:
			_check(hero.anchor.distance_to(first)>4.,"Missed the transfer")
		_capture("swing-%03d"%frame)


func _flight():
	var current := world.trace
	_check(hero.grounded and world.session.can_grapple and not current.visible,
			"Hovering a grip on the deck should leave the flight path hidden")
	_capture("hover-deck")
	var grip := world.session.aim_point
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await _ticks(62)
	_check(hero.hooked and grip.distance_to(hero.anchor)<.01,"Launch at the displayed grip")
	_check(current.visible and current.segment_count>0 and world.session.grip_available(),
			"Keep the current swing visible with another grip in reach")
	_capture("hover-swing")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	await _ticks(8)
	_check(not hero.hooked and current.segment_count>0,"Release keeps the flight path")
	_capture("hover-release")

	hero.spawn(Vector3(2.6,-6.9,-4.3))
	hero._coyote_time = .0
	hero.protection = .0
	hero.velocity = Vector3(1,-20,-2)
	world.camera.start(false)
	await _ticks(25)
	_check(current.segment_count>4 and hero.velocity.y< -20.,"Flight path in a dive")
	_capture("flight-fall")
	pad.key(KEY_V,true)
	pad.key(KEY_D,true)
	await _ticks(48)
	_check(hero.air_braking and absf(hero.velocity.y+hero.tuning.brake_fall)<.25,
			"Brake settles to a controlled descent")
	_check(absf(hero.velocity.slide(Vector3.UP).length()-hero.run_speed)<.1,
			"Steer at running speed during a braked descent")
	_capture("flight-glide")
	pad.key(KEY_D,false)
	pad.key(KEY_V,false)
	await _ticks(1)
	hero.spawn(Vector3(20,-20,0))
	hero.protection = .0
	hero._coyote_time = .0
	hero.velocity = Vector3.DOWN*2.
	hero.tuning.brake_fall = 2.
	hero.tuning.path_time = .5
	world.camera.start(false)
	pad.key(KEY_V,true)
	await _ticks(85)
	_check(current.segment_count>=2,"Shortest glide remains visible")
	_capture("flight-minimum")
	pad.key(KEY_V,false)


func _brake():
	# Brake while swinging and let go over the gap. Use normal input for
	# the brake and its release, seeding only the low-reserve case.
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	await _ticks(24)
	pad.key(KEY_W,false)
	pad.key(KEY_V,true)
	await _ticks(15)
	_check(hero.air_braking and hero.hooked,"Brake while swinging")
	_capture("brake-swing")
	pad.key(KEY_V,false)
	pad.key(KEY_ALT,false)
	await _ticks(1)
	pad.key(KEY_V,true)
	await _ticks(65)
	_check(hero.air_braking and not hero.grounded and not hero.hooked,"Brake in free flight")
	_capture("brake-held")
	hero.air_brake_left = 4.
	await _ticks(18)
	_check(hero.air_braking and hero.air_brake_left<4.,"Low reserve drains")
	_capture("brake-low")
	var reserve := hero.air_brake_left
	pad.key(KEY_V,false)
	await _ticks(26)
	_check(not hero.grounded and not hero.air_braking and hero.air_brake_left>reserve,"Recharge in flight")
	_capture("brake-recharge")


func _impact(landing: bool):
	var label := "impact-landing" if landing else "impact-trunk"
	var yaw := .0 if landing else PI*.5
	hero.spawn(Vector3(0,9,10) if landing else Vector3(1,8,0))
	hero.rotation.y = yaw
	hero.protection = .0
	var grip := world.session._ray(hero.chest(),Vector3(0,21,0) if landing else Vector3(-14,19,4))
	_check(not grip.is_empty(),"No overhead branch for "+label)
	if grip.is_empty():
		return
	hero.launch_hook(grip.position)
	hero.reel(5.)
	hero.velocity = Vector3(0,0,-14) if landing else Vector3(-17,6,0)
	world.camera.start(false)
	world.camera.yaw = yaw+(.25 if landing else .52)
	world.camera.pitch = -.33
	world.camera._look_time = 3.
	world.camera._dolly = .0
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await _ticks(15)
	var normal := world.trace.hit_normal
	_check(normal!=Vector3.ZERO and (normal.y>=cos(hero.floor_max_angle))==landing,"Missing or wrong cue for "+label)
	var trace := world.trace
	if not trace.visible or trace.segment_count<1:
		_check(false,"No trace for "+label)
		return
	var flight := SwingPath.predict(hero)
	var predicted := flight.points[-1]
	_check(trace.segment_count==flight.points.size()-1,"Draw the entire flight for "+label)
	_check(trace.blocked!=landing,"Wrong warning for "+label)
	if not headless:
		var ink := trace.material_override as ShaderMaterial
		var path: PackedVector3Array = ink.get_shader_parameter("path")
		_check(ink.get_shader_parameter("contact") and ink.get_shader_parameter("blocked")!=landing,
				"Wrong path color or cue for "+label)
		_check(path[trace.segment_count].is_equal_approx(predicted),"Misplaced cue for "+label)
	_check(world.camera.is_position_in_frustum(predicted),"Offscreen cue for "+label)
	_capture(label,yaw)
	for tick in 48:
		await physics_frame
		if hero.get_slide_collision_count():
			break
	_check(hero.is_on_floor() if landing else hero.is_on_wall(),"Missed "+label)
	_check(hero.chest().distance_to(predicted)<.35,"Unexpected contact position for "+label)
	pad.mouse(MOUSE_BUTTON_LEFT,false)


func _grab(at: Vector3, velocity: Vector3, label: String):
	hero.spawn(at)
	hero.velocity = velocity
	hero.rotation.y = PI*.5
	hero.protection = .0
	world.camera.start(false)
	world.camera.yaw = PI*.5
	world.camera.pitch = -.24
	world.camera._look_time = 5.
	world.camera._dolly = .0
	await _ticks(29)
	_check(hero.grip.mode==(Mode.WALL if label=="trunk" else Mode.LEDGE),"Missed "+label)
	_check(not world.trace.visible,"A grip should hide the flight path on the "+label)
	_capture("climb-"+label+"-grab")


func _climb():
	world.session.actors[2].spawn(Canopy.Grove.STATIONS[5])
	# Move once to leave the opening pose before approaching the first edge.
	pad.key(KEY_W,true)
	await physics_frame
	pad.key(KEY_W,false)
	await _grab(Vector3(5.5,-.6,22.7),Vector3(-8,-3,0),"deck")
	pad.key(KEY_D,true)
	await _ticks(10)
	_capture("climb-deck-shuffle")
	pad.key(KEY_D,false)
	pad.key(KEY_W,true)
	pad.press(KEY_SPACE)
	for phase in ["reach","lift","over"]:
		await _ticks(7)
		_check(hero.grip.mode==Mode.MANTLE,"Missed pull-up at "+phase)
		_capture("climb-deck-"+phase)
	pad.key(KEY_W,false)
	await _ticks(16)
	_check(hero.grounded,"Didn't reach the deck")
	_capture("climb-deck-stand")

	await _grab(Vector3(-11.5,7,-1.6),Vector3(-9,-4,0),"trunk")
	pad.key(KEY_W,true)
	await _ticks(12)
	_capture("climb-trunk-ascent")
	pad.key(KEY_W,false)
	pad.key(KEY_D,true)
	await _ticks(12)
	_capture("climb-trunk-around")
	pad.key(KEY_D,false)
	pad.press(KEY_SPACE)
	await _ticks(10)
	_check(hero.grip.mode==Mode.FREE and hero.velocity.y>.0,"Jump from the trunk")
	_capture("climb-trunk-jump")

	await _grab(Vector3(5.45,-4.7,16),Vector3(-9,-3,0),"limb")
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	await _ticks(14)
	_check(hero.hooked and hero.grip.mode==Mode.FREE,"Swing from the limb")
	_check(world.trace.visible,"Resume the flight path after leaving a grip")
	_capture("climb-limb-swing")
	pad.key(KEY_ALT,false)


func _review():
	if not headless and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("Cannot create "+folder)
		quit(1)
		return
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(CaptureInput.new())
	if world.sounds:
		world.sounds.stop_all()
	world.add_child(lens)
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pad = Playback.new(root,world)
	hero = world.session.player
	world.session.bot_random.seed = 16
	world.start(false)
	# Leave the live match intact and keep the fork clear of opponents.
	for brain in world.session._brains:
		brain.wait = 100.
	world.session.actors[2].spawn(Canopy.Grove.STATIONS[4])
	if not headless:
		RenderingServer.force_draw(false)
	await _ticks(60)
	if "--flight" in OS.get_cmdline_user_args():
		await _flight()
	elif "--brake" in OS.get_cmdline_user_args():
		await _brake()
	elif "--impact" in OS.get_cmdline_user_args():
		await _impact(false)
		await _impact(true)
	elif "--climb" in OS.get_cmdline_user_args():
		await _climb()
	else:
		await _swing()
	if not failed:
		print("Movement review  ",count," images  ",folder)
	world.shutdown(1 if failed else 0)
