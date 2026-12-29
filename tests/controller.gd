extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Pad := preload("res://scripts/controller.gd")
const Keyboard := preload("res://scripts/playback.gd")
const PAGE := Canopy.Interface.Page
const DEVICE := 7
const REPLACEMENT := 9

var world: Canopy
var run: Canopy.Duel
var hud: Canopy.Interface
var pad: Pad
var keyboard: Keyboard
var checks := 0
var failures := 0
var device := DEVICE


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Gamepad check failed: " + label)


func ticks(n: int):
	for _i in n:
		await physics_frame


func axis(number: JoyAxis, value: float):
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = number
	event.axis_value = value
	root.push_input(event)


func button(number: JoyButton, down: bool):
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = number
	event.pressed = down
	root.push_input(event)


func tap(number: JoyButton):
	button(number, true)
	button(number, false)


func physical(code: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func select(item: String):
	for _i in hud._items.size():
		if hud._items[hud._selected] == item:
			tap(JOY_BUTTON_A)
			return
		tap(JOY_BUTTON_DPAD_DOWN)
	expect(false, "could not select " + item)


func settle():
	for brain in run._brains:
		brain.wait = 100.
	await ticks(10)


func restart():
	world.start(false)
	await settle()


func menus_and_intro():
	await ticks(9)
	expect(not world.book.active and hud.page == PAGE.TITLE, "isolated title")
	axis(JOY_AXIS_LEFT_Y, .08)
	expect(not pad.using_pad and hud._selected == 0, "noise does not claim UI focus")
	tap(JOY_BUTTON_DPAD_LEFT)
	expect(world.rigs[0].species == "fox" and hud._selected == 0, "previous ranger wraps")
	select("canyon")
	await ticks(28)
	expect(world.arena.practice and hud.page == PAGE.PLAY and not run.started, "pad opens High Canyon without jumping")
	expect(world.rigs[0].species == "fox" and world.book.species == "fox", "keep the chosen ranger in practice")
	tap(JOY_BUTTON_START)
	select("home")
	await ticks(10)
	expect(not world.arena.practice and hud.page == PAGE.TITLE and not paused, "leave practice for the main menu")
	select("violet")
	await ticks(28)
	expect(world.arena is Canopy.Violet and hud.page == PAGE.PLAY and not run.started, "open Violet Reach with a gamepad")
	expect(world.rigs[0].species == "fox" and run.target > 0, "keep the selected ranger in an arena match")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.)
	await ticks(14)
	expect(run.player.hooked and run.player.anchor.y > 14., "trigger reaches the Violet Reach bough")
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	tap(JOY_BUTTON_START)
	select("home")
	await ticks(10)
	expect(world.arena.title == "Three Oaks" and hud.page == PAGE.TITLE, "leave Violet Reach")
	tap(JOY_BUTTON_DPAD_RIGHT)
	expect(world.rigs[0].species == "raccoon" and hud._selected == 0, "next ranger wraps")
	select("guide")
	expect(hud.page == PAGE.GUIDE and pad.using_pad, "guide")
	tap(JOY_BUTTON_B)
	expect(hud.page == PAGE.TITLE, "back from guide")
	axis(JOY_AXIS_LEFT_Y, .71)
	axis(JOY_AXIS_LEFT_Y, .52)
	axis(JOY_AXIS_LEFT_Y, .81)
	expect(hud._selected == 1 and hud._items[1] == "canyon", "one step per stick tilt")
	axis(JOY_AXIS_LEFT_Y, .0)
	axis(JOY_AXIS_LEFT_Y, .94)
	expect(hud._items[hud._selected] == "violet", "second stick tilt selects Violet Reach")
	axis(JOY_AXIS_LEFT_Y, .0)
	axis(JOY_AXIS_LEFT_Y, .94)
	axis(JOY_AXIS_LEFT_Y, .0)
	axis(JOY_AXIS_LEFT_Y, .94)
	tap(JOY_BUTTON_A)
	await ticks(33)
	expect(hud.page == PAGE.OPTIONS and hud._selected == 0, "held stick stops on page change")
	axis(JOY_AXIS_LEFT_Y, .0)
	button(JOY_BUTTON_DPAD_RIGHT, true)
	await ticks(32)
	button(JOY_BUTTON_DPAD_RIGHT, false)
	expect(hud._selected > 1, "delayed directional repeat in settings")
	select("movement")
	expect(hud.page == PAGE.MOVEMENT, "open movement settings")
	var tuning := world.book.tuning
	var speed := tuning.air_speed
	axis(JOY_AXIS_LEFT_Y, .709)
	for i in 9:
		axis(JOY_AXIS_LEFT_X, .711)
		axis(JOY_AXIS_LEFT_X, .706)
		await ticks(1)
	axis(JOY_AXIS_LEFT_X, .0)
	axis(JOY_AXIS_LEFT_Y, .0)
	expect(hud._selected == 1 and tuning.air_accel == 54., "diagonal drift can't edit adjacent sliders")
	tap(JOY_BUTTON_DPAD_UP)
	var echo := InputEventKey.new()
	echo.keycode = KEY_RIGHT
	echo.pressed = true
	echo.echo = true
	root.push_input(echo)
	expect(tuning.air_speed == speed, "ignore keyboard repeats that didn't start on this slider")
	tap(JOY_BUTTON_DPAD_LEFT)
	expect(hud._selected == 0 and tuning.air_speed < speed, "D-pad decreases the selected value")
	axis(JOY_AXIS_LEFT_X, .9)
	axis(JOY_AXIS_LEFT_X, .0)
	expect(is_equal_approx(tuning.air_speed, speed), "stick increases the selected value")
	select("current_path")
	expect(not tuning.current_path, "toggle flight path")
	button(JOY_BUTTON_DPAD_RIGHT, true)
	await ticks(46)
	button(JOY_BUTTON_DPAD_RIGHT, false)
	expect(tuning.current_path, "repeat keeps switch enabled")
	select("climb_speed")
	expect(tuning.climb_speed > 2.5, "increase climb speed")
	select("jump_height")
	expect(tuning.jump_height == 3.5 and tuning.jump_distance == 9., "raise the running jump")
	select("jump_distance")
	tap(JOY_BUTTON_DPAD_LEFT)
	tap(JOY_BUTTON_DPAD_LEFT)
	expect(tuning.jump_height == 3.5 and tuning.jump_distance == 8.5, "shorten the running jump")
	select("reset")
	expect(tuning.climb_speed == 2.5, "restore movement defaults")
	expect(tuning.jump_height == 3.25 and tuning.jump_distance == 9., "restore running jump defaults")
	tap(JOY_BUTTON_B)
	expect(hud.page == PAGE.OPTIONS and hud._items[hud._selected] == "movement", "return to settings")
	select("sensitivity")
	expect(is_equal_approx(world.camera.sensitivity, 1.25), "live look sensitivity")
	select("camera")
	expect(not world.camera.auto_pan, "tracking toggle")
	select("swing_view")
	expect(world.camera.swing_view==Canopy.Chase.SwingView.BANKED, "change swing camera with a pad")
	select("swing_view")
	select("swing_view")
	expect(world.camera.swing_view==Canopy.Chase.SwingView.STEADY, "cycle back to steady framing")
	select("quality")
	expect(world.book.quality == 1, "graphics selector")
	select("quality")
	select("quality")
	select("sound")
	select("music")
	expect(world.book.muted and not world.book.music, "audio settings")
	select("sound")
	select("music")
	select("fullscreen")
	expect(world.book.fullscreen, "display mode selector")
	select("fullscreen")
	select("difficulty")
	expect(Canopy.Duel.ROUND_TARGETS[world.book.goal] == 100, "long round by default")
	select("goal")
	select("goal")
	select("assist")
	expect(
		world.book.challenge == 2 and world.book.goal == 1 and not run.aim_help, "match settings"
	)
	select("assist")
	select("back")
	tap(JOY_BUTTON_DPAD_UP)
	expect(hud._items[hud._selected] == "quit", "menu wrap")
	tap(JOY_BUTTON_DPAD_DOWN)
	axis(JOY_AXIS_RIGHT_X, .85)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.)
	button(JOY_BUTTON_A, true)
	axis(JOY_AXIS_LEFT_Y, -.88)
	button(JOY_BUTTON_X, true)
	await ticks(64)
	expect(hud.page == PAGE.PLAY and run.intro <= .0, "enter arena")
	expect(not run.started and run.player.grounded, "menu confirm never jumps")
	expect(not pad.swing and pad.move == Vector3.ZERO, "sticks and triggers wait for neutral")
	expect(is_equal_approx(world.camera.yaw, Canopy.Chase.YAW), "no stray camera input")
	button(JOY_BUTTON_A, false)
	button(JOY_BUTTON_X, false)
	axis(JOY_AXIS_LEFT_Y, .0)
	axis(JOY_AXIS_RIGHT_X, .0)
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	await settle()


func sticks_and_actions():
	axis(JOY_AXIS_LEFT_X, .12)
	axis(JOY_AXIS_LEFT_Y, -.10)
	axis(JOY_AXIS_RIGHT_X, .11)
	axis(JOY_AXIS_RIGHT_Y, -.09)
	await ticks(7)
	expect(not run.started and pad.move == Vector3.ZERO, "radial movement deadzone")
	expect(is_equal_approx(world.camera.yaw, Canopy.Chase.YAW), "radial aim deadzone")
	axis(JOY_AXIS_RIGHT_Y, .0)
	axis(JOY_AXIS_RIGHT_X, 1.)
	var before := world.camera.yaw
	await ticks(12)
	axis(JOY_AXIS_RIGHT_X, .0)
	var angle := before - world.camera.yaw
	expect(absf(angle - Pad.TURN_RATE.x * .2 * 1.25) < .09, "sensitivity and angular speed")
	expect(absf(angle_difference(run.player.rotation.y, world.camera.yaw)) < .001,
			"face the stick's new heading while idle")
	axis(JOY_AXIS_RIGHT_X, .53)
	before = world.camera.yaw
	await ticks(12)
	axis(JOY_AXIS_RIGHT_X, .0)
	expect(before - world.camera.yaw > .03 and before - world.camera.yaw < angle * .4, "fine aim")
	axis(JOY_AXIS_RIGHT_Y, -.85)
	await ticks(55)
	axis(JOY_AXIS_RIGHT_Y, .0)
	expect(-world.camera.basis.z.y > .9999, "right stick reaches overhead on a deck")
	tap(JOY_BUTTON_RIGHT_STICK)
	await ticks(2)
	expect(absf(world.camera.yaw) < .02, "right stick press recenters")
	axis(JOY_AXIS_LEFT_Y, .0)
	axis(JOY_AXIS_LEFT_X, .59)
	await ticks(10)
	expect(absf(pad.move.x - .5) < .01, "partial analog movement")
	expect(absf(run.player.velocity.x - 6.) < .3, "half speed on wood")
	axis(JOY_AXIS_LEFT_Y, -1.)
	axis(JOY_AXIS_LEFT_X, 1.)
	expect(pad.move.is_equal_approx(Vector3(1., .0, -1.).normalized()), "diagonal limit")
	axis(JOY_AXIS_LEFT_X, .0)
	axis(JOY_AXIS_LEFT_Y, .0)
	await ticks(12)
	tap(JOY_BUTTON_A)
	await ticks(2)
	expect(run.player.velocity.y > 5., "short jump press")
	axis(JOY_AXIS_LEFT_X, -.38)
	tap(JOY_BUTTON_X)
	await ticks(2)
	expect(run.player.velocity.x < -15. and run.player.dash_cooldown > .7, "full directional dash")
	axis(JOY_AXIS_LEFT_X, .0)
	var hero := run.player as Canopy.Duel.Climber
	button(JOY_BUTTON_B, true)
	await ticks(32)
	expect(hero.air_braking and hero.position.y > 2.3 and hero.velocity.y < .0,
			"the brake preserves the height of the jump")
	await ticks(10)
	expect(hero.air_braking and absf(hero.velocity.y + 5.) < .01
			and absf(hero.velocity.x) < 13., "hold B to glide after a dash")
	button(JOY_BUTTON_B, false)
	await ticks(2)
	expect(not hero.air_braking and hero.velocity.y < .0, "release B to coast")
	tap(JOY_BUTTON_A)
	await ticks(1)
	expect(hero.velocity.y > 9., "tap A to double jump after braking")


func brake_and_pause():
	await restart()
	var hero := run.player as Canopy.Duel.Climber
	hero.spawn(Vector3(30., 50., 1.))
	hero.velocity = Vector3.DOWN * 10.
	await ticks(8)
	button(JOY_BUTTON_B, true)
	await ticks(16)
	var charge := hero.air_brake_left
	tap(JOY_BUTTON_START)
	await ticks(2)
	expect(paused and hero.air_brake_left == charge, "pause freezes the brake gauge")
	tap(JOY_BUTTON_START)
	await ticks(20)
	expect(pad.brake_held and hero.air_braking and hero._air_jump
			and absf(hero.velocity.y + hero.tuning.brake_fall) < .5
			and is_equal_approx(hero.air_brake_left, charge - 20. / 60.),
			"holding B through pause continues the glide without jumping")

	physical(KEY_V, true)
	tap(JOY_BUTTON_START)
	button(JOY_BUTTON_B, false)
	tap(JOY_BUTTON_A)
	await ticks(2)
	expect(not pad.brake_held and hero.air_braking and hero._air_jump, "V takes over the glide")
	button(JOY_BUTTON_B, true)
	tap(JOY_BUTTON_START)
	physical(KEY_V, false)
	tap(JOY_BUTTON_START)
	await ticks(2)
	expect(pad.brake_held and hero.air_braking and hero._air_jump, "B takes over the glide")
	button(JOY_BUTTON_B, false)
	await ticks(2)

	for use_pad in [false, true]:
		hero.spawn(Vector3(30., 50., 1.))
		await ticks(8)
		if use_pad:
			button(JOY_BUTTON_B, true)
		else:
			physical(KEY_V, true)
		await ticks(6)
		tap(JOY_BUTTON_START)
		if use_pad:
			button(JOY_BUTTON_B, false)
			tap(JOY_BUTTON_A)
		else:
			physical(KEY_V, false)
			physical(KEY_SPACE, true)
			physical(KEY_SPACE, false)
		await ticks(20)
		expect(not paused and not hero.air_braking and hero._air_jump and hero.velocity.y < -10.,
				"menu confirmation preserves the air jump with " + ("A" if use_pad else "Space"))

	physical(KEY_V, true)
	await ticks(5)
	world.pause(true)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	physical(KEY_V, false)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	physical(KEY_SPACE, true)
	physical(KEY_SPACE, false)
	await ticks(2)
	expect(not paused and hero._air_jump and hero.velocity.y < .0, "focus loss cancels the brake")

	button(JOY_BUTTON_B, true)
	await ticks(5)
	keyboard.move(Vector2(4., .0))
	Input.joy_connection_changed.emit(device, false)
	expect(paused and not pad.brake_held, "losing a held B pauses even when aiming with the mouse")
	keyboard.press(KEY_ESCAPE)
	await ticks(2)
	expect(not paused and hero._air_jump and hero.velocity.y < .0, "disconnect preserves the air jump")
	Input.joy_connection_changed.emit(device, true)

	button(JOY_BUTTON_A, true)
	await ticks(16)
	tap(JOY_BUTTON_START)
	tap(JOY_BUTTON_DPAD_DOWN)
	keyboard.press(KEY_ENTER)
	await settle()
	expect(not pad.jump_held and not run.started and hero.grounded, "retry discards the previous glide")
	button(JOY_BUTTON_A, false)
	for use_pad in [false,true]:
		hero.spawn(Vector3(22,54,16))
		if use_pad: button(JOY_BUTTON_B,true)
		else: physical(KEY_V,true)
		await ticks(4)
		expect(hero.air_braking,"brake before retry")
		tap(JOY_BUTTON_START)
		select("retry")
		await settle()
		tap(JOY_BUTTON_A)
		await ticks(5)
		expect(not hero.grounded and not hero.air_braking and hero.air_brake_left==hero.tuning.brake_capacity,
				"holding brake through retry cannot drain a fresh gauge")
		if use_pad: button(JOY_BUTTON_B,false)
		else: physical(KEY_V,false)


func hold_dive(use_pad: bool, down: bool):
	if use_pad:
		button(JOY_BUTTON_LEFT_STICK, down)
	else:
		physical(KEY_X, down)


func dive_and_pause():
	await restart()
	var hero := run.player as Canopy.Duel.Climber
	for use_pad in [false, true]:
		var key := "Left Stick" if use_pad else "X"
		hero.spawn(Vector3(30., 50., 1.))
		hero.velocity = Vector3.UP * 2.
		hold_dive(use_pad, true)
		await ticks(2)
		expect(hero.velocity.y > .0 and not hero.diving, key + " waits for descent")
		await ticks(8)
		expect(hero.velocity.y < .0 and hero.diving, key + " dives on descent")

		tap(JOY_BUTTON_START)
		await ticks(2)
		tap(JOY_BUTTON_START)
		await ticks(2)
		expect(not paused and hero.diving, key + " held across pause continues the dive")
		tap(JOY_BUTTON_START)
		hold_dive(use_pad, false)
		tap(JOY_BUTTON_START)
		await ticks(2)
		expect(not hero.diving, key + " released while paused ends the dive")

		tap(JOY_BUTTON_START)
		hold_dive(use_pad, true)
		expect(paused and hud.page == PAGE.PAUSE and not world.quitting,
				key + " leaves the pause menu open")
		tap(JOY_BUTTON_START)
		await ticks(2)
		expect(not paused and hero.velocity.y < .0 and not hero.diving,
				key + " pressed in the menu cannot start a dive on resume")
		hold_dive(use_pad, false)
		hold_dive(use_pad, true)
		await ticks(2)
		expect(hero.diving, key + " starts a fresh dive")
		hold_dive(use_pad, false)
		await ticks(1)
		expect(not hero.diving, key + " release ends the dive immediately")


func paused_rope_jump():
	var hero := run.player as Canopy.Duel.Climber
	for use_pad in [false,true]:
		var short_jump := .0
		for action in ["release","pause release","pause hold"]:
			await restart()
			axis(JOY_AXIS_TRIGGER_RIGHT,1.)
			await ticks(48)
			expect(hero.hooked,"swing before pausing")
			if use_pad: button(JOY_BUTTON_A,true)
			else: physical(KEY_SPACE,true)
			await ticks(1)
			if action!="release": tap(JOY_BUTTON_START)
			if action!="pause hold":
				if use_pad: button(JOY_BUTTON_A,false)
				else: physical(KEY_SPACE,false)
			if action!="release": tap(JOY_BUTTON_START)
			axis(JOY_AXIS_TRIGGER_RIGHT,.0)
			await ticks(1)
			match action:
				"release": short_jump = hero.velocity.y
				"pause release":
					expect(is_equal_approx(hero.velocity.y,short_jump),"releasing in pause trims rope lift")
				"pause hold":
					expect(hero.velocity.y>short_jump+2.,"hold through pause keeps the full launch")
					if use_pad: button(JOY_BUTTON_A,false)
					else: physical(KEY_SPACE,false)


func steer_swing():
	await restart()
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.)
	await ticks(40)
	var anchor := run.player.anchor
	axis(JOY_AXIS_RIGHT_X, 1.)
	await ticks(12)
	axis(JOY_AXIS_RIGHT_X, .0)
	expect(run.player.hooked and run.player.anchor == anchor and run.player.velocity.x > 6.,
			"turn a swing with only the right stick and trigger")
	axis(JOY_AXIS_LEFT_Y, 1.)
	await ticks(8)
	var hero := run.player as Canopy.Duel.Climber
	expect(hero.hooked and not hero.air_braking and hero.anchor==anchor and hero._steer.length()>.95,
			"pull back to steer on RT")
	axis(JOY_AXIS_LEFT_Y, .0)
	button(JOY_BUTTON_B, true)
	await ticks(3)
	expect(hero.hooked and hero.air_braking and hero.anchor==anchor and hero._steer==Vector3.ZERO,
			"B slows a swing without steering")
	button(JOY_BUTTON_B, false)
	button(JOY_BUTTON_A, true)
	await ticks(3)
	axis(JOY_AXIS_TRIGGER_RIGHT, .94)
	await ticks(4)
	expect(not hero.hooked and hero.velocity.y>10. and not pad.swing, "A jumps clear of a held trigger")
	button(JOY_BUTTON_A, false)
	axis(JOY_AXIS_RIGHT_X, -1.)
	for i in 20:
		await ticks(1)
		if run.can_grapple:
			break
	axis(JOY_AXIS_RIGHT_X, .0)
	expect(run.can_grapple and not hero.hooked, "a new target waits for a fresh press")
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.)
	await ticks(2)
	expect(hero.hooked and pad.swing, "squeeze again for a fresh rope")
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)


func grapple_and_pause():
	await restart()
	axis(JOY_AXIS_TRIGGER_RIGHT, .26)
	await ticks(3)
	expect(not run.player.hooked, "trigger threshold")
	axis(JOY_AXIS_TRIGGER_RIGHT, .77)
	await ticks(9)
	var grip := run.bark_grip(run.player.chest(),run.player.anchor)
	expect(run.player.hooked and grip.is_finite() and grip.y>9., "trigger catches a high bough")
	axis(JOY_AXIS_TRIGGER_RIGHT, .24)
	expect(pad.swing, "trigger hysteresis")
	var rope := run.player.rope_length
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	await ticks(5)
	expect(run.player.rope_length < rope, "reel in")
	rope = run.player.rope_length
	button(JOY_BUTTON_RIGHT_SHOULDER, true)
	expect(pad.wind == .0, "opposing shoulders cancel")
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	await ticks(5)
	button(JOY_BUTTON_RIGHT_SHOULDER, false)
	expect(run.player.rope_length > rope and pad.wind == .0, "pay out")
	axis(JOY_AXIS_TRIGGER_LEFT, .85)
	await ticks(3)
	expect(run.lock_index > 0, "hold rival tracking")
	axis(JOY_AXIS_TRIGGER_LEFT, .0)
	await ticks(2)
	expect(run.lock_index == -1, "stop tracking")
	button(JOY_BUTTON_BACK, true)
	expect(pad.scores, "hold standings")
	button(JOY_BUTTON_X, true)
	tap(JOY_BUTTON_START)
	var frozen := run.player.position
	await ticks(11)
	expect(paused and hud.page == PAGE.PAUSE and frozen == run.player.position, "freeze on pause")
	expect(not pad.scores and not pad.swing, "pause neutralizes held controls")
	button(JOY_BUTTON_BACK, false)
	button(JOY_BUTTON_X, false)
	select("guide")
	tap(JOY_BUTTON_B)
	expect(hud.page == PAGE.PAUSE and paused, "guide returns to pause")
	tap(JOY_BUTTON_START)
	await ticks(3)
	expect(not paused and run.player.hooked, "uninterrupted trigger survives pause")
	expect(run.player.dash_cooldown == .0, "no queued dash on resume")
	tap(JOY_BUTTON_START)
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.)
	axis(JOY_AXIS_LEFT_Y, -.82)
	tap(JOY_BUTTON_B)
	await ticks(3)
	expect(not run.player.hooked and not pad.swing, "pause release and re-press cannot rehook")
	expect(pad.move == Vector3.ZERO, "pause navigation never runs")
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	axis(JOY_AXIS_LEFT_Y, .0)
	tap(JOY_BUTTON_START)
	select("retry")
	await settle()
	expect(not paused and not run.started and run.player.grounded, "clean retry")


func simultaneous_bindings():
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.)
	await ticks(4)
	keyboard.key(KEY_F, true)
	axis(JOY_AXIS_TRIGGER_RIGHT, .1)
	await ticks(3)
	expect(run.player.hooked, "keyboard hold survives RT release")
	axis(JOY_AXIS_TRIGGER_RIGHT, .95)
	keyboard.key(KEY_F, false)
	await ticks(2)
	expect(run.player.hooked, "RT survives keyboard release")
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	await ticks(2)
	expect(not run.player.hooked, "last grapple binding releases")
	keyboard.mouse(MOUSE_BUTTON_RIGHT, true)
	axis(JOY_AXIS_TRIGGER_LEFT, .9)
	axis(JOY_AXIS_TRIGGER_LEFT, .0)
	await ticks(2)
	expect(run.lock_index > 0 and run.lock_key, "mouse lock survives trigger release")
	keyboard.mouse(MOUSE_BUTTON_RIGHT, false)
	keyboard.key(KEY_TAB, true)
	tap(JOY_BUTTON_BACK)
	expect(hud._show_scores and not pad.scores, "independent standings bindings")
	keyboard.key(KEY_TAB, false)
	keyboard.press(KEY_C)
	expect(not pad.using_pad, "keyboard restores keyboard prompts")


func recover():
	await restart()
	var p := run.player as Canopy.Duel.Climber
	var perch: Vector3 = Canopy.Grove.STATIONS[4]
	var wood := run._ray(perch-Vector3.UP*9.,perch)
	expect(not wood.is_empty(), "underside of west recovery limb")
	if not wood:
		return
	p.anchor = wood.position
	p.spawn(p.anchor+Vector3(0,-3,-2))
	p.rope_length = p.chest().distance_to(p.anchor)
	p.hooked = true
	run.nearest_pad = 4
	world.camera._dolly = .0
	world.camera._focus = p.position
	axis(JOY_AXIS_TRIGGER_RIGHT, .95)
	await ticks(5)
	expect(run.low_grip>.0 and hud._recover_time>.0, "prompt appears as the trigger catches an underslung line")
	expect(hud._grip_label(hud._using_pad()) == "RT", "controller prompt matches the grapple trigger")
	tap(JOY_BUTTON_RIGHT_STICK)
	await ticks(4)
	expect(run.finding_grip() and p.hooked, "stick click targets a high grip before releasing")
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	await ticks(10)
	expect(run.finding_grip() and not p.hooked, "trigger release keeps the high target in view")
	axis(JOY_AXIS_TRIGGER_RIGHT, .98)
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	await ticks(12)
	expect(p.hooked and p.anchor.y>3. and run.low_grip==.0, "recast takes the high grip")
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	await ticks(3)
	keyboard.key(KEY_F, true)
	keyboard.key(KEY_F, false)
	expect(hud._grip_label(hud._using_pad()) == "F", "recast remembers a keyboard grip after release")
	keyboard.mouse(MOUSE_BUTTON_LEFT, true)
	keyboard.mouse(MOUSE_BUTTON_LEFT, false)
	expect(hud._grip_label(hud._using_pad()) == "LMB", "recast switches to the mouse")


func deliberate_reset():
	await restart()
	button(JOY_BUTTON_Y, true)
	await ticks(35)
	expect(pad.reset_fraction > .45 and not run.player.dead, "visible reset hold")
	button(JOY_BUTTON_Y, false)
	await ticks(31)
	expect(pad.reset_fraction == .0 and run.falls[0] == 0, "short reset cancels")
	button(JOY_BUTTON_Y, true)
	await ticks(48)
	tap(JOY_BUTTON_START)
	await ticks(26)
	tap(JOY_BUTTON_START)
	await ticks(25)
	expect(not run.player.dead and pad.reset_fraction == .0, "pause cancels reset")
	button(JOY_BUTTON_Y, false)
	button(JOY_BUTTON_Y, true)
	await ticks(62)
	expect(run.player.dead and run.falls[0] == 1 and run.recalled, "one deliberate recall")
	button(JOY_BUTTON_BACK, true)
	expect(pad.scores, "standings available during a fall")
	await ticks(173)
	expect(not run.player.dead and run.falls[0] == 1, "held reset cannot repeat across respawn")
	expect(pad.scores, "standings hold survives respawn")
	button(JOY_BUTTON_BACK, false)
	expect(not pad.scores, "release standings after respawn")
	button(JOY_BUTTON_Y, false)


func hotplug():
	await restart()
	axis(JOY_AXIS_LEFT_X, .38)
	axis(JOY_AXIS_TRIGGER_RIGHT, .97)
	button(JOY_BUTTON_BACK, true)
	await ticks(4)
	Input.joy_connection_changed.emit(DEVICE, false)
	expect(paused and not pad.using_pad, "active disconnect pauses")
	expect(not pad.scores and not pad.swing and pad.move == Vector3.ZERO, "clean disconnect")
	axis(JOY_AXIS_LEFT_X, .0)
	button(JOY_BUTTON_BACK, false)
	Input.joy_connection_changed.emit(REPLACEMENT, true)
	tap(JOY_BUTTON_START)
	expect(paused, "old device cannot resume")
	device = REPLACEMENT
	tap(JOY_BUTTON_START)
	await ticks(3)
	expect(not paused and not run.player.hooked, "reconnected device resumes cleanly")
	tap(JOY_BUTTON_START)
	select("home")
	expect(hud.page == PAGE.TITLE and not paused, "return to title")
	tap(JOY_BUTTON_START)
	await ticks(58)
	expect(hud.page == PAGE.PLAY and not run.started, "start from title")
	keyboard.press(KEY_C)
	Input.joy_connection_changed.emit(REPLACEMENT, false)
	expect(not paused, "unused pad loss does not interrupt mouse play")
	Input.joy_connection_changed.emit(REPLACEMENT, true)


func interruptions():
	await restart()
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_X)
	keyboard.press(KEY_ESCAPE)
	keyboard.press(KEY_ESCAPE)
	await ticks(3)
	expect(not run.started and not paused, "keyboard pause cancels buffered pad presses")
	await restart()
	axis(JOY_AXIS_LEFT_Y, -.81)
	axis(JOY_AXIS_RIGHT_X, -.82)
	axis(JOY_AXIS_TRIGGER_LEFT, .74)
	axis(JOY_AXIS_TRIGGER_RIGHT, .93)
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	button(JOY_BUTTON_Y, true)
	tap(JOY_BUTTON_A)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(5)
	expect(not run.started and not run.player.hooked, "loss of focus clears pending commands")
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	axis(JOY_AXIS_LEFT_Y, -.9)
	axis(JOY_AXIS_RIGHT_X, -.9)
	axis(JOY_AXIS_TRIGGER_RIGHT, .97)
	axis(JOY_AXIS_TRIGGER_LEFT, .97)
	await ticks(7)
	expect(not run.started and not pad.track and not pad.swing, "held axes quarantined on refocus")
	expect(pad.wind == .0 and pad.reset_fraction == .0, "held buttons ignored on refocus")
	expect(is_equal_approx(world.camera.yaw, Canopy.Chase.YAW), "no drift on refocus")
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	button(JOY_BUTTON_Y, false)
	axis(JOY_AXIS_LEFT_Y, .0)
	axis(JOY_AXIS_RIGHT_X, .0)
	axis(JOY_AXIS_TRIGGER_RIGHT, .0)
	axis(JOY_AXIS_TRIGGER_LEFT, .0)
	axis(JOY_AXIS_LEFT_X, .59)
	keyboard.key(KEY_A, true)
	await ticks(10)
	expect(run.player.velocity.x < -5., "keyboard movement overrides the left stick")
	keyboard.key(KEY_A, false)
	await ticks(21)
	expect(run.player.velocity.x > 4., "analog movement resumes after keyboard release")
	axis(JOY_AXIS_LEFT_X, .0)


func catch_rim():
	await restart()
	run.actors[2].spawn(Canopy.Grove.STATIONS[5])
	var hero := run.player as Canopy.Duel.Climber
	hero.spawn(Vector3(5.5,-.6,22.7))
	hero.velocity = Vector3(-8,-3,0)
	await ticks(22)


func shimmy(use_pad: bool, duration := 7, strength := 1.):
	await catch_rim()
	var hero := run.player as Canopy.Duel.Climber
	if use_pad: axis(JOY_AXIS_LEFT_X,strength)
	else: keyboard.key(KEY_D,true)
	await ticks(duration)
	var minimum := 3. if strength==1. else 1.
	expect(hero.grip.mode==hero.SurfaceGrip.Mode.LEDGE and hero.velocity.length()>minimum,"moving on a real rim")


func ledge_exits():
	var hero := run.player as Canopy.Duel.Climber
	for use_pad in [false,true]:
		for drop in [false,true]:
			await shimmy(use_pad,10)
			var out := hero.grip.normal
			if use_pad:
				if drop:
					axis(JOY_AXIS_LEFT_Y,1.)
					axis(JOY_AXIS_LEFT_Y,.0)
				else:
					tap(JOY_BUTTON_A)
				axis(JOY_AXIS_LEFT_X,.0)
			else:
				keyboard.press(KEY_S if drop else KEY_SPACE)
				keyboard.key(KEY_D,false)
			await ticks(1)
			expect(hero.grip.mode==hero.SurfaceGrip.Mode.FREE and (hero.velocity.y<.0)==drop,
					"exit follows the press before steering release")
			if drop:
				await ticks(4)
				if use_pad: tap(JOY_BUTTON_A)
				else: keyboard.press(KEY_SPACE)
				await ticks(1)
			expect(hero.velocity.dot(out)>6. and hero.velocity.y>9. and hero._air_jump,
					"push clear without spending the air jump")
			await ticks(8)
			if use_pad: tap(JOY_BUTTON_A)
			else: keyboard.press(KEY_SPACE)
			await ticks(1)
			expect(not hero._air_jump and hero.velocity.y>9.,"jump again after leaving the rim")
		for strength: float in ([1.,.38,.45,.52,-.45] if use_pad else [1.]):
			for gap in [0,1,2,3,6]:
				await shimmy(use_pad,7 if strength==1. else 12,strength)
				if use_pad: axis(JOY_AXIS_LEFT_X,.0)
				else: keyboard.key(KEY_D,false)
				if gap: await ticks(gap)
				expect(hero.grip.jumps_away(Vector2.ZERO)==(gap<3),"hint follows the last lateral input")
				var out := hero.grip.normal
				if use_pad: tap(JOY_BUTTON_A)
				else: keyboard.press(KEY_SPACE)
				await ticks(1)
				if gap>=3:
					expect(hero.grip.mode==hero.SurfaceGrip.Mode.MANTLE,"let the shimmy settle to pull up")
				else:
					expect(hero.velocity.y>9. and hero.velocity.dot(out)>6. and hero._air_jump,
							"jump off %d ticks after releasing the shimmy"%gap)
		await shimmy(use_pad)
		if use_pad:
			axis(JOY_AXIS_LEFT_X,.0)
			axis(JOY_AXIS_LEFT_Y,-1.)
			tap(JOY_BUTTON_A)
		else:
			keyboard.key(KEY_D,false)
			keyboard.key(KEY_W,true)
			keyboard.press(KEY_SPACE)
		await ticks(1)
		expect(hero.grip.mode==hero.SurfaceGrip.Mode.MANTLE,"up wins over shimmy momentum")
		if use_pad: axis(JOY_AXIS_LEFT_Y,.0)
		else: keyboard.key(KEY_W,false)


func partial_stick():
	var hero := run.player as Canopy.Duel.Climber
	var grip := hero.grip
	for strength: float in [.20,.25,-.32]:
		await catch_rim()
		var start := hero.position
		axis(JOY_AXIS_LEFT_X,strength)
		await ticks(24)
		var moving := absf(strength)>.2
		var travel := (hero.position-start).dot(Vector3.UP.cross(grip.normal))
		expect(grip.mode==grip.Mode.LEDGE and (absf(travel)>.1)==moving,"slow shimmy or neutral drift")
		expect(grip.jumps_away(Vector2(pad.move.x,0))==moving,"hint follows a slow shimmy")
		if strength<.0:
			axis(JOY_AXIS_LEFT_X,.0)
			await ticks(2)
		tap(JOY_BUTTON_A)
		await ticks(1)
		if moving:
			expect(grip.mode==grip.Mode.FREE and hero.velocity.y>9.,"leap from a slow shimmy")
		else:
			expect(grip.mode==grip.Mode.MANTLE,"small stick drift keeps the resting pull-up")
		axis(JOY_AXIS_LEFT_X,.0)
	for held in [false,true]:
		await shimmy(true,8,.75)
		axis(JOY_AXIS_LEFT_Y,.32)
		await ticks(1)
		expect(grip.mode==grip.Mode.LEDGE,"shallow diagonal keeps the grip")
		axis(JOY_AXIS_LEFT_Y,.48)
		if held: await ticks(1)
		axis(JOY_AXIS_LEFT_Y,.0)
		await ticks(1)
		expect(grip.mode==grip.Mode.FREE and hero.velocity.y<.0,"tap and hold agree on dropping")
		axis(JOY_AXIS_LEFT_X,.0)


func dash_buffer():
	var hero := run.player
	var pulses := []
	run.dashed.connect(func(who):
		if who==0: pulses.append(Engine.get_physics_frames()))
	for lead in [2,4,6]:
		await restart()
		hero.spawn(Vector3(32,45,0))
		pulses.clear()
		tap(JOY_BUTTON_X)
		await ticks(51-lead)
		axis(JOY_AXIS_LEFT_X,1.)
		tap(JOY_BUTTON_X)
		await ticks(1)
		axis(JOY_AXIS_LEFT_X,.0)
		await ticks(lead-1)
		expect(pulses.size()==1,"buffer never cuts cooldown")
		await ticks(3)
		if lead==6:
			expect(pulses.size()==1,"ignore attempts before the buffer")
		else:
			expect(pulses.size()==2 and pulses[1]-pulses[0]==51 and hero.velocity.x>17.,
					"keep the buffered dash bearing at -%d ticks"%lead)
	await restart()
	hero.spawn(Vector3(32,45,0))
	pulses.clear()
	keyboard.press(KEY_SHIFT)
	await ticks(49)
	keyboard.press(KEY_SHIFT)
	await ticks(1)
	world.pause(true)
	world.pause(false)
	await ticks(4)
	expect(pulses.size()==1,"pause discards a pending dash")
	for use_pad in [false,true]:
		for lead in [1,3]:
			await restart()
			hero.spawn(Vector3(32,45,0))
			hero.dash_cooldown = float(lead)/60.
			if use_pad:
				axis(JOY_AXIS_LEFT_X,1.)
				tap(JOY_BUTTON_X)
				axis(JOY_AXIS_LEFT_X,.0)
			else:
				keyboard.key(KEY_D,true)
				keyboard.press(KEY_SHIFT)
				keyboard.key(KEY_D,false)
			await ticks(lead+1)
			expect(hero.velocity.x>20.,"release after a directional dash before the next tick")
		await restart()
		hero.spawn(Vector3(32,45,0))
		if use_pad:
			tap(JOY_BUTTON_X)
			axis(JOY_AXIS_LEFT_X,-1.)
		else:
			keyboard.press(KEY_SHIFT)
			keyboard.key(KEY_A,true)
		await ticks(1)
		expect(hero.velocity.x< -20.,"direction arriving with a neutral dash still steers")
		if use_pad: axis(JOY_AXIS_LEFT_X,.0)
		else: keyboard.key(KEY_A,false)


func finish_menu():
	await restart()
	run.scores[0] = run.target - 1
	run._eliminate(run.actors[1], run.player)
	await ticks(74)
	expect(hud.page == PAGE.FINISH and run.winner == 0, "real finish menu")
	tap(JOY_BUTTON_A)
	expect(hud.page == PAGE.FINISH, "confirmation guard")
	await ticks(33)
	tap(JOY_BUTTON_A)
	await settle()
	expect(hud.page == PAGE.PLAY and not run.started, "rematch without accidental jump")
	run.scores[1] = run.target - 1
	run._eliminate(run.player, run.actors[1])
	await ticks(106)
	tap(JOY_BUTTON_B)
	expect(hud.page == PAGE.TITLE, "back from results")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hud = world.hud
	pad = world.controller
	keyboard = Keyboard.new(root, world)
	run.bot_random.seed = 15
	for id in Input.get_connected_joypads():
		Input.joy_connection_changed.emit(id, false)
	Input.joy_connection_changed.emit(device, true)
	await menus_and_intro()
	await sticks_and_actions()
	await brake_and_pause()
	await dive_and_pause()
	await paused_rope_jump()
	await steer_swing()
	await grapple_and_pause()
	await simultaneous_bindings()
	await recover()
	await deliberate_reset()
	await interruptions()
	await ledge_exits()
	await partial_stick()
	await dash_buffer()
	await hotplug()
	await finish_menu()
	print("Controller  ", checks, " checks  ", failures, " failures")
	world.shutdown(1 if failures else 0)
