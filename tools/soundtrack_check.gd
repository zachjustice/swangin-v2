extends SceneTree
## After import, check headless playback with
## godot --headless --path game --fixed-fps 60 --script ../tools/soundtrack_check.gd
## To record in real time, use --max-fps 60 and append -- /path/to/mix.wav
## or -- --bout /path/to/bout.wav for the five-KO demo.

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
	var bout := output.has("--bout")
	output.erase("--bout")
	if not output.is_empty():
		AudioServer.add_bus_effect(0, record)
		record.set_recording_active(true)
	var voices := mix.get_child_count()
	if bout:
		run.bot_random.seed = ArenaInput.SHOWCASE_SEED
		var heard: Array[AudioStream] = []
		run.scored.connect(func(w, _v, _where):
			if w == 0:
				heard.append(mix._last_hit)
				print("KO ", run.scores[0], " at ", snappedf(run.elapsed,.01),
					" s, ", mix._last_hit.resource_path.get_file()))
		for f in ArenaInput.SHOWCASE_FRAMES:
			await physics_frame
			input.demo(f)
		expect(run.winner == 0 and run.scores[0] == 5 and run.state == Duel.WON, "Bout diverged")
		expect(heard.size()==5 and heard.back()==mix.BLOW and mix.PLANTED in heard and
				mix.SWEEP in heard, "Missing deck, swing or finishing contact")
		expect(mix._coda.stream == mix.VICTORY, "Bout missed the winning cue")
	else:
		await exercise(world, run, mix, input)
	expect(mix.get_child_count() == voices, "The active voice pool grew")
	if not output.is_empty():
		record.set_recording_active(false)
		var take := record.get_recording()
		expect(take.get_length() > (20. if bout else 30.), "Capture requires a real-time run")
		expect(take.save_to_wav(output[0]) == OK, "Failed to save mix")
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	if not bout:
		await check_points(run, mix)
	mix.stop_all()
	for voice in mix.get_children():
		expect(not voice.playing and not voice.stream, "Unreleased audio")
	print("Arena audio check ", "failed" if failed else "passed", " across ", voices, " voices")
	# The dummy driver drains on its own clock even with --fixed-fps.
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		await process_frame
	world.shutdown(int(failed))


func check_points(run: Duel, mix: Soundscape):
	# Exercise each contact on its own so the replay can use any route.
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
	# Endless and music-off wins keep the steel cue alone. Test the signal outside recording.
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
	var spool := false
	var wind := false
	var contact := false
	var paused_mix := false
	for f in 1290:
		await process_frame
		input.run(f)
		match f:
			24:
				expect(mix._ridge.playing and mix._valley.playing, "Silent title")
				mix.rollover()
				mix.confirmed()
			42: mix.set_music(false)
			68:
				expect(not mix._ridge.playing and mix._valley.playing, "Music mute changed ambience")
				mix.set_music(true)
			153:
				expect(mix._hunt.playing and not mix._ridge.playing, "Score transition failed")
			194:
				expect(mix._phase == 0, "Grappling alone changed daylight")
			305:
				expect(mix._phase == 1 and mix._phase == world.arena.phase, "Daylight change not tracked")
			1220:
				paused_mix = paused and mix._hunt.volume_db < -20.
				mix.rollover()
		spool = spool or mix._spool.playing
		wind = wind or mix._wind.playing
		for voice in mix._field:
			contact = contact or voice.stream == mix.BARK
	expect(spool and wind and contact, "A movement layer failed to play")
	expect(paused_mix and not paused, "Paused score failed to duck")
	# Place the swish at the attacker’s bearing from the hero, regardless of camera height.
	for side: float in [-1.,1.]:
		var before := mix._next_field
		var bearing: Vector3 = world.camera.global_basis.x*side
		run.actors[1].position = run.player.position+bearing*4.
		run.approaching.emit(1)
		var cue := mix._field[before]
		expect(cue.stream==mix.FLYBY and mix._next_field==(before+1)%mix._field.size(), "Swing warning did not use a single spatial voice")
		expect(bearing.dot((cue.global_position-world.camera.global_position).normalized())>.99, "Incorrect incoming bearing")
	# Force a swept win on the start deck to test both ending cues even if the replay ends early.
	for winner in [0,1]:
		world.start(false)
		run.target = 1
		for brain in run._brains:
			brain.wait = 100.
		var rival := run.actors[1]
		rival.spawn(run.player.position + Vector3.RIGHT * (3. if winner == 0 else 1.34))
		rival.protection = 0.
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
