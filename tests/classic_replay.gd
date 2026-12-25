extends SceneTree
## Deterministic input playback for visual inspection, driven at 60 physics Hz.
var world
var out := ""
var failed := false
var saw_swing := false
var saw_tumble := false
var saw_respawn := false
var saw_pause := false
var saw_jump := false


func expect(ok: bool, description: String):
	if not ok and not failed:
		push_error(description)
		failed = true


func _initialize():
	start.call_deferred()


func key(code: Key, down: bool):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	root.push_input(event)


func hook(down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event)


func capture(number: int):
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	expect(picture.save_png(out + "/frame-%04d.png" % number) == OK, "Screenshot failed")


func start():
	seed(47)
	world = load("res://scenes/cloud_circuit.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.session.bot_random.seed = 16
	out = ProjectSettings.globalize_path("res://../build/review/play")
	DirAccess.make_dir_recursive_absolute(out)
	var a = world.session.player
	for f in 840:
		await physics_frame
		# Line up the orb, pendulum past it, then dash across the far lip.
		if f <= 100:
			world.pitch = lerpf(-0.094, 0.13, smoothstep(58, 100, f))
		elif f <= 290:
			world.pitch = lerpf(0.13, -0.23, smoothstep(207, 274, f))
		elif f <= 390:
			world.yaw = -PI * smoothstep(292, 380, f)
			world.pitch = lerpf(-0.23, 0.12, smoothstep(333, 383, f))
		elif f <= 560:
			world.pitch = lerpf(0.12, 0.38, smoothstep(431, 485, f))
		elif f <= 640:
			world.pitch = lerpf(0.38, -0.3, smoothstep(563, 635, f))
		match f:
			105:
				hook(true)
			230:
				hook(false)
				key(KEY_W, true)
			240:
				key(KEY_SHIFT, true)
			241:
				key(KEY_SHIFT, false)
			255:
				key(KEY_W, false)
			267:
				key(KEY_S, true)
			288:
				key(KEY_S, false)
			395:
				hook(true)
			465:
				key(KEY_Q, true)
			490:
				key(KEY_D, true)
			511:
				key(KEY_Q, false)
			530:
				key(KEY_D, false)
			548:
				hook(false)
			733:
				key(KEY_SPACE, true)
			737:
				key(KEY_SPACE, false)
			790:
				key(KEY_ESCAPE, true)
			791:
				key(KEY_ESCAPE, false)
			820:
				key(KEY_ESCAPE, true)
			821:
				key(KEY_ESCAPE, false)
		saw_swing = saw_swing or (a.hooked and not a.grounded and a.velocity.length() > 10)
		if a.dead and a.ragdoll_active:
			var rag = world.rigs[0].fallen
			expect(rag and rag.bodies.size() == 6, "Missing physical ragdoll segments")
			if rag:
				for body in rag.bodies.values():
					expect(
						body.global_position.distance_to(a.chest()) < 2.0,
						"Detached ragdoll segment"
					)
			saw_tumble = true
		elif saw_tumble and a.protection > 0:
			saw_respawn = true
		if f > 737 and a.velocity.y > 4 and not a.dead:
			saw_jump = true
		saw_pause = saw_pause or paused
		if f % 120 == 0:
			print(
				f,
				"  pos ",
				a.position.snapped(Vector3.ONE * 0.1),
				"  speed ",
				snappedf(a.velocity.length(), 0.1),
				"  hooked ",
				a.hooked,
				"  dead ",
				a.dead,
				"  KOs ",
				world.session.kills
			)
		if (
			DisplayServer.get_name() != "headless"
			and (
				f
				in [
					12,
					56,
					100,
					117,
					145,
					183,
					212,
					252,
					265,
					290,
					337,
					379,
					450,
					493,
					528,
					610,
					655,
					687,
					765,
					805
				]
			)
		):
			capture(f)
	expect(saw_swing and saw_tumble and saw_respawn, "Incomplete swing, fall or respawn")
	expect(saw_pause and not paused and saw_jump, "Pause, resume or grounded jump failed")
	expect(world.session.kills >= 1, "Replay missed the dash KO")
	if not failed:
		print("Replay passed with a KO, articulated fall, respawn, jump and pause.")
	world.shutdown(1 if failed else 0)
