extends SceneTree
## Compare the current flight with the real capsule at the same held input. The
## match stays frozen so a bot or a camera turn cannot change that input.

const Duel := preload("res://scripts/duel.gd")
const Trace := preload("res://scripts/swing_trace.gd")
const Path := Trace.SwingPath
const Mode := Duel.Climber.SurfaceGrip.Mode
const OAK := Vector3(-11.5,7,-1.6)
const PORCH := Vector3(5.5,-.6,22.7)
var run := Duel.new()
var hero: Duel.Climber
var trace := Trace.new()
var checks := 0
var failures := 0


func _initialize():
	_test.call_deferred()


func _expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Forecast failed: "+label)


func _state() -> Array:
	return [hero.global_transform,hero.velocity,hero.grounded,hero.get_slide_collision_count(),
		hero.grip.mode,hero.grip.normal,hero.grip.lip,hero.grip.motion,hero._steer,
		hero.hooked,hero.anchor,hero.rope_length,hero._take_up,hero.hang_time,hero.released,hero.swing_turn,hero.cast_axis,
		hero._pending_pull,hero._pull_cooldown,hero._coyote_time,hero._jump_age,hero._air_jump,
		hero.air_braking,hero.air_brake_left,hero._exhausted,hero._brake_left,hero._jump_cut,hero._landing_left]


func _step(wind := .0):
	var jump := hero.jump_input(Path.DT,false,hero._jump_age>=.0,hero.air_braking or hero._exhausted)
	hero.player_step(Path.DT,hero._steer,Vector2.ZERO,jump,Vector3.ZERO,wind)


func _compare(label: String, wind := .0, cast := Vector3.INF) -> Path.Forecast:
	var before := _state()
	var pull := hero.Pull.TRANSFER if hero.hooked else hero.Pull.NORMAL
	var path := Path.cast(hero,cast,pull,-INF,hero._steer) if cast.is_finite() else Path.predict(hero,wind)
	_expect(before==_state(),label+" leaves capsule, grip, rope and brake untouched")
	if cast.is_finite():
		hero.launch_hook(cast,pull)
	_expect(path.points.size()>1 and path.points[0]==hero.chest(),label+" starts at the chest")
	var error := .0
	var hit := 0
	for tick in path.steps*Path.TICKS:
		var from := hero.chest()
		_step(wind)
		if hero.get_slide_collision_count():
			hit = tick+1
			var contact := hero.get_slide_collision(0)
			var point := from+contact.get_travel()
			_expect(contact.get_normal().dot(path.normal)>.95,label+" first surface")
			_expect(point.distance_to(path.points[-1])<.1,label+" first impact within 10 cm")
			break
		if (tick+1)%Path.TICKS==0:
			var i := (tick+1)/Path.TICKS
			if i<path.points.size() and (path.normal==Vector3.ZERO or i<path.points.size()-1):
				error = maxf(error,hero.chest().distance_to(path.points[i]))
	_expect(error<.01,"%s held flight within 1 cm, error %.4f m"%[label,error])
	_expect((hit==0)==(path.normal==Vector3.ZERO),label+" predicts whether there is contact")
	var samples := ceili(float(hit)/Path.TICKS) if hit else path.steps
	_expect(path.points.size()==samples+1,label+" stops at first contact or the time limit")
	return path


func _fall():
	hero.spawn(Vector3(74,26,11))
	hero.velocity = Vector3(8,-28,6)
	hero._steer = Vector3.LEFT
	hero.tuning.path_time = 3.
	hero.tuning.air_speed = 1.35
	hero.tuning.air_accel = 72.
	var long := _compare("steered fall")
	_expect(long.points.size()==Path.MAX_STEPS+1,"full three seconds in open air")
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.velocity = Vector3(13,-33,8)
	hero._steer = Vector3.FORWARD
	hero.tuning.brake_fall = 7.
	hero.tuning.brake_drag = 4.
	hero.tuning.brake_recharge = .5
	hero.air_brake_left = .21
	hero.jump_input(Path.DT,false,false,true)
	_compare("independent brake, depletion and lockout")
	_expect(hero._exhausted and hero.velocity.y< -30.,"held brake stays exhausted")
	hero.tuning.reset()
	hero.spawn(Duel.Grove.STATIONS[0]+Vector3.UP*3.)
	hero.velocity = Vector3.DOWN*8.
	var landing := _compare("deck landing")
	_expect(landing.normal.y>=cos(hero.floor_max_angle),"walkable deck")
	hero.spawn(OAK)
	hero.velocity = Vector3(-9,-4,0)
	var obstacle := _compare("bare trunk")
	_expect(obstacle.normal.y<cos(hero.floor_max_angle) and hero.grip.mode==Mode.WALL,
			"unhooked fall ends at the trunk before the wall grab")
	# The upward path clips the underside between two samples. A single
	# long sweep per segment would forecast a landing past the branch.
	hero.spawn(Vector3(-16.4917,5.7766,-7.3874)-Vector3.UP*.03)
	hero.velocity = Vector3(5.4556,10.0519,1.8948)
	var branch := _compare("glancing underside")
	_expect(branch.normal.y<-.8,"stop at the underside of a limb before a landing")
	# The engine can separate the capsule from a sloping limb without
	# registering a slide collision on that tick.
	hero.spawn(Vector3(-9.849936,11.53236,25.90339)-Vector3.UP*.03)
	hero.velocity = Vector3(-5.238806,-6.572597,15.4902)
	_compare("glancing separation")
	hero.spawn(Vector3(0,.25,24))
	hero.velocity = Vector3(24,7,0)
	hero._steer = Vector3.LEFT
	run._eliminate(run.actors[1],hero)
	var hut := _compare("reversing after a knockout")
	_expect(hut.normal.y<.0,"post-hit braking reveals the roof before the deck")
	for start: Vector3 in [Vector3(0,-138,-44),Vector3(-116,20,0)]:
		hero.spawn(start)
		hero.velocity = Vector3(-20,-25,0)
		var exit := Path.predict(hero)
		_expect(exit.normal==Vector3.ZERO and exit.points.size()<exit.steps,
				"stop before a collision beyond the arena")
		_expect(not run._out_of_bounds(exit.points[-1]-hero.CHEST_OFFSET),
				"last point is inside the respawn boundary")


func _casts():
	# A fast start reaches the fork before a long rope can turn the fall.
	# The same bearing also has a shorter grip with an unobstructed dip.
	for assist in [false,true]:
		hero.spawn(Duel.Grove.STATIONS[0]-Vector3.UP*.03)
		hero.grounded = true
		hero.velocity = Vector3.FORWARD*25.
		hero.tuning.path_time = .5
		run.aim_help = assist
		var pivot := run._high.directed(run,KEY_W,Basis.IDENTITY,hero.Pull.NORMAL,Vector3.ZERO)
		var trial := _compare("fast porch cast, assist "+str(assist),.0,pivot)
		_expect(trial.steps*Path.INTERVAL>=1.5,"HUD look-ahead cannot shorten a grip trial")
		_expect((trial.normal==Vector3.ZERO)==assist,"only assisted casting avoids the early obstruction")
	hero.tuning.reset()
	hero.spawn(Duel.Grove.STATIONS[0]-Vector3.UP*.03)
	hero.grounded = true
	hero.launch_hook(run._high.directed(run,KEY_W,Basis.IDENTITY))
	for i in 76:
		_step()
	_expect(hero.in_window(),"transfer while release assistance is available")
	_compare("handoff on the rise",.0,run._high.directed(run,KEY_E,Basis.IDENTITY))
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.launch_hook(hero.chest()+Vector3.UP*13.)
	hero.velocity = Vector3.FORWARD*17.
	hero.swing_turn = -.5*PI
	_compare("camera turn on a taut swing")
	hero.jump_input(Path.DT,false,false,true)
	_expect(hero.air_braking and hero.hooked,"brake before leaving the rope")
	_compare("braking while tethered")
	hero.jump_from_rope()
	_compare("held rope jump into a glide")
	hero.spawn(Vector3(-1.56493,.000068,24.23578)-Vector3.UP*.03)
	hero.grounded = true
	_expect(Path.predict(hero).points.is_empty(),"standing on the deck produces no path")
	hero.launch_hook(Vector3(6.462034,2.505652,8.638849))
	_step()
	_expect(hero.hooked and not hero.grounded and hero.get_slide_collision_count()==0,
			"the porch launch starts in open air")
	var porch := _compare("launch beside the hut")
	_expect(porch.normal==Vector3.ZERO,"clearing the shelter by a narrow margin")
	for at: Vector3 in [OAK,PORCH]:
		hero.spawn(at)
		hero.velocity = Vector3(-9,-4,0) if at==OAK else Vector3(-8,-3,0)
		for i in 32:
			_step()
		var label := "wall" if at==OAK else "rim"
		_expect(hero.grip.mode==(Mode.WALL if at==OAK else Mode.LEDGE),label+" catch")
		_expect(Path.predict(hero).points.is_empty(),label+" has no unassisted flight")
		var target := run._high.recover(run)
		_expect(target.is_finite(),label+" has a usable pivot")
		hero.launch_hook(target)
		var cast := _compare(label+" launch")
		_expect(cast.points.size()>5,label+" cast clears the supporting surface")
	hero.spawn(Vector3(2.6,-6.9,-4.3))
	hero._coyote_time = .0
	hero.velocity = Vector3(1.1,-20.7,-2.1)
	hero.tuning.path_time = .5
	hero.launch_hook(run._high.recover(run))
	var catch := _compare("reel from a dive",-1.)
	_expect(catch.points.size()==11 and hero.hooked,"half-second forecast with manual reel")
	hero.tuning.reset()
	hero.spawn(OAK)
	hero._coyote_time = .0
	hero.velocity = Vector3(-9,-4,0)
	var bark := run._ray(hero.chest(),hero.chest()+Vector3.LEFT*10.)
	hero.launch_hook(bark.position)
	var obstacle := _compare("cast into trunk")
	_expect(obstacle.normal!=Vector3.ZERO and obstacle.normal.y<cos(hero.floor_max_angle),
		"obstructed grapple gets the same collision warning")


func _momentum():
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.launch_hook(hero.chest()+Vector3.UP*12.)
	hero._pull_cooldown = .0
	hero.velocity = Vector3.FORWARD*18.
	_compare("transfer moving away from the new grip",.0,hero.chest()+Vector3(9,8,6))
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.velocity = Vector3.FORWARD*14.
	hero.launch_hook(hero.chest()+Vector3(9,8,6),hero.Pull.TRANSFER)
	_step()
	_expect(hero._pending_pull>.0 and hero.rope_length>hero.chest().distance_to(hero.anchor),
			"interrupt an active catch during payout")
	_compare("recast during payout",.0,hero.chest()+Vector3(-9,8,6))
	for steer in [Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD.rotated(Vector3.UP,.28)*.5]:
		hero.spawn(Vector3(74,26,11))
		hero.velocity = Vector3.FORWARD*25.
		hero._steer = steer
		_compare("fast correction "+str(steer))
	hero.spawn(Vector3(74,26,11))
	hero.velocity = Vector3(5.2,-2.,-18.)
	hero._steer = Vector3.FORWARD
	_compare("correcting a drift on descent")
	hero.spawn(Duel.Grove.STATIONS[1]-Vector3.UP*.03)
	hero.grounded = true
	hero.velocity = Vector3.BACK*18.
	hero._steer = Vector3.BACK
	var facing := Basis(Vector3.UP,PI)
	var point := run._high.directed(run,KEY_W,facing,hero.Pull.NORMAL,Vector3.ZERO)
	hero.launch_hook(point)
	hero.cast_axis = Vector3.BACK
	_step()
	_compare("holding forward against the pull of an offset grip")


func _paths():
	hero.spawn(Vector3(20,-20,0))
	hero.velocity = Vector3.DOWN*2.
	hero.air_braking = true
	hero.tuning.brake_fall = 2.
	hero.tuning.path_time = .5
	run._camera.look_at_from_position(hero.chest()+Vector3.BACK*6.,hero.chest())
	run.can_grapple = false
	trace.update_path(run)
	_expect(trace.visible and trace.segment_count==10 and trace.hit_normal==Vector3.ZERO and not trace.blocked,
			"show a one-metre path at minimum speed and duration")
	hero.tuning.path_time = 3.
	trace.update_path(run)
	_expect(trace.visible and trace.segment_count==Path.MAX_STEPS,"draw every segment at full duration")
	hero.tuning.reset()
	hero.spawn(OAK)
	hero.velocity = Vector3(-9,-4,0)
	run._camera.look_at_from_position(hero.chest()+Vector3.BACK*6.,hero.chest())
	trace.update_path(run)
	var segments := trace.segment_count
	var obstacle := trace.hit_normal
	_expect(segments>0 and obstacle!=Vector3.ZERO and trace.blocked,
			"a trunk in the current path warns of an impact")
	run.aim_point = run._high.recover(run)
	run.can_grapple = true
	trace.update_path(run)
	_expect(run.aim_point.is_finite() and run.grip_available() and trace.segment_count==segments
			and trace.hit_normal==obstacle and trace.blocked,"aiming leaves the current flight warning intact")
	hero.tuning.current_path = false
	trace.update_path(run)
	_expect(not trace.visible and trace.segment_count==0 and trace.hit_normal==Vector3.ZERO and not trace.blocked,
			"disabling the path also hides the warning while aiming")
	hero.tuning.reset()
	trace.update_path(run)
	_expect(trace.visible and trace.segment_count==segments and trace.hit_normal==obstacle and trace.blocked,
			"re-enabling restores the same flight and warning")
	hero.spawn(Duel.Grove.STATIONS[0]+Vector3.UP*3.)
	hero.velocity = Vector3.DOWN*8.
	run._camera.look_at_from_position(hero.chest()+Vector3.BACK*6.,hero.chest())
	trace.update_path(run)
	_expect(trace.segment_count>0 and trace.hit_normal.y>=cos(hero.floor_max_angle) and not trace.blocked,
			"a walkable landing clears the red warning")
	hero.tumble(Vector3.ZERO)
	trace.update_path(run)
	_expect(not trace.visible and trace.segment_count==0 and trace.hit_normal==Vector3.ZERO and not trace.blocked,
			"the path and contact disappear on knockout")


func _test():
	var grove := Duel.Grove.new()
	var camera := Camera3D.new()
	root.add_child(grove)
	root.add_child(camera)
	root.add_child(run)
	root.add_child(trace)
	run.setup(grove,camera)
	run.set_physics_process(false)
	run.begin(100,1,true,false)
	hero = run.player
	await physics_frame
	_fall()
	_casts()
	_momentum()
	_paths()
	print("Trajectory  ",checks," checks  ",failures," failures")
	quit(1 if failures else 0)
