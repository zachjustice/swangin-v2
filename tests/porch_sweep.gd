extends SceneTree
## Optional before/after comparison. Vary one input at a time at 60 Hz.
## Run headless after import with --fixed-fps 60 --script ../tests/porch_sweep.gd -- --no-save
const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const STATIONS := Canopy.Grove.STATIONS
var world: Canopy
var pad: Playback
var returns := 0


func _initialize():
	_run.call_deferred()


func _pass(live: bool, reverse: bool, delay: int, angle: int, taps: int):
	var run := world.session
	var hero := run.player
	run.bot_random.seed = 16
	world.start(false)
	if not live:
		for brain in run._brains:
			brain.wait = 100.
		run.actors[2].spawn(STATIONS[4])
		run.actors[1].spawn(STATIONS[5])
	if reverse:
		# Swap the porch defender with the human for an independent return.
		if live:
			run.actors[1].spawn(STATIONS[0])
			run.actors[1].protection = .0
		hero.spawn(Vector3(.056,.001,-25.206))
		hero.protection = .0
		run.nearest_pad = 1
		world.camera.start(false)
	for tick in 62:
		if tick==54 and reverse: pad.press(KEY_C)
		if tick==60 and angle: pad.move(Vector2(-deg_to_rad(angle)/.00244,0))
		await physics_frame
	returns = 0
	var transfer := 88 if reverse else 86
	var release := (198 if reverse else 197)+delay
	var planted := 0
	var passed := false
	var target: Vector3 = STATIONS[0 if reverse else 1]
	var closest := INF
	var first_anchor := Vector3.INF
	var hooks := 0
	pad.key(KEY_ALT,true)
	for f in 320:
		if f==0 or f==transfer: pad.key(KEY_W,true)
		if f==taps or f==transfer+taps: pad.key(KEY_W,false)
		if f==release: pad.key(KEY_ALT,false)
		await physics_frame
		if f==0 and hero.hooked:
			first_anchor = hero.anchor
			hooks += 1
		if f==transfer and hero.hooked and hero.anchor!=first_anchor:
			hooks += 1
		if hero.dead or returns>0: break
		var distance := hero.position.distance_to(target)
		closest = minf(closest,distance)
		planted = planted+1 if hero.grounded and distance<4. else 0
		if planted>=31 and hooks==2:
			passed = true
			break
	pad.key(KEY_W,false)
	pad.key(KEY_ALT,false)
	print("PASS_DATA,",int(live),",",int(reverse),",",delay,",",angle,",",taps,",",hooks,",",int(passed),",",int(hero.dead or returns>0),",",snappedf(closest,.01))


func _run():
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	pad = Playback.new(root,world)
	world.session.restored.connect(func(i): returns+=int(i==0))
	print("PASS_DATA,live,reverse,release_delta,yaw_delta,hold,grips,stable,lost,nearest_m")
	for live in [false,true]:
		for reverse in [false,true]:
			for delay in [-15,-6,-3,0,3,6,15]:
				await _pass(live,reverse,delay,0,7)
			for angle in [-20,-10,-5,5,10,20]:
				await _pass(live,reverse,0,angle,7)
			for hold in [5,12,15,36]:
				await _pass(live,reverse,0,0,hold)
	print("Porch sweep complete")
	world.shutdown()
