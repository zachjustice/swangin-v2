extends SceneTree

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
		hero.hooked,hero.swing_pivot,hero.rope_length,hero._take_up,hero.hang_time,hero.released,hero.swing_turn,hero.cast_axis,
		hero._pending_pull,hero._pull_cooldown,hero._coyote_time,hero._jump_age,hero._air_jump,
		hero.air_braking,hero.air_brake_left,hero._exhausted,hero._brake_left,hero._jump_cut,hero._landing_left,
		hero.jump_gravity,hero._stride_left]


func _step(wind := .0):
	var jump := hero.jump_input(Path.DT,false,hero._jump_age>=.0,hero.air_braking or hero._exhausted)
	hero.player_step(Path.DT,hero._steer,Vector2.ZERO,jump,Vector3.ZERO,wind)


func _compare(label: String, wind := .0, cast := Vector3.INF) -> Path.Forecast:
	var before := _state()
	var pull := hero.Pull.TRANSFER if hero.hooked else hero.Pull.NORMAL
	var path := Path.cast(hero,cast,pull,-INF,hero._steer) if cast.is_finite() else Path.predict(hero,wind)
	_expect(before==_state(),label+" leaves capsule, surface grip, rope and brake untouched")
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


func _jump_tracking():
	hero.spawn(Vector3(96,26,22))
	hero.grounded = true
	hero.velocity = Vector3.RIGHT*hero.run_speed
	hero.tuning.jump_height = 4.
	hero.tuning.jump_distance = 8.
	hero.player_step(Path.DT,Vector3.RIGHT,Vector2.ZERO,true,Vector3.ZERO,.0)
	var before := _state()
	hero.kit.aim(true)
	hero.kit.trigger(true)
	hero.kit.advance(Path.DT,false)
	_expect(before==_state() and hero.kit.fired,"a shot preserves the running jump")
	hero.interrupt_stride()
	hero.tuning.reset()
	for charge in [30.,.09]:
		hero.spawn(Vector3(96,26,22))
		hero.velocity = Vector3.DOWN*25.
		hero.air_brake_left = charge
		hero.jump_input(Path.DT,false,false,true)
		var predicted := hero.position.y+run._fall_offset(hero,.25)
		for tick in 15:
			_step()
		_expect(absf(hero.position.y-predicted)<.01,"strike warning follows braking with %.2f s of charge"%charge)


func _fall():
	for held in [false,true]:
		hero.spawn(Vector3(96,26,22))
		hero.grounded = true
		hero.velocity = Vector3.RIGHT*hero.run_speed
		hero.tuning.jump_distance = 8.5
		hero.tuning.jump_height = 3.75
		var jump := hero.jump_input(Path.DT,true,held)
		hero.player_step(Path.DT,Vector3.RIGHT,Vector2.ZERO,jump,Vector3.ZERO,.0)
		_compare("running jump into a glide" if held else "running jump into a fall")
	hero.tuning.reset()
	hero.spawn(Vector3(96,26,22))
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
	hero.spawn(Vector3(-16.4917,5.7766,-7.3874)-Vector3.UP*.03)
	hero.velocity = Vector3(5.4556,10.0519,1.8948)
	var branch := _compare("glancing underside")
	_expect(branch.normal.y<-.8,"stop at the underside of a limb before a landing")
	hero.spawn(Vector3(-9.849936,11.53236,25.90339)-Vector3.UP*.03)
	hero.velocity = Vector3(-5.238806,-6.572597,15.4902)
	_compare("glancing separation")
	hero.spawn(Vector3(0,.25,24))
	hero.velocity = Vector3(24,7,0)
	hero._steer = Vector3.LEFT
	run._eliminate(run.actors[1],hero)
	_expect(hero.velocity==Vector3(24,7,0),"weapon knockouts preserve speed")
	hero.velocity = Vector3(15.9264,5.88,0)
	hero.confirm_hit()
	var hut := _compare("reversing after a ram")
	_expect(hut.normal.y<.0,"post-hit braking reveals the roof before the deck")
	for start: Vector3 in [Vector3(0,-138,-88),Vector3(-116,20,0)]:
		hero.spawn(start)
		hero.velocity = Vector3(-20,-25,0)
		var exit := Path.predict(hero)
		_expect(exit.normal==Vector3.ZERO and exit.points.size()<exit.steps,
				"stop before a collision beyond the arena")
		_expect(not run._out_of_bounds(exit.points[-1]-hero.CHEST_OFFSET),
				"last point is inside the respawn boundary")


func _casts():
	for assist in [false,true]:
		hero.spawn(Duel.Grove.STATIONS[0]-Vector3.UP*.03)
		hero.grounded = true
		hero.velocity = Vector3.FORWARD*25.
		hero.tuning.path_time = .5
		run.aim_help = assist
		var target_anchor := run._anchor_search.directed(run,KEY_W,Basis.IDENTITY,hero.Pull.NORMAL,Vector3.ZERO)
		var trial := _compare("fast porch cast, assist "+str(assist),.0,target_anchor)
		_expect(trial.steps*Path.INTERVAL>=1.5,"HUD look-ahead cannot shorten a cast trial")
		_expect((trial.normal==Vector3.ZERO)==assist,"only assisted casting avoids the early obstruction")
	hero.tuning.reset()
	hero.spawn(Duel.Grove.STATIONS[0]-Vector3.UP*.03)
	hero.grounded = true
	hero.launch_hook(run._anchor_search.directed(run,KEY_W,Basis.IDENTITY))
	for i in 76:
		_step()
	_expect(hero.in_window(),"transfer while release assistance is available")
	_compare("handoff on the rise",.0,run._anchor_search.directed(run,KEY_E,Basis.IDENTITY))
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
		var target := run._anchor_search.recover(run)
		_expect(target.is_finite(),label+" has a usable target anchor")
		hero.launch_hook(target)
		var cast := _compare(label+" launch")
		_expect(cast.points.size()>5,label+" cast clears the supporting surface")
	hero.spawn(Vector3(2.6,-6.9,-4.3))
	hero._coyote_time = .0
	hero.velocity = Vector3(1.1,-20.7,-2.1)
	hero.tuning.path_time = .5
	hero.launch_hook(run._anchor_search.recover(run))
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
	_compare("transfer moving away from the new anchor",.0,hero.chest()+Vector3(9,8,6))
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.velocity = Vector3.FORWARD*14.
	hero.launch_hook(hero.chest()+Vector3(9,8,6),hero.Pull.TRANSFER)
	_step()
	_expect(hero._pending_pull>.0 and hero.rope_length>hero.chest().distance_to(hero.swing_pivot),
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
	var point := run._anchor_search.directed(run,KEY_W,facing,hero.Pull.NORMAL,Vector3.ZERO)
	hero.launch_hook(point)
	hero.cast_axis = Vector3.BACK
	_step()
	_compare("holding forward against the pull of an offset swing pivot")


func _turnaround():
	hero.spawn(Vector3(74,26,11))
	hero.launch_hook(hero.chest()+Vector3.UP*9.)
	hero.velocity = Vector3.FORWARD*14.
	hero.tuning.path_time = .5
	trace.update_path(run)
	_expect(not trace.returning and trace.segment_count==10,"no return beyond the selected horizon")
	hero.tuning.path_time = 3.
	var flight := Path.predict(hero)
	trace.update_path(run)
	var tip := trace.segment_count
	_expect(trace.returning and not trace.blocked and trace.hit_normal==Vector3.ZERO,
			"a turn leaves the contact marker clear")
	_expect(tip>1 and tip<flight.points.size()-1,"stop drawing before the return leg")
	var ink := trace.material_override as ShaderMaterial
	var marks: PackedFloat32Array = ink.get_shader_parameter("marks")
	var distance := .0
	var count := 0
	var worst := .0
	for i in range(1,tip+1):
		var length := flight.points[i-1].distance_to(flight.points[i])
		if marks[count]>.0 and marks[count]<=i+.5:
			var along := distance+length*(marks[count]-i+.5)
			count += 1
			worst = maxf(worst,absf(along-4.*count))
		distance += length
	_expect(count>=2 and count==floori(distance/4.) and marks[count]==.0 and worst<.01,
			"chevrons every four metres along the curved leg, including as speed falls")
	var farthest := hero.chest()
	for tick in flight.steps*Path.TICKS:
		_step()
		if hero.chest().z>farthest.z:
			break
		farthest = hero.chest()
	_expect(farthest.distance_to(flight.points[tip])<.01,"displayed tip within 1 cm of the actual turnaround")
	trace.update_path(run)
	_expect(trace.segment_count>1,"draw the new leg after the turnaround")
	hero.spawn(Vector3(74,26,11))
	hero.launch_hook(hero.chest()+Vector3(.6,9,0))
	hero.velocity = Vector3.FORWARD*14.
	trace.update_path(run)
	_expect(trace.returning and absi(trace.segment_count-tip)<=1,"a little sideways drift still shows the return")
	hero.velocity = Vector3.FORWARD*19.45
	var steep := Path.predict(hero)
	trace.update_path(run)
	_expect(trace.returning and absf(steep.points[trace.segment_count].y-hero.swing_pivot.y)<.1,
			"keep the almost vertical reversal even while drifting sideways")
	hero.spawn(Vector3(74,26,11))
	hero.launch_hook(hero.chest()+Vector3.UP*1.5)
	hero.velocity = Vector3.FORWARD*18.
	trace.update_path(run)
	_expect(not trace.returning and trace.segment_count==Path.MAX_STEPS,
			"a fast pass over the top keeps the full loop")
	hero.tuning.reset()


func _steady_return(offset: Vector3, speed: float):
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.launch_hook(hero.chest()+offset)
	hero.velocity = Vector3.FORWARD*speed
	hero.tuning.path_time = 1.5
	var arrival := 0
	for tick in 60:
		trace.update_path(run)
		var when := tick+trace.segment_count*Path.TICKS
		if tick==0:
			arrival = when
		_expect(trace.returning and absi(when-arrival)<Path.TICKS,
				"lost the return at %s, tick %d"%[offset,tick])
		if arrival-tick<=12:
			break
		_step()
	hero.tuning.reset()


func _launch_crest():
	var from := OAK+Vector3.UP*5.
	var point: Vector3 = run._ray(from,from+Vector3.LEFT*6.).position
	hero.spawn(point+Vector3(5,-6,0)-hero.CHEST_OFFSET)
	hero._coyote_time = .0
	hero.velocity = Vector3(2,11,0)
	hero.launch_hook(point)
	hero.tuning.path_time = 1.5
	trace.update_path(run)
	var flight := _compare("launch crest before the trunk")
	_expect(flight.contact_tick>60 and flight.normal.x>.9,"the launch reaches the oak after descending")
	_expect(not trace.returning and trace.blocked and trace.hit_normal==flight.normal
			and trace.segment_count==flight.points.size()-1,"keep the trunk warning past a forward crest")
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.velocity = Vector3(.6,17,0)
	hero.launch_hook(hero.chest()+Vector3(0,16,-10))
	trace.update_path(run)
	_expect(not trace.returning and trace.segment_count==30,"a sideways launch still has to load the line")
	hero.spawn(Vector3(74,26,11))
	hero._coyote_time = .0
	hero.velocity = Vector3(0,6,-1)
	hero.launch_hook(hero.chest()+Vector3(0,6,-11))
	var take_up := Path.predict(hero,.0,-INF,Vector3.BACK)
	_expect(take_up.first_return()==0,"a brief check during take-up is not a return")
	hero.tuning.reset()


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
	var ray_end := hero.chest()+Vector3.UP*80.
	run._aim_at_surface({},ray_end)
	_expect(run.grapple_aim_point==ray_end and not run.target_anchor.is_finite(),
			"a missed ray keeps its aim point without selecting an anchor")
	run.grapple_aim_point = run._anchor_search.recover(run)
	run.can_grapple = true
	trace.update_path(run)
	_expect(run.target_anchor==run.grapple_aim_point and run.target_anchor_available() and trace.segment_count==segments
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


func _tight_arc():
	var step := Duel.Actor.RopeStep.new()
	var radius := 2.
	var start := Vector3.DOWN*radius
	var speed := 32.
	var v := Vector3.FORWARD*speed+Vector3.DOWN*7.
	_expect(step.solve(start,v,radius,.0,Path.DT),"tight swing takes the load")
	var end := start+step.sweep_velocity*Path.DT
	_expect(absf(end.length()-radius)<.0001 and absf(end.dot(step.outgoing))<.0001,
			"loaded sweep keeps the radius and exits tangent to the arc")
	_expect(absf(start.angle_to(end)*radius-speed*Path.DT)<.0001 and
			absf(step.outgoing.length()-speed)<.0001,"tight arc carries tangential speed")
	_expect(not step.solve(start,v,radius+1.,.0,Path.DT),"slack rope leaves flight free")


func _test():
	var grove := Duel.Grove.new()
	var camera := Camera3D.new()
	root.add_child(grove)
	grove.spawn_points.assign(Duel.Grove.STATIONS)
	grove.add_child(grove.forest)
	grove.forest.build(grove.anchors,8219)
	grove.add_child(grove.valley)
	grove.add_child(grove.ridge)
	grove.add_child(grove.air)
	var roof := StaticBody3D.new()
	roof.position = grove.spawn_points[0]+Vector3(-3.052,2.577,1.61)
	roof.rotation.y = PI*.5
	var support := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3.877,.312,2.805)
	support.shape = slab
	support.rotation.x = .289
	roof.add_child(support)
	grove.add_child(roof)
	root.add_child(camera)
	root.add_child(run)
	root.add_child(trace)
	run.setup(grove,camera)
	run.set_physics_process(false)
	run.begin(100,1,true,false)
	hero = run.player
	await physics_frame
	_tight_arc()
	_jump_tracking()
	_fall()
	_casts()
	_momentum()
	_turnaround()
	_steady_return(Vector3(1.2,9,0),14.)
	_steady_return(Vector3(.1,4,0),13.)
	_steady_return(Vector3(.6,9,0),5.)
	_launch_crest()
	_paths()
	print("Trajectory  ",checks," checks  ",failures," failures")
	quit(1 if failures else 0)
