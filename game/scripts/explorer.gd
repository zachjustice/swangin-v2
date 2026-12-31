extends "res://scripts/explorer_rig.gd"

const Legs := preload("res://scripts/explorer_legs.gd")
const Arms := preload("res://scripts/explorer_arms.gd")

var armed := preload("res://scripts/explorer_armed.gd").new()
var aiming := false
var nearby: Array[Actor] = []
var _land_rate := 0.0
var _old_velocity := Vector3.ZERO
var _catch_point := Vector3.ZERO
var _reach_from := Vector3.ZERO
var _handoff := 1.
var _arrival := KinematicCollision3D.new()
var _floor_time := INF
var _celebration := 0.0
var _held := false
var _launches := 0
var _impact_load := .0
var _landing_fold := .0
var _missed := false


func parry(attacker, direction: Vector3, lead := .0) -> Vector3:
	var incoming := direction.slide(Vector3.UP).normalized()
	var right := Vector3.UP.cross(incoming)
	var chest := to_global(_frames[_bones.Chest].origin)
	var other: Vector3 = attacker.to_global(attacker._frames[attacker._bones.Chest].origin)
	var strike: Climber.Arsenal = attacker.armed.kit
	var meet := chest.lerp(other,.435)-right*(.14+.25*strike.cut_sign)
	meet.y += .515 if strike.heavy else .34
	var defense := chest-incoming*.402+right*(.074+.09*strike.cut_sign)-Vector3.UP*.055
	var attack := other+incoming*.47-right*.098+Vector3.UP*(.165 if strike.heavy else .023)
	_cross(defense,meet,incoming,true,lead)
	attacker._cross(attack,meet,incoming,false,lead)
	return meet


func _cross(grip: Vector3, meet: Vector3, incoming: Vector3, defending: bool, lead: float):
	var tool := armed.gear._tool
	var pose := armed.cut.aligned(Transform3D(tool.basis,to_local(grip)),to_local(meet))
	if lead>.0:
		_show_edge(tool.interpolate_with(pose,lead))
	else:
		armed.cut.bind_blade(pose,global_basis.inverse()*incoming,defending)


func _show_edge(pose: Transform3D):
	armed.gear.deflect(self,armed.kit,armed.cut,pose)
	if not _pose_to.is_empty():
		_sample_pose()


func present_clash(defender):
	if not armed.carrying or armed.weapon!=Climber.Arsenal.Weapon.SWORD:
		return
	if armed.cut.clashing():
		_show_edge(armed.cut.deflected(armed.gear._tool))
	elif defender and defender.armed.carrying and not defender.armed.cut.clashing():
		var lead := armed.cut.approach(armed.kit)
		if lead>.0:
			defender.parry(self,defender.actor.chest()-actor.chest(),lead)


func _physics_process(dt: float) -> void:
	if actor==null:
		return
	if not actor.visible:
		_end_pose()
		_retire_fall()
		_first = true
		return
	var returned := _ko!=null and not actor.dead
	var reset := returned or _old_position.distance_squared_to(actor.global_position)>9.0
	if reset or _first:
		_reset_motion()
	if returned:
		_retire_fall()
		_recover = 1
		_land_rate = -3.7
	armed.prepare(self,dt)
	if not actor.dead:
		var goal := focus if aiming and not (greeting or celebrating) else Vector3.INF
		if armed.carrying:
			goal = actor.chest()+armed.kit.aim_dir*10.
		var facing := _old_yaw+rotation.y
		var twist := _arc.yaw*_arc.weight*(1.-_wall.weight)
		var planned := _pivot.follow(actor,_old_yaw,rotation.y,goal,tracking,nearby,dt,twist,_run_jump.weight)
		planned = armed.turn(self,planned,dt)
		rotation.y = _wall.follow(actor,_old_yaw+rotation.y,planned,_pivot,dt)
		_climb.follow(actor,self,facing,actor.global_position-_old_position,_old_velocity,_clock,dt)
		armed.support(self,dt)
		if armed.carrying and actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE:
			rotation.y = planned
	if actor.dead:
		if _ko==null:
			_ko = Fall.new()
			add_child(_ko)
			_ko.release(global_transform,_bones,_capsules,_previous,actor.velocity,dt,_frames)
		_ko.sync(actor)
		_spin = actor.global_basis.inverse()*_ko.spin()
	var velocity := actor.velocity
	var speed := Vector2(velocity.x,velocity.z).length()
	_clock += dt
	_impact_time += dt
	if actor.dead:
		_fall += dt
	elif actor.grounded:
		var closing := -_old_velocity.y
		if _primary and (actor as Climber).solo and actor.is_on_floor():
			closing = maxf(closing,-_old_velocity.dot(actor.get_floor_normal()))
		if _air_time>.08 and closing>2.5:
			_impact_load = smoothstep(2.5,17.,closing)
			_land_rate = -lerpf(2.46,7.7,_impact_load)
			_lead = _run_jump.landing_lead(_lead)
			_gait.phase = .5*_lead
			_swing_toe = Vector3.ZERO if _release_time>.0 and not actor.hooked else Vector3.INF
			_impact_time = 0
			_support = to_global(Vector3(.19*(_lead*2-1),0,-.245))
			_preplant = 0
		_air_time = 0
	else:
		_swing_toe = Vector3.INF
		_air_time += dt
		_impact_time = 1
	_swing(dt)
	_gestures(dt)
	if armed.enabled:
		_strike.reset()
	else:
		_strike.follow(actor,global_transform,nearby,dt)
	_support_load *= 1.-_strike.weight*(1.-_strike.knee)
	var suspended := not actor.grounded and _arc.brace==.0 and _burst==.0
	var grip := _arc.weight
	if suspended and _assist==1. and _grip==1. and velocity.y>=_arc.FULL_SPEED:
		grip = 1.
	var hold := maxf(grip*(1.-_wall.weight),_support_load)
	hold *= 1.-_strike.weight
	if _arc.transfer>.0:
		hold = .0
	_assist = move_toward(_assist,hold,dt*(5.8 if _arc.transfer>.0 else 6.5))
	var landing := _prepare_landing(dt)

	_flight = move_toward(_flight,0.0 if actor.grounded else 1.0,dt*(10 if actor.grounded else 7))
	_grip = move_toward(_grip,float(actor.hooked),dt*(10. if actor.hooked else 1./GRIP_RELEASE))
	var falling := smoothstep(7.8,17.,-velocity.y)*_flight*(1-_grip)*(1-_preplant)
	_drop = lerpf(_drop,falling if not actor.dead else 0.,1-exp(-13*dt))
	var elapsed := Actor.DASH_PERIOD-actor.dash_cooldown
	var thrust := 1.-smoothstep(.15,.33,elapsed)
	var drive := (1.-smoothstep(.405,.624,elapsed))*smoothstep(11.,22.,speed)
	var dash := maxf(thrust,drive*(1.-_preplant))*(1.-_stagger)
	if _primary:
		_leap.follow(actor,global_basis,_lead,_preplant,dt)
		dash *= _leap.attack
	_burst = move_toward(_burst,dash,dt*(10.5 if dash>_burst else 7.9))
	if _primary:
		_extend = _burst*smoothstep(.025,.17,elapsed)*(1.-smoothstep(.19,.44,elapsed))
		var interrupted := _burst>.0 or _strike.weight>.0 or _leap.shock>.0
		var reaction := maxf(_stagger,_warning)
		_run_jump.follow(actor,_floor_time,_impact_time,interrupted or reaction>.0,dt)
		var occupied := interrupted or reaction>.01 or _run_jump.weight>.0 or _release_time>.0 or _climb.weight>.0
		occupied = occupied or _air.dive>.0 or _wall.weight>.0
		var stride := .0
		if not _first and _air_time==dt and velocity.y<.0 and not occupied:
			stride = _frames[_bones.BootL].origin.z-_frames[_bones.BootR].origin.z
		_vertical.follow(actor,_air_time,_floor_time,_impact_time,_impact_load,occupied,stride,dt)
		var busy := maxf(maxf(landing,_burst),maxf(_leap.weight,_leap.shock))
		_air.follow(actor,global_basis,_lead,_release_time>.0,maxf(busy,_arc.brace),dt)
	_gait.follow(global_basis,velocity,actor.grounded,tracking,_flight,dt)
	_land_rate += (-_land*286-_land_rate*18)*dt
	_land = clampf(_land+_land_rate*dt,-.185,.055)
	var impact := minf(.0,_land)*(1.-maxf(_run_jump.weight,_vertical.weight))
	_shoulder_drop = lerpf(_shoulder_drop,.36*impact,1.-exp(-25.*dt))
	var target_accel := global_basis.inverse()*((velocity-_old_velocity)/dt)
	var turn := clampf(_pivot.turn,-8.,8.)
	_turned = lerpf(_turned,turn,1-exp(-13*dt))
	_inertia = _inertia.lerp(target_accel.limit_length(110),1-exp(-11*dt))
	if actor.dead:
		_ragdoll(dt)
	else:
		_locomotion(speed,dt)
	armed.finish(self,dt)
	if armed.enabled and visible and not actor.dead and is_physics_interpolated_and_enabled():
		_contact_blend = 1.
	elif (_primary and visible and not (actor.dead or greeting or celebrating or actor.hooked)
			and actor.dash_cooldown<Actor.DASH_PERIOD and is_physics_interpolated_and_enabled()):
		var supported: bool = actor.grounded or actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE or _run_jump.weight==1.
		supported = supported or _vertical.weight==1.
		_contact_blend = 1. if supported else move_toward(_contact_blend,.0,dt*CONTACT_FADE)
	else:
		_contact_blend = .0
	if _contact_blend>.0:
		_capture_pose(reset or _first or armed.started)
	elif not _pose_to.is_empty():
		_end_pose()
	_old_yaw = actor.rotation.y
	_old_position = actor.global_position
	_old_velocity = velocity
	if reset or _first:
		reset_physics_interpolation()
	_first = false


func _swing(dt: float):
	var tension := 0.
	var catch := 0.
	var taken := 0.
	if actor.hooked:
		var current_anchor: Vector3 = actor.current_anchor() if actor is Climber else actor.swing_pivot
		if not _held:
			_handoff = 1.
		elif _catch_point!=current_anchor:
			_reach_from = actor.chest().direction_to(_last_hook)
			_handoff = .0
		_catch_point = current_anchor
		_last_hook = actor.swing_pivot
		if _handoff<1.:
			_handoff = minf(1.,_handoff+dt/.145)
			var offset := actor.swing_pivot-actor.chest()
			var arc := _reach_from.slerp(offset.normalized(),smoothstep(.0,1.,_handoff))
			_last_hook = actor.chest()+arc*offset.length()
		if not _held:
			_missed = false
			_hold_time = 0
			if _flight<.15:
				_swing_lead = 1 if (_launches+_steps)%5 in [0,2,3] else 0
				_flair = sin(_launches*2.4+_style*1.73)
				_launches += 1
			_lead = _swing_lead
		_hold_time += dt
		_release_time = 0
		var line := actor.swing_pivot-actor.chest()
		var radius := maxf(Actor.MIN_ROPE,line.length())
		var direction := Vector3.UP if line.is_zero_approx() else line.normalized()
		var toward := global_basis.inverse()*direction
		if not _held:
			_overhead = smoothstep(-.37,.69,toward.z)
		var tangential := actor.velocity.slide(direction)
		var load := tangential.length_squared()/radius+Actor.GRAVITY*direction.y
		var tight := 1.-smoothstep(.03,.38,actor.rope_length-line.length())
		load = tight*maxf(load,actor.rope_acceleration)
		tension = smoothstep(15.,47.,load)*smoothstep(.09,.22,_hold_time)
		catch = smoothstep(25.,32.,load)*(1.-smoothstep(3.,12.,actor.velocity.dot(direction)))*smoothstep(.21,.61,direction.y)
		catch *= (1.-smoothstep(.26,.62,toward.z))*(1.-smoothstep(.36,.76,absf(toward.x)))*smoothstep(.18,.39,_hold_time)
		taken = smoothstep(-.33,.48,toward.z)
		var pull := smoothstep(-.93,.45,toward.z)
		_swing_arc = lerpf(_swing_arc,pull,1.-exp(-16*dt))
	elif actor.grounded or (actor is Climber and actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE):
		_missed = false
		_hold_time = 0
		_release_time = 0
		_swing_arc = 0
	elif _hold_time>0:
		if _held:
			_missed = actor is Climber and actor.released and not actor.good_release
		_release_time += dt
	_held = actor.hooked
	_arc.follow(actor,global_basis,_handoff,_hold_time,_release_time,2.*_lead-1.,dt)
	catch = maxf(smoothstep(.26,.74,catch),_wall.load)
	_tension = lerpf(_tension,tension,1.-exp(-15.*dt))
	_support_load = move_toward(_support_load,catch,dt*(5.6 if catch>_support_load else 5.0))
	_through = lerpf(_through,taken,1.-exp(-16.*dt))
	_descent = lerpf(_descent,smoothstep(-1.,9.,-actor.velocity.y),1.-exp(-12.*dt))
	var surprise := 1.-smoothstep(.38,.79,_release_time) if _missed else 0.
	if actor.dead:
		surprise = 1.-smoothstep(.25,.55,_fall)
	_alarm = lerpf(_alarm,surprise,1-exp(-18*dt))


func _prepare_landing(dt: float) -> float:
	var amount := 0.0
	var approach := .0
	_floor_time = INF
	var falling := actor.velocity.y < (1. if actor.hooked else -1.)
	var uphill := _primary and (actor as Climber).solo and not actor.hooked and not falling
	if not actor.grounded and (falling or uphill) and not actor.dead:
		var arrival := 1.
		var horizon := .21 if uphill else .32
		var normal := Vector3.ZERO
		var rim := .0
		if _primary and not actor.hooked:
			var player := actor as Climber
			var travel := player.velocity
			if not player.diving:
				horizon += .125*smoothstep(9.,21.,-travel.y)
			var contact := player.test_move(player.global_transform,travel*horizon,_arrival)
			if not contact and player.diving:
				travel = player.drift()
				contact = player.test_move(player.global_transform,travel*horizon,_arrival)
			if contact and (not uphill or (_arrival.get_normal().y>.55 and travel.dot(_arrival.get_normal())< -2.5)):
				arrival = _arrival.get_travel().length()/travel.length()
				normal = _arrival.get_normal()
		else:
			var feet := actor.global_position
			var lead := Vector3(actor.velocity.x,0,actor.velocity.z)*.07
			if actor.hooked:
				var travel := global_basis.inverse()*lead
				if absf(travel.x)>maxf(.3,absf(travel.z)):
					rim = signf(travel.z)
					lead += global_basis.z*.44*rim
			_probe.from = feet+lead+UP*(.57 if actor.hooked else .25)
			_probe.to = _probe.from-UP*2.3
			var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
			if hit:
				arrival = (feet.y-hit.position.y)/maxf(1.,-actor.velocity.y)
				normal = hit.normal
		var floor_hit := normal.y>.55 and _climb.brace==.0
		approach = 1.-smoothstep(.09 if floor_hit else .014,horizon,arrival)
		if floor_hit:
			_floor_time = arrival
			amount = 1.-smoothstep(.01,.18,arrival)
			if actor.hooked and amount>.0 and _arc.landing==.0:
				_arc.rim = rim if normal.y<.9 else .0
	_arc.landing = move_toward(_arc.landing,amount if actor.hooked else .0,dt*12.)
	if not actor.grounded and _arc.landing==.0:
		_arc.rim = .0
	_preplant = move_toward(_preplant,.0 if actor.hooked else amount,dt*(7.5 if actor.grounded else 11.0))
	var load := maxf(.41*_preplant,smoothstep(.025,.144,-_land))
	_brace = lerpf(_brace,load,1.-exp(-21*dt))
	return maxf(approach,_preplant)


func _gestures(dt: float):
	var portrait := 1.0 if greeting else 0.0
	_menu = portrait if _first else move_toward(_menu,portrait,dt*3.9)
	var warning: float = actor.warn if actor is Climber else 0.
	var dazed: float = actor.stagger if actor is Climber else 0.
	var load := .57*smoothstep(.0,.27,warning)+.43*smoothstep(.22,.96,warning)
	_warning = lerpf(_warning,load,1-exp(-24*dt))
	_dive.follow(warning,focus,global_transform,_air_time,dt)
	_stagger = lerpf(_stagger,dazed,1-exp(-35*dt))
	_recover = move_toward(_recover,0,dt*2.18)
	if celebrating or _cheer>0:
		_celebration += dt
		_portrait.win(_celebration,actor.name)
	else:
		_celebration = 0.0
	var cheer := smoothstep(.21,.51,_celebration)*(1-smoothstep(1.71,2.48,_celebration))
	_cheer = move_toward(_cheer,cheer if celebrating else 0.0,dt*6.3)


func _reset_motion():
	_first = true
	_strike.reset()
	_leap.reset()
	_run_jump.reset()
	_vertical.reset()
	_air.reset()
	_dive.reset()
	_pivot.reset()
	for foot in _plant:
		foot.reset()
	_wall.reset()
	_climb.reset()
	rotation.y = 0
	_old_velocity = actor.velocity
	_old_yaw = actor.rotation.y
	_turned = 0
	_inertia = Vector3.ZERO
	_gait.reset()
	_flight = 0
	_air_time = 0
	_grip = 0
	_fall = 0
	_burst = 0
	_extend = .0
	_land = 0
	_land_rate = 0
	_shoulder_drop = .0
	_impact_time = 1
	_swing_toe = Vector3.INF
	_impact_load = .0
	_landing_fold = .0
	_brace = 0.
	_held = false
	_preplant = 0
	_hold_time = 0
	_release_time = 0
	_swing_arc = 0
	_overhead = 0
	_assist = 0
	_support_load = 0
	_arc.reset()
	_tension = 0
	_descent = 0
	_through = 0
	_launches = 0
	_swing_lead = 1
	_lead = 1
	_flair = 0
	_missed = false
	_alarm = 0
	_joy = .0
	_effort = .0
	_celebration = .0
	_cheer = .0
	_drop = 0
	_spin = Vector3.ZERO
	_warning = 0
	_stagger = 0
	_recover = 0
	for spring in [_tail,_brush,_tip,_scarf,_pack,_purse,_coil]:
		spring.reset()
	_ground.reset()


func _locomotion(speed: float, dt: float):
	var settled := (1.-_gait.pace)*(1.-_grip)*(1.-_flight) if actor.grounded else .0
	_ground.follow(actor,global_basis,settled,dt)
	_arc.settle(actor,global_basis,speed,dt)
	var incline := _ground.incline
	var cycle := _gait.phase*TAU
	var run := _gait.pace*(1.0-_flight)
	var lift := smoothstep(0,14,speed)
	var step := sin(cycle)*run
	var breath := sin(_clock*2.61)
	var tug := global_basis.inverse()*actor.chest().direction_to(_last_hook)
	var hang := smoothstep(0,1,_grip)
	var over := cos(_clock*1.34)
	var settle := (1-_gait.pace)*(1-_flight)
	var twist := -.205*_menu
	var lead := float(_lead*2-1)
	var reach := smoothstep(.10,.55,_hold_time)*(1.-_descent)*(1.-_tension)
	var kick := lead*hang*(.138+.15*_swing_arc+.064*_flair-.34*_through-.18*reach)
	var glide := smoothstep(.09,.38,_release_time)*(1-_preplant)*_flight
	var drive := _gait.drive()*run
	var sprint := _gait.sprint
	var brake := _gait.stop*(1.-_flight)
	var free := (1.-_burst)*(1.-_strike.weight)*(1.-_climb.weight)*(1.-_wall.weight)
	free *= (1.-_warning)*(1.-_stagger)*(1.-_leap.shock)*(1.-_preplant)
	var aim := global_basis.inverse()*actor.chest().direction_to(focus) if focus.is_finite() else Vector3.ZERO
	_gait.bound(_air_time,_hold_time,free*smoothstep(.17,.31,_impact_time),aim)
	var float_step := _leap.stride*(1.-_burst)*(1.-_leap.drive)
	var cast := _arc.cast*(1.-_burst)*(1.-_wall.weight)
	var sink := _impact_load*smoothstep(.0,.085,_impact_time)*(1.-smoothstep(.103,.275,_impact_time))
	var shift := Vector3(
		-.032*step+(.018+.023*over)*settle+.046*lead*sink,
		-.023+.004*breath+_land + run*(-.017-.021*sprint-(.021+.034*sprint)*cos(2*cycle-.31-.47*sprint)),
		.013*settle-.018*run-.25*_land)
	shift.x -= .028*_cheer+.040*_warning
	shift.y -= .036*run*absf(_gait.toward.x)+.136*brake
	shift.z += .048*brake
	shift.x += .029*_menu-.037*_style*settle
	shift += _strike.pelvis+_pivot.shift+_dive.shift
	shift += _leap.shift()
	shift += Vector3(.023,.041,-.053)*_extend
	shift += Vector3(-.023,.024,-.052)*cast
	shift.y -= .021*_arc.load
	if actor.grounded and _impact_time>.29 and not tracking and run>.0:
		var brace := run*smoothstep(2.7,5.6,absf(_turned))*(1.-smoothstep(8.,12.,speed))
		brace *= smoothstep(.937,.992,actor.get_floor_normal().y)*(1.-_pivot.ready)
		shift.y -= .042*brace
	shift.y -= .005*_menu+.009*absf(_style)*settle
	shift.y -= .192*_warning+.083*_stagger
	shift.z += .088*_warning + .062*_stagger
	shift += hang*Vector3(.038*lead*(1-2*_swing_arc),-.084*_tension+.031*reach,
			.077*reach-.052*_through)
	shift.y += .020*_cheer - .059*exp(-pow((_celebration-.32)*10,2))*float(celebrating)
	if celebrating:
		shift.y += .019*_portrait.breath-.038*_portrait.exhale
		shift.x += .052*_portrait.exhale
	var tilt := clampf(_turned*.041-_inertia.x*.0027,-.24,.24)
	tilt += .16*_alarm*sin(_release_time*11.7)+.19*_drop*sin(_air_time*7.8)
	var hip := Vector3(
		-(.023+.057*sprint)*run + hang*(.095-.17*reach+.14*_through) - .28*_burst + .36*_land,
		-.139*drive+.065*settle+kick-.147*_warning+.12*lead*glide+.086*_menu,
		.059*step+.049*settle+tilt*.27+.12*lead*hang*(1-1.69*_swing_arc)+.047*_menu)
	hip.y += .29*_strike.weight*_strike.knee*_strike.side-.174*_style*settle
	hip.y += .12*lead*sink
	hip.x -= .09*brake
	hip.x -= .076*_extend
	hip.y += .084*lead*float_step
	hip.y -= .114*cast
	hip.z += .084*cast
	hip += _leap.pelvis()
	hip.z -= .056*_style*settle
	var tow := _arc.weight*(1.-maxf(_burst,smoothstep(.0,1.,_strike.weight)))*(1.-_arc.brace)*(1.-_arc.landing)
	tow *= (1.-_leap.weight)*(1.-_preplant)*(1.-_wall.weight)
	shift = shift.lerp(_arc.shift,tow)
	hip = hip.lerp(_arc.hip,tow)
	shift.y = lerpf(shift.y,_gait.height,_gait.power)
	shift.z -= _gait.power*(.018-.025*cos(2.*cycle-1.08))
	hip.x = lerpf(hip.x,-.75*_gait.pitch,_gait.power)
	hip.y = lerpf(hip.y,-.34*_gait.twist,_gait.power)
	if _wall.weight>0:
		shift = shift.lerp(Vector3(-.053*_wall.side,-.095+.013*breath,.083),_wall.weight)
		hip = hip.lerp(Vector3(.067,-.17*_wall.side,.128*_wall.side),_wall.weight)
	shift -= incline*.145
	shift.y -= .158*_ground.effort
	hip.z -= incline.x*.146
	hip.x += incline.z*.137
	if _climb.weight>0:
		shift = shift.lerp(_climb.shift,_climb.weight)
		hip = hip.lerp(_climb.hip,_climb.weight)
	var soaring := _air.weight*(1.-_strike.weight)
	hip = hip.lerp(_air.hip,soaring)
	shift.y += .09*soaring*_air.pitch_weight
	if _run_jump.weight>.0:
		hip = hip.lerp(_run_jump.hip,_run_jump.weight)
		shift = shift.lerp(_run_jump.shift,_run_jump.weight)
	if _vertical.weight>.0:
		hip = hip.lerp(_vertical.hip,_vertical.weight)
		shift = shift.lerp(_vertical.shift,_vertical.weight)
	shift.z -= .261*_climb.brace
	hip.x -= .51*_climb.brace
	var impact := (1.-.7*hang)*(1.-.78*_climb.weight)
	shift += _leap.deflection()*impact
	shift.y -= .087*_leap.compress*_climb.weight
	hip += Vector3(.11*_leap.spring.z,.15*_leap.recoil.z,-.19*_leap.recoil.x)*impact
	hip += _dive.hip
	if armed.stance>.0:
		hip = hip.lerp(armed.hips(hip),armed.stance)
		shift += armed.shift()*armed.stance
	var pelvis := _angles("Hip",hip,shift)
	var lean := clampf(_inertia.z*.0037,-.19,.19)-.45*_burst+1.64*_land
	lean -= (.057+.208*sprint)*run*maxf(.19,-_gait.toward.z)
	lean -= (.111+.066*_leap.fall)*float_step*_leap.forward+.409*brake
	tilt -= .14*_leap.bank*float_step
	tilt -= .049*step+.132*run*_gait.toward.x
	var fold := .327*sink
	if _primary and not actor.hooked and _strike.weight==.0 and _leap.shock==.0:
		var prepare := _preplant*smoothstep(9.,14.,-actor.velocity.y)
		var load := smoothstep(.48,.91,_impact_load)*(1.-smoothstep(.073,.17,_impact_time))
		var stride := maxf(_leap.stride,_gait.sprint*_gait.pace)
		lean -= .14*prepare*(1.-stride)
		fold += (.155-.97*_land)*load*(1.-stride)
	if _primary and not actor.grounded and _burst==.0:
		fold = move_toward(_landing_fold,.0,dt*12.)
	_landing_fold = fold
	lean -= fold+.065*_preplant
	lean -= .134*cast+.105*_extend
	tilt += .079*cast
	lean += hang*clampf(.14+tug.z*.29-.19*reach+.08*_tension,-.39,.37)-_flight*.13*lift
	lean -= incline.z*.139+.065*_ground.effort
	tilt += incline.x*.218
	var counter := .295*drive+twist-(.095+tug.x*.39)*hang-.095*settle-.15*_cheer
	counter -= .224*lead*sink
	counter -= lead*.213*float_step+.127*_gait.arm_ahead*brake
	counter += .43*cast+.186*_extend
	tilt += .083*lead*sink
	counter += _pivot.twist-.31*_pivot.lag-.15*_pivot.guard
	lean -= .086*_pivot.ready+.11*_pivot.guard
	counter += .31*_style*settle-.92*kick+glide*(.18*_flair-.2*lead)+.18*_style*hang
	counter += hang*(.27*reach-.19*_descent+.27*_through)
	tilt += hang*lead*(-.12+.21*reach+.14*_tension-.17*_through)
	lean += .17*_alarm+.19*_drop-.44*_warning+.32*_stagger
	counter += -.35*_warning+.33*_burst-.32*_stagger
	tilt -= .23*_warning-.19*_burst-.25*_stagger
	counter += .27*_drop*cos(_air_time*5.7)+_strike.twist+_dive.twist
	if celebrating:
		lean += .074*_portrait.breath-.123*_portrait.exhale
		counter += .127*_portrait.exhale-.078*_portrait.breath
	lean += _strike.pitch+_dive.lean
	tilt += _strike.roll+_dive.tilt
	var launch := _leap.shoulders()
	lean += launch.x
	counter += launch.y
	tilt += launch.z
	lean = lerpf(lean,_arc.shoulders.x,tow)
	counter = lerpf(counter,_arc.shoulders.y,tow)
	tilt = lerpf(tilt,_arc.shoulders.z,tow)
	lean = lerpf(lean,-.49*_gait.pitch,_gait.power)
	counter = lerpf(counter,_gait.twist,_gait.power)
	lean = lerpf(lean,_air.shoulders.x,soaring)
	counter = lerpf(counter,_air.shoulders.y,soaring)
	tilt = lerpf(tilt,_air.shoulders.z,soaring)
	if _wall.weight>0:
		lean = lerpf(lean,.215+.04*breath,_wall.weight)
		counter = lerpf(counter,-.48*tug.x+.055*_wall.side,_wall.weight)
		tilt = lerpf(tilt,-.26*tug.x,_wall.weight)
	counter = _pivot.shoulders(counter)
	if _climb.weight>0:
		lean = lerpf(lean,_climb.lean,_climb.weight)
		counter = lerpf(counter,_climb.twist,_climb.weight)
		tilt = lerpf(tilt,_climb.roll,_climb.weight)
	if _run_jump.weight>.0:
		lean = lerpf(lean,_run_jump.spine.x,_run_jump.weight)
		counter = lerpf(counter,_run_jump.spine.y,_run_jump.weight)
		tilt = lerpf(tilt,_run_jump.spine.z,_run_jump.weight)
	if _vertical.weight>.0:
		lean = lerpf(lean,_vertical.spine.x,_vertical.weight)
		counter = lerpf(counter,_vertical.spine.y,_vertical.weight)
		tilt = lerpf(tilt,_vertical.spine.z,_vertical.weight)
	var flinch := _leap.fold()*impact
	lean -= .17*_climb.brace
	lean += flinch.x
	counter += flinch.y
	tilt += flinch.z
	var lower := Basis.from_euler(Vector3(.58*lean,.50*counter,.36*tilt))
	var upper := Basis.from_euler(Vector3(.42*lean+.012*breath,.50*counter,
		.37*tilt+.022*over*settle+.084*_warning+.109*_cheer-.087*_menu))
	if armed.stance>.0:
		var spine := armed.spine(pelvis,Vector3(lean,counter,tilt),_burst,_arc.harness())
		lower = lower.slerp(Basis.IDENTITY.slerp(spine,.48),armed.stance)
		upper = upper.slerp(Basis.IDENTITY.slerp(spine,.52),armed.stance)
	var waist := _set_pose("Waist",lower)
	var chest := _set_pose("Chest",upper)
	_gaze(chest,hang,dt,armed.gaze() if armed.carrying else Vector3.INF)
	_secondary(lift,hang,dt,armed.enabled)
	for i in 2:
		Legs.pose(self,i,pelvis,speed,hang,dt)
		if not armed.carrying:
			Arms.pose(self,i,run,hang,dt)
			if (hang>0 and (i==1 or _support_load>0)) or _strike.weight>0:
				Arms.pose(self,i,run,hang,dt,true)
	if armed.carrying:
		armed.carry(self,chest)
	_belt(waist.affine_inverse(),tilt,step,dt,run*free,_gait.power)
