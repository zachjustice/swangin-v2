extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const InputShield := preload("./capture_input.gd")
const Playback := preload("res://scripts/playback.gd")
const Mode := Canopy.Duel.Climber.SurfaceGrip.Mode
const PORCH_VIEW := Vector3(4.,.2,-.46)
const RECOVERY_TICK := {"yellow":12, "blue":26, "underpass":28}
const LAB_SEED := 47
const BOT_SEED := 16
const RUNNING_CAST := 32
const RISING_RELEASE := 185
const RELEASES := {"grapple":RISING_RELEASE, "flyout":145, "apex":243}
const LENGTH := {
	"footwork":150, "jump":152, "relay":144, "swing":206, "dash":116,
	"trunk":158, "mantle":104, "leap":108, "drop":104, "rail":94, "crash":120,
	"yellow":180, "blue":180, "underpass":197, "stride":120,
	"grapple":235, "held":1045, "single":105, "fall":110, "drift":100,
	"kickoff":110, "shimmy":165, "stepoff":122, "flyout":226, "apex":350, "bend":136,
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
var surface := Vector3.ZERO
var at := Vector3.ZERO
var before := Vector3.ZERO
var last_view := Transform3D.IDENTITY
var fastest_turn := .0
var highest := .0
var longest_step := .0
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
	var study := drill in RELEASES or drill=="held"
	hero.tuning.current_path = not study
	for i in (62 if study else 40):
		await physics_frame
	offset = Vector3(4.,.26,.75)
	var yaw := .0
	match drill:
		"single","fall","drift","stepoff":
			if drill=="fall": hero.spawn(Vector3(0,14.,24.))
			offset = Vector3(-3.64,1.5,-.61) if drill=="stepoff" else PORCH_VIEW
		"footwork": offset = Vector3(1.4,.36,-3.8)
		"grapple","held","flyout","apex":
			yaw = Canopy.Chase.YAW
			offset = Vector3(-3.68,.9,-1.14) if drill=="flyout" else Vector3(3.93,.12,-.32)
		"trunk","kickoff":
			hero.spawn(Vector3(-11.5,7,-1.6))
			hero.velocity = Vector3(-9,-4,0)
			offset = Vector3(2.58,.25,-2.27)
			yaw = PI*.5
			if drill=="kickoff":
				hero.spawn(Vector3(-9.5,7.5,-1.6))
				hero.velocity = Vector3(-19,-3,0)
				offset = Vector3(.94,.19,-3.9)
		"bend":
			hero.spawn(Vector3(5.45,-4.7,16))
			hero.velocity = Vector3(-8,-3,0)
			offset = Vector3(1.65,.58,-3.77)
			yaw = PI*.5
		"mantle","leap","drop","rail","shimmy":
			hero.spawn(Vector3(5.5,-.6,24.71 if drill=="rail" else 22.7))
			hero.velocity = Vector3(-8,-3,0)
			offset = Vector3(1.65,.58,-3.77)
			yaw = PI*.5
		"yellow":
			hero.spawn(Vector3(-3.53,-2.5077,25.67))
			offset = Vector3(-3.52,-1.1,2.66)
		"blue":
			hero.spawn(Vector3(3.576882,-2.578618,-25.79234))
			hero._coyote_time = .0
			hero.velocity = Vector3(-20.60052,4.291822,-7.425464)
			var approach := hero.velocity.normalized()*18.
			var prior := hero.global_transform
			prior.origin -= approach
			_expect(approach!=Vector3.ZERO and not hero.test_move(prior,approach)
					and not hero.test_move(hero.global_transform,Vector3.ZERO,null,.001,true),"clear blue approach")
			offset = Vector3(3.78,-.98,-1.68)
		"underpass":
			hero.spawn(Vector3(-3.718475,-2.605141,29.4077))
			hero.velocity = Vector3(4.334986,2.50915,-14.93324)
			offset = Vector3(-3.52,-1.1,2.66)
		"stride":
			yaw = -PI*.5-.32
			hero.spawn(Vector3(-11.,5.6,-4.)-Vector3.FORWARD.rotated(Vector3.UP,yaw)*1.57)
			for i in 20:
				await physics_frame
			offset = Vector3(-1.4,.34,4.1)
		"crash":
			hero.spawn(Vector3(-7.,8.,-1.6))
			hero.velocity = Vector3(-14,-2,0)
			offset = Vector3(1.5,.26,4.)
			yaw = PI*.5
		"swing","dash","relay":
			offset = Vector3(4.65,.83,1.6)
			yaw = Canopy.Chase.YAW
	if drill in RECOVERY_TICK:
		hero.protection = .0
	elif drill=="stride" or not hero.grounded:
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
	last_view = world.camera.transform
	fastest_turn = .0
	longest_step = .0
	highest = hero.position.y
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
		"stepoff":
			if tick==5: _axis(JOY_AXIS_LEFT_Y,-.52)
			if tick==62: _axis(JOY_AXIS_LEFT_Y,.0)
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
		"swing":
			_key(KEY_ALT,7,184)
			_key(KEY_W,7,14)
			_key(KEY_W,93,100)
		"grapple","held","flyout","apex":
			_key(KEY_W,0,RUNNING_CAST)
			if tick==RUNNING_CAST or tick==RELEASES.get(drill,-1):
				pad.mouse(MOUSE_BUTTON_XBUTTON1,tick==RUNNING_CAST)
		"dash":
			_key(KEY_W,3,14)
			if tick in [15,19]: pad.press(KEY_SHIFT)
			_key(KEY_D,32,39)
			_key(KEY_ALT,51,100)
			if tick==51: pad.press(KEY_F)
		"trunk":
			_key(KEY_W,27,66)
			_key(KEY_D,63,86)
			_key(KEY_S,91,116)
			if tick==123: pad.press(KEY_SPACE)
		"kickoff":
			_key(KEY_W,26,46)
			if tick==46: pad.press(KEY_SPACE)
		"bend":
			_key(KEY_D,38,63)
			_key(KEY_A,79,97)
			if tick==114: pad.press(KEY_S)
		"shimmy":
			_key(KEY_D,52,74)
			_key(KEY_A,74,98)
			if tick==135: pad.press(KEY_S)
		"mantle","leap","drop":
			_key(KEY_D,26,45)
			if drill=="mantle": _key(KEY_W,47,74)
			if tick==41:
				if drill=="leap": pad.press(KEY_SPACE)
				if drill=="drop": pad.press(KEY_S)
		"rail":
			if tick in [30,49]: pad.press(KEY_SPACE)
		"yellow","blue","underpass":
			var recover: int = RECOVERY_TICK[drill]
			_key(KEY_ALT,recover,recover+149)
			if tick==recover: pad.press(KEY_F)
		"crash":
			if tick==6: pad.press(KEY_SHIFT)
			_key(KEY_S,31,52)
			if tick==54: pad.press(KEY_SPACE)
		"stride":
			_key(KEY_W,0,85)
			if tick==14: pad.press(KEY_SPACE)


func _score():
	var mode := hero.grip.mode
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
		"swing":
			if tick==25: last_pivot = hero.swing_pivot
			if tick==93: _expect(hero.hooked and hero.swing_pivot.distance_to(last_pivot)>5.,"switch branch")
			if tick==184: _expect(not hero.hooked and v.length()>9.,"coast")
		"grapple","held","flyout","apex":
			_expect(not world.trace.visible,"flight path hidden for the swing study")
			if tick==RUNNING_CAST:
				last_pivot = hero.swing_pivot
				_expect(before.z< -11. and before.y<.0 and last_pivot.z< -10.,"running catch off the porch")
			if tick>=RUNNING_CAST and tick<RELEASES.get(drill,LENGTH.held):
				_expect(hero.hooked and hero.swing_pivot==last_pivot and not hero.grounded,"one continuous swing")
			if tick==123:
				_expect(before.y<.0 and v.y>=.0 and v.length()>28.,"low pass")
			if drill=="grapple" and tick==RISING_RELEASE:
				_expect(not hero.hooked and v.y>14. and v.distance_to(before+Vector3.DOWN*hero.GRAVITY/60.)<.01,
						"release on the rise without an impulse")
			if drill=="flyout" and tick==RELEASES.flyout:
				_expect(not hero.hooked and v.length()>25. and v.y>8.,"fast rising release")
			if drill=="apex" and tick==RELEASES.apex:
				_expect(not hero.hooked and v.length()<3. and absf(v.y)<1.,"release at the top")
		"dash":
			if tick==15: _expect(v.length()>22.,"instant dash")
			if tick==51: _expect(dash_count==1 and hero.hooked,"cast out of dash")
		"trunk":
			if tick==25:
				_expect(mode==Mode.WALL,"catch trunk")
				at = hero.position
			if tick==64: _expect(mode==Mode.WALL and hero.position.y>at.y+3.,"reach up")
			if tick==92: _expect(mode==Mode.FREE and hero.grounded,"step onto the crossing bough")
			if tick==123: _expect(mode==Mode.FREE and v.y>8.,"jump after clearing the bough")
		"kickoff":
			if tick==25:
				_expect(mode==Mode.WALL,"catch bark at speed")
				at = hero.position
			if tick==45:
				_expect(mode==Mode.WALL and hero.position.y>at.y+1.,"climb before jumping")
				surface = hero.grip.normal
			if tick==46: _expect(mode==Mode.FREE and v.dot(surface)>7. and v.y>9.,"spring off bark")
		"bend":
			if tick==38:
				at = hero.position
			if tick>=38 and tick<114:
				_expect(mode==Mode.LEDGE,"hold the curved lip through a pause and reversal")
			if tick==78: _expect(hero.position.distance_to(at)>.8,"shimmy around the bend")
			if tick==113: _expect(hero.position.distance_to(at)<.65,"return along the bend")
			if tick==114: _expect(mode==Mode.FREE and v.y<.0,"drop from the bend")
		"shimmy":
			if tick==50:
				_expect(mode==Mode.LEDGE,"hold the lip")
				at = hero.position
			if tick==74: _expect(mode==Mode.LEDGE and hero.position.z<at.z-1.,"move along the lip")
			if tick==130: _expect(mode==Mode.LEDGE and hero.position.distance_to(at)<.25,"return and settle")
			if tick==135: _expect(mode==Mode.FREE and v.y<.0,"let go")
		"stepoff":
			if tick==34: _expect(hero.grounded and v.z< -3. and v.z> -7.,"walk to the edge")
			if tick==80: _expect(not hero.grounded and v.y< -5. and fresh,"step into space")
		"mantle","leap","drop":
			if tick==25:
				_expect(mode==Mode.LEDGE,"catch porch")
				at = hero.position
				surface = hero.grip.normal
			if tick==40: _expect(mode==Mode.LEDGE and hero.position.distance_to(at)>.65,"shimmy")
			if tick==41 and drill=="leap": _expect(mode==Mode.FREE and v.dot(surface)>4. and v.y>8.,"leap from shimmy")
			if tick==41 and drill=="drop": _expect(mode==Mode.FREE and v.y<.0,"drop on tap")
			if tick==58 and drill=="mantle": _expect(mode==Mode.MANTLE,"pull up")
			if tick==86:
				if drill=="mantle": _expect(hero.grounded and mode==Mode.FREE,"stand")
				elif drill=="drop": _expect(mode==Mode.FREE and hero.position.y<at.y-2.,"stay clear")
				else: _expect(mode==Mode.FREE and hero.position.distance_to(at)>3.,"clear lip")
		"rail":
			if tick==37: _expect(mode==Mode.LEDGE and hero.grip.blocked,"rail blocks mantle")
			if tick==49: _expect(mode==Mode.FREE and v.y>8.,"escape blocked pull")
		"yellow","blue","underpass":
			var recover: int = RECOVERY_TICK[drill]
			if tick==recover-1: _expect(hero.position.y< -1.8 and not hero.hooked,"approach from below")
			if tick==recover: _expect(hero.hooked,"catch under porch")
			if tick==recover+146: _expect(highest>.0,"get above the boards")
		"crash":
			if tick==19: _expect(hero.is_on_wall() or v.x> -5.,"hit trunk")
			if tick==58: _expect(not hero.grounded and v.y>6.,"jump clear")
		"stride":
			match tick:
				14: _expect(v.y>9. and v.x>11.,"take off at a run")
				75: _expect(hero.grounded,"touch down on the fork")
				76: _expect(hero.grounded and v.x>9.,"carry the stride through landing")
				107: _expect(hero.grounded and v.length()<.1,"plant after releasing forward")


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
