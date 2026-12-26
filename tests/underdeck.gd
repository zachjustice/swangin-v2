extends SceneTree
## Sweep in through open air, then hold a real recovery cast through the slide.
## --samples=2500 tries 10,000 approaches. Each side has its own stable sequence.

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const Landing := preload("res://scripts/forest_landing.gd")
const DT := 1./60.
var world: Canopy
var run: Canopy.Duel
var hero: Canopy.Duel.Climber
var pad: Playback
var rng := RandomNumberGenerator.new()
var pockets := 0
var entries := 0
var casts := 0
var failures := 0


func _initialize():
	play.call_deferred()


func trial(side: int, index: int):
	var site := index%2
	var center: Vector3 = Canopy.Grove.STATIONS[site]
	var toward := Vector3.FORWARD if site==0 else Vector3.BACK
	var start := center-toward*rng.randf_range(4.3,6.4)
	start += Vector3(rng.randf_range(-5.,.0),-rng.randf_range(2.25,4.2),.0)
	var velocity := toward.rotated(Vector3.UP,rng.randf_range(-.9,.9))*rng.randf_range(7.,21.)
	velocity.y = rng.randf_range(-1.,5.)
	var lead := rng.randi_range(13,35)
	if side==1:
		start.z = 2.*center.z-start.z
		start.x += 3.*float(index%3)
		velocity.z = -velocity.z
	elif side>=2:
		var local := start-center
		var s := 1. if side==2 else -1.
		start = center+Vector3(absf(local.z)*s,local.y,local.x+2.5)
		velocity = Vector3(-absf(velocity.z)*s,velocity.y,velocity.x)
	_recover(site,start,velocity,lead,"side %d trial %d"%[side,index])


func _recover(site: int, start: Vector3, velocity: Vector3, lead: int, label: String,
		pocket := false, override := KEY_NONE):
	var center: Vector3 = Canopy.Grove.STATIONS[site]
	var toward := Vector3.FORWARD if site==0 else Vector3.BACK
	run.release_inputs()
	hero.spawn(start)
	hero._coyote_time = .0
	hero.velocity = velocity
	var prior := hero.global_transform
	# A short sweep can begin and end inside the same one-sided trunk.
	var approach := velocity.normalized()*18.
	prior.origin -= approach
	if hero.test_move(hero.global_transform,Vector3.ZERO,null,.001,true) or hero.test_move(prior,approach):
		return
	for tick in lead:
		run._control(DT)
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	var stalled := 0
	var touched := false
	var mark := hero.position
	var entered := false
	var interrupt := -1
	for tick in 148:
		if override!=KEY_NONE:
			if interrupt<0 and hero._reel_exit.is_finite():
				interrupt = tick
				pad.key(override,true)
			if interrupt>=0 and tick==interrupt+3:
				pad.key(override,false)
		var before := hero.position
		run._control(DT)
		if interrupt>=0 and tick<interrupt+3 and hero._reel_exit.is_finite():
			failures += 1
			push_error("Recovery ignored "+label)
			break
		var pos := hero.position-center
		var depth := pos.dot(toward)
		var under := (pos.y< -Landing.RIM_DEPTH and absf(pos.x)<Landing.WIDTH+.53
				and depth> -Landing.REAR-.53 and depth<Landing.FRONT+.53)
		entered = entered or under
		var travel := before.distance_to(hero.position)
		# A trapped climber can bounce back and forth several centimetres.
		if not under or mark.distance_to(hero.position)>.28:
			mark = hero.position
			stalled = 0
			touched = false
		else:
			stalled += 1
			touched = touched or hero.get_slide_collision_count()>0
		if (stalled>=30 and touched) or travel>hero.SPEED_LIMIT*DT+.02 or not pos.is_finite():
			failures += 1
			if failures<=5:
				push_error("Underdeck %s at %s after %d stalled ticks" % [label,hero.position,stalled])
			break
		if not hero.hooked or pos.y>.5 or pos.y< -10. or pos.length()>13.:
			break
	if override!=KEY_NONE:
		pad.key(override,false)
		# Hold the same line past the apex and land on the high bough.
		for tick in 120:
			run._control(DT)
		if interrupt<0 or not hero.hooked or not hero.grounded or hero.position.y<=.0:
			failures += 1
			push_error("Recovery failed after "+label)
	elif pocket:
		pockets += int(entered and hero.hooked and hero.position.y>.5)
	else:
		entries += int(entered)
		casts += int(entered and hero.hooked)
	pad.key(KEY_ALT,false)


func play():
	var samples := 32
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--samples="):
			samples = maxi(1,arg.get_slice("=",1).to_int())
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	pad = Playback.new(root,world)
	await physics_frame
	await physics_frame
	world.start(false)
	for side in 4:
		rng.seed = 42+side
		for i in samples:
			trial(side,i)
	# Shallow and fast approaches that used to stop or chatter at a brace.
	_recover(1,Vector3(-.41641,-4.910529,-30.73202),Vector3(11.60334,-.066742,18.12456),5,"blue trunk",true)
	_recover(1,Vector3(3.576882,-2.578618,-25.79234),Vector3(-20.60052,4.291822,-7.425464),26,"blue rear",true)
	_recover(0,Vector3(2.995693,-3.096877,30.7545),Vector3(-11.91599,5.891468,-16.11415),23,"yellow trunk",true)
	# A brief steering or brake input pauses an exit without losing the held F cast.
	for key: Key in [KEY_NONE, KEY_S, KEY_V]:
		_recover(1,Vector3(-.721652,-4.637436,-30.5866),Vector3(11.64664,.243755,16.28222),3,
				"low cast "+OS.get_keycode_string(key),true,key)
	_recover(1,Vector3(.7727,-4.449587,-30.11932),Vector3(-3.238332,-.11273,9.421901),4,"flat orbit",true)
	if pockets!=5:
		failures += 1
		push_error("Only %d of 5 trapped approaches reached safety"%pockets)
	if casts<maxi(1,samples/2):
		failures += 1
		push_error("Too few recoveries under a porch")
	print("Underdeck  %d entries  %d casts  %d failures" % [entries,casts,failures])
	world.shutdown(int(failures>0))
