extends SceneTree
## Matched airborne corrections with synthetic controller and keyboard inputs.
## --headless --fixed-fps 60 --path game --script ../tests/turn_sweep.gd -- --no-save
const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
var world: Canopy
var pad: Playback
var failed := false


func _initialize():
	_run.call_deferred()


func _axis(axis: JoyAxis, value: float):
	var event := InputEventJoypadMotion.new()
	event.device = 7
	event.axis = axis
	event.axis_value = value
	root.push_input(event)


func _correct(live: bool, speed: float, degrees: int, strength: float):
	world.session.bot_random.seed = 16
	world.start(false)
	if not live:
		for brain in world.session._brains:
			brain.wait = 100.
	# Even a neutral coast should run against active opponents. Start
	# the round before placing the player at the common airborne origin.
	await physics_frame
	pad.key(KEY_W,true)
	await physics_frame
	pad.key(KEY_W,false)
	for t in 8:
		await physics_frame
	if not world.session.started:
		failed = true
		push_error("Arena did not start")
	var hero := world.session.player
	var start := Vector3(22,12,10)
	hero.spawn(start)
	hero.protection = .0
	hero._coyote_time = 0.
	hero.velocity = Vector3.FORWARD*speed
	var cam := world.camera
	cam.start(false)
	cam.auto_pan = false
	cam.yaw = .0
	cam._look_time = 3.
	var key := KEY_S if degrees==180 else KEY_D
	if strength<0.:
		pad.key(key,true)
	else:
		_axis(JOY_AXIS_LEFT_X,sin(deg_to_rad(degrees))*strength)
		_axis(JOY_AXIS_LEFT_Y,-cos(deg_to_rad(degrees))*strength)
	var furthest := .0
	var first := 0
	var heading := .0
	var retained := .0
	for tick in 36:
		await physics_frame
		if hero.dead or hero.get_slide_collision_count()>0:
			failed = true
			push_error("Air control sample obstructed")
			break
		var flat := hero.velocity.slide(Vector3.UP)
		furthest = maxf(furthest,start.z-hero.position.z)
		if first==0 and flat.distance_to(Vector3.FORWARD*speed)>.05:
			first = tick+1
		if tick==11:
			heading = rad_to_deg(atan2(flat.x,-flat.z))
			retained = flat.length()
	pad.key(key,false)
	_axis(JOY_AXIS_LEFT_X,0.)
	_axis(JOY_AXIS_LEFT_Y,0.)
	print("TURN,",int(live),",",speed,",",degrees,",",strength,",",first,",",snappedf(heading,.01),",",snappedf(retained,.01),",",snappedf(furthest,.01))


func _run():
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	pad = Playback.new(root,world)
	print("TURN,live,speed,degrees,stick_or_negative_for_keys,first_response,t12_heading,t12_speed,max_progress")
	for live in [false,true]:
		for speed in [12.,18.,25.]:
			await _correct(live,speed,0,0.)
			for degrees in [-20,-10,-5,5,10,20,90,180]:
				for strength in [.6,1.]:
					await _correct(live,speed,degrees,strength)
				if degrees>=90:
					await _correct(live,speed,degrees,-1.)
	if not failed:
		print("Air sweep complete")
	world.shutdown(1 if failed else 0)
