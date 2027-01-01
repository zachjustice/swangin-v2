extends SceneTree

const ArenaInput := preload("res://scripts/playback.gd")
const Soundscape := preload("res://scripts/soundscape.gd")
const Duel := preload("res://scripts/duel.gd")
var failed := false


func _initialize():
	audit.call_deferred()


func expect(ok: bool, reason: String):
	if not ok:
		push_error(reason)
		failed = true


func audit():
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(1280,720)
	seed(47)
	var world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var run: Duel = world.session
	run.bot_random.seed = 16
	var input := ArenaInput.new(root, world)
	var mix := Soundscape.new()
	world.add_child(mix)
	mix.setup(run, world.camera)
	var record := AudioEffectRecord.new()
	var output := OS.get_cmdline_user_args()
	if not output.is_empty():
		AudioServer.add_bus_effect(0, record)
		record.set_recording_active(true)
	var voices := mix.get_child_count()
	await exercise(world, run, mix, input)
	expect(mix.get_child_count() == voices, "The active voice pool grew")
	if not output.is_empty():
		record.set_recording_active(false)
		var take := record.get_recording()
		expect(take.get_length() > 10., "Capture requires a real-time run")
		expect(take.save_to_wav(output[0]) == OK, "Failed to save mix")
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	await check_points(run, mix)
	mix.stop_all()
	for voice in mix.get_children():
		expect(not voice.playing and not voice.stream, "Unreleased audio")
	print("Arena audio check ", "failed" if failed else "passed", " across ", voices, " voices")
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		await process_frame
	world.shutdown(int(failed))


func check_points(run: Duel, mix: Soundscape):
	run.target = 5
	run.scores[0] = 1
	mix._last_hit = null
	run.player.hooked = false
	run.actors[1].grounded = true
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(mix._last_hit==mix.PLANTED,"Silent deck strike")
	run.player.hooked = true
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(mix._last_hit==mix.SWEEP,"Silent swing strike")
	run.player.hooked = false
	run.actors[1].grounded = false
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(mix._last_hit==mix.SHOULDER,"Silent aerial strike")
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(mix._last_hit==mix.COUNTER,"Repeated hit did not vary")
	run.scores[0] = 10
	run.chains[0] = 1
	run.target = 0
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(not mix._cadence.playing, "Endless scores ended with a chord")
	run.target = 10
	mix.set_music(false)
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(not mix._cadence.playing, "Muted win played a chord")
	expect(mix._near[mix._next_near - 1].stream == mix.BADGE, "Muted win missed the steel cue")
	mix.set_music(true)
	run.scored.emit(0, 1, Vector3.ZERO)
	expect(mix._cadence.playing, "Silent winning point")
	mix.set_music(false)
	for f in 25:
		await physics_frame
	expect(not mix._cadence.playing, "Music switch left a ringing chord")


func exercise(world, run: Duel, mix: Soundscape, input: ArenaInput):
	for tick in 24:
		await physics_frame
	expect(mix._ridge.playing and mix._valley.playing, "Silent title")
	mix.rollover()
	mix.confirmed()
	mix.set_music(false)
	for tick in 42:
		await physics_frame
	expect(not mix._ridge.playing and mix._valley.playing, "Music mute changed ambience")
	mix.set_music(true)
	world.start(false)
	for tick in 60:
		await physics_frame
	input.key(KEY_ALT,true,KEY_LOCATION_LEFT)
	input.press(KEY_W)
	var spool := false
	var wind := false
	for tick in 100:
		await physics_frame
		spool = spool or mix._spool.playing
		wind = wind or mix._wind.playing
	expect(spool and wind and run.player.hooked, "Canyon swing did not play its movement layers")
	expect(mix._hunt.playing and mix._phase==0, "Swing did not keep the active score")
	world.pause(true)
	for tick in 35:
		await physics_frame
	expect(paused and mix._hunt.volume_db< -20., "Paused score failed to duck")
	world.pause(false)
	input.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	for side: float in [-1.,1.]:
		var before := mix._next_field
		var bearing: Vector3 = world.camera.global_basis.x*side
		run.actors[1].position = run.player.position+bearing*4.
		run.approaching.emit(1)
		var cue := mix._field[before]
		expect(cue.stream==mix.FLYBY and mix._next_field==(before+1)%mix._field.size(), "Swing warning did not use a single spatial voice")
		expect(bearing.dot((cue.global_position-world.camera.global_position).normalized())>.99, "Incorrect incoming bearing")
	for winner in [0,1]:
		world.start(false)
		run.target = 1
		for brain in run._brains:
			brain.wait = 100.
		var rival := run.actors[1]
		rival.spawn(run.player.position + Vector3.RIGHT * (3. if winner == 0 else 1.34))
		rival.protection = 0.
		run._kit(1-winner).hp = 20.
		for f in 26:
			await physics_frame
		expect(mix._phase == 0, "Rematch did not reset ambience")
		if winner == 0:
			input.key(KEY_D, true)
			input.press(KEY_SHIFT)
		else:
			rival.velocity = Vector3.LEFT * 21.
		for f in 16:
			await physics_frame
		input.key(KEY_D, false)
		expect(run.state == Duel.SETTLE and run.winner == winner, "Hit failed to end the duel")
		for f in 64:
			await physics_frame
		expect(mix._coda.playing, "Silent ending")
		expect(mix._coda.stream == (mix.VICTORY if winner==0 else mix.DEFEAT), "Wrong ending cue")
		for f in 330:
			await process_frame
