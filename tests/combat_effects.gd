extends SceneTree

const Effects := preload("res://scripts/combat_effects.gd")
const Duel := Effects.Duel
var _round := Duel.new()
var _effects := Effects.new()
var _failures := 0


func _initialize():
	_run.call_deferred()


func _check(condition: bool, label: String):
	if not condition:
		_failures += 1
		push_error(label)


func _check_tracer(i: int, start: Vector3, end: Vector3):
	var tracer := _effects._tracers[i]
	_check(tracer.visible and tracer.global_position.is_equal_approx(start),"Tracer missed the barrel")
	_check(tracer.to_global(Vector3.FORWARD).is_equal_approx(end),"Tracer missed the shot endpoint")


func _run():
	root.add_child(_round)
	_round.set_physics_process(false)
	_round.state = Duel.ACTIVE
	for i in 4:
		var p := Duel.Climber.new()
		_round.add_child(p)
		_round.actors.append(p)
		p.kit.enabled = true
		p.kit.muzzle = Vector3(i,1.4,-.7)
		p.kit.ejection = Vector3(i+.05,1.4,-.19)
		p.kit.impact = Vector3(i,1.3,-9.)
	_round.player = _round.actors[0]
	root.add_child(_effects)
	_effects.setup(_round)
	await physics_frame
	var kit := _round._kit(0)
	var audio := _effects._audio
	var shells := _effects._shells
	var marks := _effects._marks
	var count := _effects.get_child_count()
	var first := Vector3.ZERO
	for shot in 3:
		var start := kit.muzzle
		var end := kit.impact
		_round.cue.emit(0,"rifle",kit.muzzle,Vector3.FORWARD)
		var casing := shells._cases[shot]
		_check(casing.visible and casing.global_position==kit.ejection,"Casing missed port")
		_check(audio._oneshots[shot].stream in audio.REPORTS,"Missing report")
		_check(audio._oneshots[shot].global_position==kit.muzzle,"Wrong sound origin")
		if shot>0:
			_check(audio._oneshots[shot].stream!=audio._oneshots[shot-1].stream,"Repeated report")
		kit.impact += Vector3.LEFT
		await physics_frame
		_check(_effects._lights[0].visible,"Missing flash")
		_check_tracer(0,start,end)
		kit.muzzle += Vector3.RIGHT*.25
		await physics_frame
		_check_tracer(0,start,end)
		kit.muzzle = start
		for tick in 4:
			await physics_frame
		_check(casing.position.y>kit.ejection.y,"Casing did not eject")
		_check(not _effects._lights[0].visible,"Flash lingered")
		_check(not _effects._tracers[0].visible,"Tracer lingered into the next shot")
		first = casing.position
	_check(first.x>kit.ejection.x and shells._next==3,"Unexpected casing count or direction")
	kit.barrel_blocked = true
	_round.cue.emit(0,"rifle",kit.muzzle,Vector3.FORWARD)
	await physics_frame
	_check(not _effects._tracers[0].visible and not _effects._lights[0].visible,"Shot through blocked barrel")
	kit.barrel_blocked = false
	_round.cue.emit(0,"wood",kit.impact,Vector3.BACK)
	_round.cue.emit(0,"metal",kit.impact,Vector3.DOWN)
	_check(marks._next==2 and marks._marks[0].texture_albedo!=marks._marks[1].texture_albedo,
			"Surface marks missing or identical")
	kit.weapon = Duel.Arsenal.Weapon.SWORD
	_round.cue.emit(0,"metal",kit.impact,Vector3.BACK)
	_check(marks._next==2,"Sword left a bullet hole")
	kit.weapon = Duel.Arsenal.Weapon.LASER
	kit.beam = true
	kit.contact = true
	for tick in 120:
		_round.cue.emit(0,"scorch",kit.impact,Vector3.BACK)
		await physics_frame
	_check(marks._next==3 and marks._marks[2].visible,"Sustained beam lost or stacked decals")
	_check(_effects._beams[0].visible and audio._loops[0].playing,"Beam startup")
	_check(not _effects._tracers[0].visible,"Laser drew a rifle tracer")
	_check((audio._loops[0].stream as AudioStreamWAV).loop_end>0,"No beam loop")
	var level := audio._loops[0].volume_db
	_round.grappled.emit(kit.impact)
	kit.impact += Vector3.RIGHT
	kit.barrel_blocked = true
	await physics_frame
	_check(audio._loops[0].volume_db<level,"Weapon audio masked cast")
	_check(_effects._beams[0].global_position==kit.impact,"Beam crossed wall")
	kit.beam = false
	await physics_frame
	_check(not _effects._beams[0].visible and not audio._loops[0].playing,"Beam persisted")
	for tick in 16:
		await physics_frame
	for kind in audio.SAMPLES:
		_round.cue.emit(0,kind,kit.impact,Vector3.BACK)
		_check(audio._oneshots[audio._next-1].stream==audio.SAMPLES[kind][0],"Silent "+kind)
	for tick in 320:
		await physics_frame
	_check(not marks._marks.any(func(item): return item.visible),"Permanent marks")
	_check(not shells._cases.any(func(item): return item.visible),"Permanent casings")
	for i in 4:
		var cell := _round._kit(i)
		cell.beam = true
		cell.barrel_blocked = false
		_round.cue.emit(i,"rifle",cell.muzzle,Vector3.FORWARD)
	await physics_frame
	for i in 4:
		_check_tracer(i,_round._kit(i).muzzle,_round._kit(i).impact)
	_check(audio._loops.all(func(voice): return voice.playing),"Missing simultaneous loops")
	_check(count==_effects.get_child_count(),"Unbounded effects")
	_round.practice_reset.emit()
	_check(not _effects._tracers.any(func(item): return item.visible),"Tracer after reset")
	_check(not audio._loops.any(func(voice): return voice.playing),"Loop after reset")
	_effects.stop_all()
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	print("Combat effects ", "passed" if _failures==0 else "failed")
	quit(int(_failures>0))
