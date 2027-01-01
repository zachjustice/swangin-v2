extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const InputShield := preload("./capture_input.gd")
const Playback := preload("res://scripts/playback.gd")
const Mode := Canopy.Duel.Climber.SurfaceGrip.Mode
const PORCH_VIEW := Vector3(4.,.2,-.46)
const LAB_SEED := 47
const BOT_SEED := 16
const RUNNING_CAST := 32
const RISING_RELEASE := 185
const RELEASES := {"grapple":RISING_RELEASE, "flyout":145, "apex":243}
const LENGTH := {
	"footwork":150, "jump":152, "relay":144, "dash":116,
	"single":105, "fall":110, "drift":100,
}
var args := OS.get_cmdline_user_args()
var world: Canopy
var hero: Canopy.Duel.Climber
var pad: Playback
var lens: Camera3D
var offset: Vector3
var log_file: FileAccess
var drill := ""
var tick := 0
var checks := 0
var failures := 0
var samples := 0
var dash_count := 0
var last_pivot := Vector3.ZERO
var before := Vector3.ZERO
var last_view := Transform3D.IDENTITY
var fastest_turn := .0
var longest_step := .0
var highest := .0
var quiet := false


func _initialize():
	_run.call_deferred()


func _expect(ok: bool, reason: String):
	checks += 1
	if ok:
		return
	failures += 1
	var desc := "%s +%d  %s  feet %s  velocity %s  %s"%[
		drill,tick,reason,hero.position,hero.velocity,Mode.keys()[hero.grip.mode]]
	if quiet:
		print("Observed difference  ",desc)
	else:
		push_error(desc)


func _axis(axis: JoyAxis, value: float):
	if not world.controller._focused:
		world.controller.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	var event := InputEventJoypadMotion.new()
	event.device = -7
	event.axis = axis
	event.axis_value = value
	root.push_input(event)


func _key(key: Key, down: int, up: int):
	if tick==down or tick==up:
		pad.key(key,tick==down)


func _start():
	var controller := world.controller
	if Input.joy_connection_changed.is_connected(controller._connection):
		Input.joy_connection_changed.disconnect(controller._connection)
	if controller._device>=0:
		controller._connection(controller._device,false)
	var session := world.session
	session.bot_random.seed = BOT_SEED
	world.start(false)
	for ranger in session.actors:
		(ranger as Canopy.Duel.Climber).kit.enabled = false
	for brain in session._brains:
		brain.wait = 100.
	session.actors[2].spawn(Canopy.Grove.STATIONS[5])
	for i in 40:
		await physics_frame
	offset = Vector3(4.,.26,.75)
	var yaw := .0
	match drill:
		"single","fall","drift":
			if drill=="fall": hero.spawn(Vector3(0,14.,24.))
			if drill=="drift": hero.spawn(Canopy.Canyon.LAUNCH+Vector3(0,.03,-4.))
			offset = PORCH_VIEW
		"footwork": offset = Vector3(1.4,.36,-3.8)
		"dash","relay":
			offset = Vector3(4.65,.83,1.6)
			yaw = Canopy.Chase.YAW
	if not hero.grounded:
		hero.protection = .0
		if not hero.grounded: hero._coyote_time = .0
		hero.rotation.y = yaw
		world.camera.start(false)
		world.camera.yaw = yaw
		world.camera.pitch = -.21
		world.camera._dolly = .0
		world.camera._look_time = 4.
	elif yaw==.0:
		world.camera.yaw = .0
		world.camera._look_time = 4.
	dash_count = 0
	highest = hero.position.y
	last_view = world.camera.transform
	fastest_turn = .0
	longest_step = .0
	if log_file:
		var active := root.get_camera_3d()
		if active != (lens if lens else world.camera):
			push_error("Unexpected motion camera")
		print("Capture ",JSON.stringify({"drill":drill,"view":"side" if active==lens else "chase",
			"offset":str(offset) if lens else "", "fov":active.fov, "hz":Engine.physics_ticks_per_second,
			"size":str(root.size),"scale":root.scaling_3d_scale,"taa":root.use_taa,
			"renderer":RenderingServer.get_current_rendering_method(),"profile":world.display.profile}))
	print("Begin ",drill,"  frame ",Engine.get_process_frames())


func _drive():
	match drill:
		"footwork":
			if tick>=5 and tick<36 and world.controller.move==Vector3.ZERO:
				_axis(JOY_AXIS_LEFT_X,.0)
				_axis(JOY_AXIS_LEFT_X,.41)
			if tick==36: _axis(JOY_AXIS_LEFT_X,.0)
			_key(KEY_A,40,60)
			_key(KEY_D,60,75)
			_key(KEY_W,89,103)
			_key(KEY_S,103,119)
		"single","drift":
			_key(KEY_SPACE,12,17)
			if drill=="drift": _key(KEY_W,36,53)
		"jump":
			_key(KEY_W,7,12)
			_key(KEY_SPACE,13,17)
			_key(KEY_S,21,26)
			_key(KEY_SPACE,45,52)
			if tick==64: pad.press(KEY_SPACE)
			_key(KEY_W,120,131)
		"relay":
			if tick in [6,32,80,108,124]: pad.press(KEY_SPACE)
			_key(KEY_ALT,48,97)
			_key(KEY_W,48,54)
			_key(KEY_S,60,66)
			if tick>=68 and tick<=77: pad.key(KEY_V,tick<77)
		"dash":
			_key(KEY_W,3,14)
			if tick in [15,19]: pad.press(KEY_SHIFT)
			_key(KEY_D,32,39)
			_key(KEY_ALT,51,100)
			if tick==51: pad.press(KEY_F)


func _score():
	var v := hero.velocity
	var brake := hero.air_braking
	var fresh := hero._air_jump
	if hero.dead or not (v.is_finite() and hero.position.is_finite()):
		_expect(false,"unexpected KO or invalid capsule")
		return
	match drill:
		"footwork":
			match tick:
				32: _expect(hero.grounded and v.x>2. and v.x<4.,"analog walk")
				58: _expect(hero.grounded and v.x< -11.,"run left")
				116: _expect(hero.grounded and v.z>.0,"reverse on wood")
				146: _expect(hero.grounded and v.length()<.1,"stop")
		"single":
			match tick:
				12: _expect(v.y>10. and v.slide(Vector3.UP).is_zero_approx(),"jump immediately from rest")
				41: _expect(absf(v.y)<.01 and hero.position.y>2.5,"standing apex")
				71: _expect(hero.grounded and fresh and before.y< -10.,"return to the porch")
		"drift":
			if tick==35: _expect(v.y>.0 and v.slide(Vector3.UP).is_zero_approx(),"rise vertically")
			if tick==46: _expect(v.z< -9. and v.y<.0,"steer forward through the apex")
			if tick==88: _expect(not hero.grounded and v.y< -15.,"fall beyond the porch")
		"fall":
			if tick==51: _expect(v.y< -17. and not hero.diving,"unassisted fall")
			if tick==68: _expect(hero.grounded and fresh and before.y< -23.,"recover from a high drop")
		"jump":
			match tick:
				13: _expect(v.y>9. and fresh,"launch on press")
				45: _expect(v.y>9. and not fresh,"air launch on press")
				52,64: _expect(v.y<before.y and not fresh,"no extra impulse")
				118: _expect(hero.grounded and fresh,"land and recharge")
				130: _expect(hero.grounded and v.z< -7.,"run out")
		"relay":
			match tick:
				32: _expect(not fresh and v.y>9.,"spend air jump")
				48:
					last_pivot = hero.swing_pivot
					_expect(hero.hooked and fresh,"grapple restores air jump")
				62: _expect(hero.hooked and hero.swing_pivot==last_pivot and not brake and hero._steer.length()>.9,"steer back")
				69: _expect(hero.hooked and brake,"brake on the same line")
				80: _expect(not hero.hooked and fresh and v.y>9.,"jump off without spending")
				108: _expect(not hero.hooked and not fresh and v.y>9.,"use refreshed jump")
				124: _expect(not fresh and v.y<before.y,"no third jump")
		"dash":
			if tick==15: _expect(v.length()>22.,"instant dash")
			if tick==51: _expect(dash_count==1 and hero.hooked,"cast out of dash")


func _sample():
	var cam := world.camera
	var rig := world.rigs[0]
	highest = maxf(highest,hero.position.y)
	if tick>0:
		longest_step = maxf(longest_step,cam.position.distance_to(last_view.origin))
		var turn := last_view.basis.get_rotation_quaternion().angle_to(cam.quaternion)
		fastest_turn = maxf(fastest_turn,rad_to_deg(turn))
	last_view = cam.transform
	if tick==LENGTH[drill]-1:
		var step_limit := 1.07 if drill=="held" else 1.
		_expect(longest_step<step_limit and fastest_turn<6.,"camera jumped during "+drill)
	if lens:
		var target := hero.get_global_transform_interpolated().origin+Vector3.UP*1.05
		lens.look_at_from_position(target+offset,target)
	if log_file:
		var row := PackedStringArray([drill,str(tick),str(Engine.get_process_frames()),Mode.keys()[hero.grip.mode],
			str(int(hero.grounded)),str(int(hero.hooked)),str(int(hero.air_braking)),str(int(hero._air_jump)),str(dash_count)])
		for point: Vector3 in [hero.position,hero.velocity,cam.position,cam.rotation,rig.tips[0],rig.tips[1],rig.tips[2],rig.tips[3],
				rig.to_global(rig._frames[rig._bones.Hip].origin),rig.to_global(rig._frames[rig._bones.Head].origin)]:
			row.append_array(PackedStringArray(["%.5f"%point.x,"%.5f"%point.y,"%.5f"%point.z]))
		row.append("%.4f"%cam.fov)
		log_file.store_csv_line(row)
	samples += 1


func _run():
	var only := ""
	var output := ""
	quiet = "--observe" in args
	for arg in args:
		if arg.begins_with("--drill="):
			only = arg.trim_prefix("--drill=")
			if only not in LENGTH:
				push_error("Unknown drill. Choose from "+str(LENGTH.keys()))
				quit(1)
				return
		if arg.begins_with("--csv="):
			output = arg.trim_prefix("--csv=")
			if output.is_empty():
				push_error("Missing --csv path")
				quit(1)
				return
	if output:
		log_file = FileAccess.open(output,FileAccess.WRITE)
		if not log_file:
			push_error("Cannot write "+output)
			quit(1)
			return
		var header := "drill,tick,frame,grip,grounded,hooked,brake,ready,dashes"
		for name in ["feet","v","eye","rotation","left_hand","left_toe","right_hand","right_toe","hip","head"]:
			for axis in ["x","y","z"]:
				header += ","+name+"_"+axis
		log_file.store_line(header+",fov")
		print("Motion seeds ",LAB_SEED," ",BOT_SEED)
	if DisplayServer.get_name()=="headless" and root.size==Vector2i(64,64):
		root.size = root.content_scale_size
	seed(LAB_SEED)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(InputShield.new())
	pad = Playback.new(root,world)
	hero = world.session.player
	world.session.dashed.connect(func(index): dash_count += int(index==0))
	if "--side" in args:
		lens = Camera3D.new()
		world.add_child(lens)
		lens.fov = 40.
		lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		lens.make_current()
		world.hud.hide()
	await physics_frame
	for name in LENGTH:
		if only!="" and name!=only:
			continue
		drill = name
		tick = 0
		await _start()
		for f in LENGTH[name]:
			tick = f
			before = hero.velocity
			_drive()
			await physics_frame
			_score()
			_sample()
		print(drill,"  apex ",snappedf(highest,.01),"  end ",hero.position.snapped(Vector3.ONE*.01),
				"  max eye step ",snappedf(longest_step,.001)," m  turn ",snappedf(fastest_turn,.01),"°")
	if log_file: log_file.close()
	print("Motion observations" if quiet else "Motion lab","  ",samples," ticks  ",checks," checks  ",failures," differences")
	world.shutdown(int(failures>0 and not quiet))
