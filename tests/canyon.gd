extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Canyon := preload("res://scripts/canyon.gd")
const Pad := preload("res://scripts/playback.gd")
const Climber := Canopy.Duel.Climber
const Mode := Climber.SurfaceGrip.Mode
var world: Canopy
var hero: Climber
var pad: Pad
var checks := 0
var failures := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, detail: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Canyon check failed at %s: %s" % [hero.position,detail])


func ticks(count: int):
	for i in count:
		await physics_frame


func reset():
	pad.press(KEY_BACKSPACE)
	await ticks(28)
	expect(hero.grounded and hero.position.distance_to(Canyon.LAUNCH)<.04,"reset to the launch pad")
	expect(not hero.hooked and not hero.diving and hero.grip.mode==Mode.FREE,"reset clears all moves")
	expect(world.session.scores==[0,0,0,0] and world.session.falls==[0,0,0,0],"no strike or fall on reset")
	expect(world.hud._notice_time==.0 and world.hud._ko_feed.is_empty(),"clear knockout feedback on reset")


func joint(key: StringName) -> Vector3:
	var rig := world.rigs[0]
	return rig._frames[rig._bones[key]].origin


func crossing():
	var catches := PackedVector3Array()
	var exit_pitch := .0
	var boot := Vector3.ZERO
	var low := INF
	for f in 555:
		if f==3:
			pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
		if f in [3,101,199,297,395]:
			pad.press(KEY_W)
		if f==460:
			pad.press(KEY_SPACE)
		if f==464:
			pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
		await physics_frame
		if hero.hooked and not catches.has(hero.swing_pivot):
			catches.append(hero.swing_pivot)
		if f>=370 and f<=394:
			var rig := world.rigs[0]
			var gear := rig.armed.gear
			var right := rig._frames[rig._bones.HandR]*Vector3(-.037,-.078,.004)
			var left := rig._frames[rig._bones.HandL]*Vector3(.037,-.078,.004)
			var spine := joint(&"Head")-joint(&"Hip")
			var pitch := atan2(spine.z,spine.y)
			expect(right.distance_to(gear._tool*gear.TRIGGER)<.002 and left.distance_to(gear._tool*gear.FOREGRIP)<.002,
					"both gloves stay on the rifle through the rise")
			expect(hero.hooked and world.lines[0].rope.visible and gear.outlet().distance_to(hero.chest())<1.,
					"the loaded rope stays on the harness")
			if f==370:
				exit_pitch = pitch
			if f==394:
				print("Armed rise ",rad_to_deg(exit_pitch)," -> ",rad_to_deg(pitch))
				expect(pitch>exit_pitch+deg_to_rad(16.),"hips pass the swing pivot on the rising arc")
				boot = joint(&"BootR")
		if f==398:
			expect(boot.distance_to(joint(&"BootR"))<.32,"legs carry through the fifth catch")
		if f==426:
			expect(Canyon.approaching_pad(hero) and not hero.in_window(),"prepare for the pad jump before the rise")
		if f==459:
			expect(Canyon.approaching_pad(hero) and hero.in_window(),"cue the jump on the last upswing")
		if f>=5 and f<460:
			low = minf(low,hero.position.y)
	expect(catches.size()==5 and catches[-1].z< -50.,"five distinct anchors")
	expect(low>1.,"swing clear of the ground")
	expect(hero.grounded and hero.position.z< -73. and hero.position.y>11.,"jump onto the far pad")
	for i in range(1,4):
		var bot := world.session.actors[i]
		expect(bot.position.distance_to(world.arena.spawn_points[i])<.12,"training partner stays on station")

	await ticks(3)
	pad.key(KEY_D,true)
	await ticks(2)
	pad.press(KEY_SHIFT)
	await ticks(17)
	pad.key(KEY_D,false)
	await ticks(2)
	expect(world.session.scores[0]==0 and world.session.damage[0]>=15. and world.session.damage[0]<=90.,
			"damage a full-health training partner on the far pad")


func reversal():
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await ticks(88)
	var distance := world.trace.turn_distance
	expect(world.trace.returning and distance>6.,"announce the end of the outward leg")
	var line := world.trace.rope
	var tip: Vector4 = line.get_instance_shader_parameter("turn_tip")
	expect(tip.w>.9 and line.get_instance_shader_parameter("turn_leg")!=Vector3.ZERO,
			"keep the arrow readable as the rope passes in front of it")
	hero.tuning.current_path = false
	await ticks(2)
	expect(not world.trace.visible and line.get_instance_shader_parameter("turn_tip")==Vector4.ZERO,
			"hide the arrow without leaving a gap in the rope")
	hero.tuning.current_path = true
	await ticks(33)
	expect(world.trace.returning and world.trace.turn_distance<distance-4.,"count down along the arc")
	var high_boot := joint(&"BootR")
	await ticks(83)
	var camera := world.camera
	var feet := camera.unproject_position(hero.position)/root.get_visible_rect().size
	expect(hero.velocity.z>8. and absf(camera.yaw)<.1,"return toward the lens without changing aim")
	expect(not Canyon.approaching_pad(hero),"a backswing on the first anchor is not a pad approach")
	expect(high_boot.y>joint(&"BootR").y+.14 and high_boot.z<joint(&"BootR").z-.12,
			"the upswing leg drive unwinds on the return")
	expect(feet.y<.84 and feet.y>.41,"leave space for the return below the boots")
	pad.key(KEY_ALT,false)
	await ticks(2)
	expect(not world.trace.returning and world.trace.turn_distance==.0,"clear the turn at release")


func coast():
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(100)
	expect(world.trace.returning,"the first swing shows a turn before release")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	var air := world.rigs[0]._air
	await ticks(2)
	expect(not world.trace.returning and world.trace.rope.get_instance_shader_parameter("turn_tip")==Vector4.ZERO,
			"remove the marker as soon as the rope is released")
	await ticks(32)
	expect(hero.velocity.y<.0 and air.weight>.9 and air.hip.x<-.3 and air.flail==.0,
			"carry the launch through the apex before losing balance")
	await ticks(10)
	var spine := joint(&"Head")-joint(&"Hip")
	print("Armed descent ",rad_to_deg(atan2(-spine.z,spine.y)))
	expect(atan2(-spine.z,spine.y)>deg_to_rad(43.),"tip into the descent soon after the apex")
	await ticks(29)
	expect(air.weight>.9 and air.flail>.6 and air.dive==.0,"stir the limbs during a long fall")
	for i in 28:
		spine = joint(&"Head")-joint(&"Hip")
		await physics_frame
		expect(spine.angle_to(joint(&"Head")-joint(&"Hip"))<deg_to_rad(9.),"unfold smoothly before touchdown")
	expect(hero.grounded and air.weight==.0,"settle into the landing")


func descent():
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(100)
	expect(hero.hooked and hero.velocity.y>3.,"the opening mouse cast swings into a rise")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	pad.key(KEY_X,true)
	await ticks(3)
	expect(not hero.hooked and not hero.diving and hero.velocity.y>.0,"finish rising first")
	await ticks(44)
	expect(hero.diving and hero.velocity.y< -10.,"fold into a dive on descent")
	pad.key(KEY_V,true)
	await ticks(10)
	expect(not hero.diving and hero.air_braking and hero.velocity.y> -10.,"brake interrupts the dive")
	pad.key(KEY_X,false)
	pad.key(KEY_V,false)
	await ticks(60)
	expect(hero.grounded and hero.position.y<.05,"recover on the canyon floor")


func wall_run():
	var moving := true
	var facing := true
	var exit_speed := .0
	var last := Mode.FREE
	for f in 328:
		if f==3:
			pad.key(KEY_D,true)
		if f==34:
			pad.press(KEY_SHIFT)
		if f==114:
			pad.key(KEY_D,false)
			pad.key(KEY_W,true)
		await physics_frame
		if f==62:
			expect(hero.velocity.x>20. and not hero.grounded,"dash off the edge")
		if f==235:
			expect(hero.grip.mode==Mode.WALL and world.camera.pitch>.18,"follow the run up the wall")
		if f>=180 and f<=255:
			facing = facing and absf(world.camera.rotation.y)<.14
		if hero.grip.mode in [Mode.LEDGE,Mode.MANTLE]:
			moving = moving and hero.velocity.length()>.2
		if last==Mode.MANTLE and hero.grounded:
			exit_speed = -hero.velocity.z
		last = hero.grip.mode
	pad.key(KEY_W,false)
	expect(facing,"a head-on approach does not swerve the camera")
	expect(moving and exit_speed>4.,"carry the stride over a clear rim")
	expect(hero.grounded and absf(hero.position.y-10.)<.05,"run across the roof")


func oak_drop(yaw: float, recent: bool, tilt := -.24, offset := .0):
	hero.spawn(Vector3(-56.46+offset,38.96,-26.61))
	hero.velocity = Vector3(2.31,-3.5,-7.66)
	var lens := world.camera
	lens.start(false)
	if not recent:
		tilt = -.04
	pad.move(Vector2(-yaw,lens.pitch-tilt)/Canopy.Controller.RADIANS_PER_PIXEL)
	await physics_frame
	if not recent:
		lens._look_time = .0
	await ticks(52)


func oak_catch(yaw: float, recent := false, tilt := -.24, offset := .0):
	await oak_drop(yaw,recent,tilt,offset)
	var lens := world.camera
	var nearest := INF
	var turn := .0
	for tick in 18:
		var before := lens.basis.z
		await physics_frame
		nearest = minf(nearest,lens.distance)
		turn = maxf(turn,before.angle_to(lens.basis.z))
	expect(hero.grip.mode==Mode.LEDGE,"catch the high oak branch")
	expect(nearest>2.36 and turn<deg_to_rad(6.),"round the branch without hiding the ranger or snapping")
	if recent:
		expect(absf(angle_difference(yaw,lens.control_heading()))<.001,"keep steering through the detour")
		var heading := lens.rotation.y-Canopy.Controller.RADIANS_PER_PIXEL
		pad.move(Vector2.RIGHT)
		await physics_frame
		expect(absf(angle_difference(heading,lens.rotation.y))<.001,"resume manual aim at the reticle")


func oak_pull_up(yaw: float, tilt := -.24):
	await oak_drop(yaw,true,tilt)
	var lens := world.camera
	var aimed := true
	var clear := true
	var head_visible := true
	for tick in 19:
		var heading := lens.rotation.y-6.*Canopy.Controller.RADIANS_PER_PIXEL
		pad.move(Vector2.RIGHT*6.)
		await physics_frame
		aimed = (aimed and absf(angle_difference(heading,lens.rotation.y))<.001
				and absf(lens.rotation.x-tilt)<.001)
		if hero.grip.mode==Mode.LEDGE:
			clear = clear and lens.hero_occlusion<.33
			var face := hero.chest()+Vector3.UP*.46
			head_visible = (head_visible and lens.is_position_in_frustum(face)
					and world.session._view_ray(lens.position,face).is_empty())
	expect(head_visible,"see over the lip throughout the catch")
	expect(aimed and hero.grip.mode==Mode.LEDGE,"keep the reticle under direct control on a catch")
	pad.key(KEY_W,true)
	var turn := .0
	for tick in 27:
		var before := lens.basis.z
		await physics_frame
		clear = clear and lens.hero_occlusion<.33 and lens.is_position_in_frustum(hero.chest())
		turn = maxf(turn,before.angle_to(lens.basis.z))
	pad.key(KEY_W,false)
	expect(hero.grounded and clear,"stay visible when the turn ends on a pull-up")
	expect(turn<deg_to_rad(6.),"ease back to follow after aiming through the catch")


func pad_button(button: JoyButton, down: bool):
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	event.device = 0
	root.push_input(event)


func axis(which: JoyAxis, value: float):
	var event := InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = value
	root.push_input(event)


func held_reset():
	for id in Input.get_connected_joypads():
		Input.joy_connection_changed.emit(id,false)
	Input.joy_connection_changed.emit(0,true)
	pad_button(JOY_BUTTON_LEFT_SHOULDER,true)
	await ticks(30)
	expect(hero.hooked,"grab with LB")
	axis(JOY_AXIS_LEFT_Y,-1.)
	pad_button(JOY_BUTTON_BACK,true)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_Y
	button.pressed = true
	root.push_input(button)
	await ticks(60)
	expect(world.controller.reset_fraction==.0 and not world.session.started,"complete the reset with View and Y held")
	pad_button(JOY_BUTTON_LEFT_SHOULDER,true)
	axis(JOY_AXIS_LEFT_Y,-.9)
	await ticks(30)
	expect(not hero.hooked and not world.session.started and hero.position.distance_to(Canyon.LAUNCH)<.04,
			"stay put with LB and stick held through reset")
	button.pressed = false
	root.push_input(button)
	pad_button(JOY_BUTTON_BACK,false)
	pad_button(JOY_BUTTON_LEFT_SHOULDER,false)
	axis(JOY_AXIS_LEFT_Y,.0)
	axis(JOY_AXIS_LEFT_Y,-1.)
	pad_button(JOY_BUTTON_LEFT_SHOULDER,true)
	await ticks(6)
	expect(hero.hooked and world.controller.move.z<-.9,"accept fresh input after neutral")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var shield := preload("./capture_input.gd").new()
	root.add_child(shield)
	hero = world.session.player
	pad = Pad.new(root,world)
	await ticks(45)
	expect(world.arena.practice and world.session.state==Canopy.Duel.ACTIVE,"launch directly into practice")
	expect(not world.book.active and world.session.target==0,"no save or knockout target")
	await crossing()
	await reset()
	await reversal()
	await reset()
	await coast()
	await reset()
	await descent()
	await reset()
	await wall_run()
	for yaw: float in [1.3,1.79,2.1]:
		await oak_catch(yaw)
	await oak_catch(.62,true)
	await oak_catch(2.1,true,-.08)
	await oak_catch(.88,true,-.08,.2)
	for yaw: float in [1.64,1.79,2.1]:
		await oak_pull_up(yaw)
	for yaw: float in [2.1,2.32,2.57]:
		await oak_pull_up(yaw,-.08)
	await reset()
	shield.free()
	await held_reset()
	print("High Canyon  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
