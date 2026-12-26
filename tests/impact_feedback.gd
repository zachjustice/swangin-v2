extends SceneTree
## Match movement cues to the actual takeoff, strike and contact ticks.
## godot --headless --path game --fixed-fps 60 --script ../tests/impact_feedback.gd -- --no-save

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const Sound := Canopy.Audio
var world: Canopy
var mix: Sound
var pad: Playback
var hero: Canopy.Duel.Climber
var failed := false


func _initialize():
	_run.call_deferred()


func _check(valid: bool, label: String):
	if not valid:
		push_error(label)
		failed = true


# Count cues from the mixer’s bounded pool. Sample starts are independent
# of wall-clock audio playback, even on a fast headless run.
func _ticks(count: int) -> Array:
	var cues := []
	for i in count:
		var previous := mix._next_near
		await physics_frame
		while previous!=mix._next_near:
			cues.append(mix._near[previous].stream)
			previous = (previous+1)%mix._near.size()
	return cues


func _start():
	world.start(false)
	world.camera.auto_pan = false
	for brain in world.session._brains:
		brain.wait = 100.
	await _ticks(60)


func _dash():
	await _start()
	var fx := world.impacts
	var view := world.camera
	world.session.dashed.emit(1)
	await _ticks(1)
	_check(not fx._rush.visible and view._pulse==.0,"bot dash affected player")
	var heading := view.control_heading()
	pad.press(KEY_SHIFT)
	var cues := await _ticks(1)
	_check(fx._rush.visible and hero.velocity.length()>23. and Sound.RUSH in cues,
			"dash flash, travel and sound on the same tick")
	for part: MeshInstance3D in world.rigs[0].skeleton.get_children():
		_check(part.get_instance_shader_parameter("surge")==1.,"missing dash silhouette")
	_check(view._pulse>.4 and view._pulse<1.,"missing or sudden lens response")
	await _ticks(1)
	_check(fx._surge==1.,"hold the second frame")
	pad.press(KEY_SHIFT)
	cues = await _ticks(4)
	_check(fx._surge==.0 and fx._rush.visible and Sound.RUSH not in cues,
			"cooldown tap replayed a cue or the wake ended early")
	_check(view.control_heading()==heading and view._pulse<1.5,"dash steered the lens")
	await _ticks(8)
	_check(not fx._rush.visible and fx._sweeps[0].visible,"let wrist trails outlast the flash")


func _air():
	await _start()
	var fx := world.impacts
	pad.press(KEY_SPACE)
	var cues := await _ticks(1)
	_check(Sound.KICK in cues and not fx._lift.visible,"ground jump played an air cue")
	await _ticks(31)
	pad.key(KEY_SPACE,true)
	cues = await _ticks(1)
	_check(fx._lift.visible and Sound.CLASP in cues and hero.velocity.y>9.,"air cue on press")
	pad.key(KEY_SPACE,false)
	await _ticks(15)
	pad.press(KEY_SPACE)
	cues = await _ticks(2)
	_check(not fx._lift.visible and Sound.CLASP not in cues,"spent jump fired again")
	cues = await _ticks(65)
	_check(hero.grounded and cues.count(Sound.LAND)==1,"one landing, one thump")


func _wall():
	await _start()
	hero.spawn(Vector3(-10,7,-1.6))
	hero.velocity = Vector3(-19,-4,0)
	var cues := await _ticks(24)
	_check(cues.count(Sound.BARK)==1 and cues.count(Sound.BUMP)==1,
			"single wood and body contact on a hard wall catch")
	pad.key(KEY_W,true)
	cues = await _ticks(40)
	_check(Sound.LEATHER in cues and Sound.BARK not in cues,"hand plants without another crash")
	pad.key(KEY_W,false)
	pad.press(KEY_SHIFT)
	await _ticks(1)
	world.start(false)
	_check(world.impacts._surge==.0 and not world.impacts._rush.visible and world.camera._pulse==.0,
			"retry kept a dash effect")


func _run():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.session.bot_random.seed = 16
	pad = Playback.new(root,world)
	hero = world.session.player
	mix = world.sounds
	if not mix:
		mix = Sound.new()
		world.add_child(mix)
		mix.setup(world.session,world.camera)
	mix.set_music(false)
	await _dash()
	await _air()
	await _wall()
	mix.stop_all()
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		await process_frame
	if not failed:
		print("Impact feedback passed")
	world.shutdown(int(failed))
