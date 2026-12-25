extends SceneTree
## Fixed-step input and reticle checks with controlled runner collisions.

const Match := preload("res://scripts/match.gd")
const Arena := preload("res://scripts/arena.gd")

var session := Match.new()
var arena := Arena.new()
var camera := Camera3D.new()
var sky_changes := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event)


func _mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	root.push_input(event)


func _run() -> void:
	seed(42)
	root.add_child(arena)
	root.add_child(camera)
	root.add_child(session)
	session.setup(arena, camera)
	# Keep the opponents stationary until the collision scenarios.
	for pilot in session._pilots:
		pilot.wait = 100.0
	session.notice.connect(
		func(message):
			if message == "Sky shift!":
				sky_changes += 1
	)
	var player := session.player
	camera.position = Vector3(0, 3, 23)
	camera.look_at(Match.ORB)
	await _ticks(8)
	_expect(player.grounded and not player.dead, "Player did not settle on the launch pad")
	_expect(session.can_grapple and session.aiming_orb, "Reticle missed the central orb")
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _ticks(86)
	_expect(player.hooked and sky_changes == 1, "Orb grapple failed to change the sky")
	_expect(player.position.z < 3 and player.velocity.length() > 10, "Swing lost momentum")
	_expect(
		player.chest().distance_to(player.anchor) <= player.rope_length + 0.05,
		"Rope constraint allowed overstretch"
	)
	var length := player.rope_length
	_key(KEY_Q, true)
	await _ticks(5)
	_key(KEY_Q, false)
	_expect(player.rope_length < length, "Q did not shorten rope")
	_mouse(MOUSE_BUTTON_WHEEL_DOWN, true)
	_mouse(MOUSE_BUTTON_WHEEL_DOWN, false)
	await _ticks(2)
	_expect(player.rope_length > length, "Mouse wheel did not extend rope")
	_mouse(MOUSE_BUTTON_LEFT, false)
	_key(KEY_D, true)
	await _ticks(7)
	_key(KEY_D, false)
	_expect(not player.hooked and player.velocity.x > 1.0, "Release or air steering failed")

	_key(KEY_R, true)
	_key(KEY_R, false)
	await _ticks(2)
	_expect(player.dead and player.death_left > 1.0, "Reset missed tumble state")
	await _ticks(102)
	_expect(not player.dead and player.protection > 1.0, "Respawn or spawn shield failed")
	await _ticks(92)
	_expect(player.protection <= 0.0, "Spawn protection did not expire")

	var rival := session.actors[1]
	rival.spawn(player.position + Vector3.RIGHT * 3)
	rival.protection = 0
	_key(KEY_D, true)
	await _ticks(3)
	_key(KEY_D, false)
	await _ticks(3)
	_key(KEY_D, true)
	await _ticks(2)
	_expect(player.dash_cooldown == 0.0, "Double-tapping movement still dashed")
	_key(KEY_SHIFT, true)
	await _ticks(8)
	_key(KEY_D, false)
	_expect(player.dash_cooldown > 0.0, "Shift did not dash")
	_expect(rival.dead and rival.velocity.y > 0, "Faster runner did not knock out and launch rival")
	_expect(session.kills == 1 and not player.dead, "KO credited incorrectly")

	await _ticks(54)
	_expect(player.dash_cooldown == 0.0, "Holding Shift repeated a dash")
	_key(KEY_SHIFT, false)
	player.spawn(Vector3(0, 6, 18))
	_key(KEY_SHIFT, true)
	_key(KEY_SHIFT, false)
	await _ticks(2)
	_expect(player.velocity.z < -20.0, "Shift alone should dash forward in midair")

	var shielded := session.actors[2]
	player.spawn(Vector3(0, 6, 18))
	shielded.spawn(player.position + Vector3.RIGHT * 1.2)
	player.velocity = Vector3.RIGHT * 22
	await _ticks(2)
	_expect(
		not shielded.dead and shielded.velocity.x > 0, "Shield failed to convert KO into a bump"
	)

	var tied := session.actors[3]
	player.spawn(Vector3(0, 6, -18))
	tied.spawn(player.position + Vector3.RIGHT * 1.2)
	player.protection = 0
	tied.protection = 0
	player.velocity = Vector3.RIGHT * 15
	tied.velocity = Vector3.LEFT * 15
	await _ticks(2)
	_expect(
		not player.dead and not tied.dead and session.kills == 1, "Equal-speed impact caused a KO"
	)

	player.global_position = Vector3.DOWN * 23
	await _ticks(2)
	_expect(player.dead, "Falling through the arena did not trigger death")
	if failures == 0:
		print("Gameplay passed: swing, reel, sky, steering, dash, KO, shield, tie and respawn.")
	quit(1 if failures else 0)
