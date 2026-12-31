extends RefCounted

const Climber := preload("res://scripts/climber.gd")
const Grove := preload("res://scripts/grove.gd")
const MAX_STEPS := 60
const INTERVAL := 1. / 20.
const TICKS := 3
const DT := INTERVAL / TICKS
const CAST_STEPS := 30


class Forecast:
	const BEARING_TICKS := 2*TICKS
	const LEG_TICKS := 7*TICKS

	var points := PackedVector3Array()
	var normal := Vector3.ZERO
	var climbable := false
	var contact_tick := 0
	var steps := 0
	var rose := false
	var _initial_swing_pivot := Vector3.ZERO
	var _first_loaded := MAX_STEPS*TICKS
	var _swing := PackedVector3Array()

	func first_return() -> int:
		for tick in range(_first_loaded+BEARING_TICKS,_swing.size()-1):
			var tip := _swing[tick]
			if tip.y<=_swing[tick-1].y or tip.y<_swing[tick+1].y:
				continue
			var inward := (_initial_swing_pivot-tip).slide(Vector3.UP)
			var before := _swing[tick-BEARING_TICKS]-tip
			var after := _swing[mini(_swing.size()-1,tick+BEARING_TICKS)]-tip
			if before.dot(inward)<=.0 or after.dot(inward)<=.0:
				continue
			if _leg(tick,-1).dot(_leg(tick,1))<=.3:
				continue
			var segment := roundi(float(tick)/TICKS)
			if segment<points.size()-1:
				return segment
		return 0

	func _leg(tip: int, step: int) -> Vector3:
		var end := clampi(tip+LEG_TICKS*step,0,_swing.size()-1)
		var limit := .25*_swing[tip].distance_squared_to(_initial_swing_pivot)
		var i := tip+step
		while i!=end and _swing[tip].distance_squared_to(_swing[i])<limit:
			i += step
		var shortfall := LEG_TICKS-absi(end-tip)
		var start := tip+step*mini(shortfall,absi(i-tip)-1)
		return _swing[start].direction_to(_swing[i])


static func predict(hero: Climber, wind := .0, climb_to := -INF,
		steering := Vector3.INF, chase = null) -> Forecast:
	if hero.dead or hero.grounded or hero.grip.mode!=Climber.SurfaceGrip.Mode.FREE:
		return Forecast.new()
	return _forecast(hero,wind,climb_to,steering,hero.swing_pivot,null,hero.cast_axis,false,chase)


static func release(hero: Climber, steering: Vector3, chase = null) -> Forecast:
	if not hero.hooked or hero.dead or hero.grounded or hero.grip.mode!=Climber.SurfaceGrip.Mode.FREE:
		return Forecast.new()
	return _forecast(hero,.0,-INF,steering,hero.swing_pivot,null,Vector3.ZERO,true,chase)


static func cast(hero: Climber, target_anchor: Vector3, pull: Climber.Pull, climb_to: float,
		steering: Vector3, axis := Vector3.ZERO) -> Forecast:
	var launch := hero.plan_launch(target_anchor,hero.release_velocity(),pull)
	return _forecast(hero,.0,climb_to,steering,target_anchor,launch,axis)


static func _forecast(hero: Climber, wind: float, climb_to: float, steering: Vector3,
		swing_pivot: Vector3, launch: Climber.Launch, axis: Vector3, releasing := false, chase = null) -> Forecast:
	var path := Forecast.new()
	path._initial_swing_pivot = swing_pivot
	path.steps = CAST_STEPS if launch else clampi(roundi(hero.tuning.path_time/INTERVAL),1,MAX_STEPS)
	var from := hero.global_transform
	var feet := from.origin
	var v := hero.velocity
	var wish := hero._steer if not steering.is_finite() else steering
	var delaying := not launch and hero.steer_after_tap!=Vector3.ZERO
	if delaying and not steering.is_finite():
		wish = hero.steer_after_tap
	var hang := hero.hang_time
	var swing_turn := hero.swing_turn
	var attached := hero.hooked
	var rope := hero.rope_length
	var rounding := attached and not launch and not releasing and hero._reel_exit.is_finite()
	var slack := hero._take_up
	var constraint := Climber.RopeStep.new()
	var pull := hero._pending_pull
	var charge := hero.air_brake_left
	var plant := hero._brake_left
	var held := (hero.air_braking or hero._jump_age>=.0) and not hero._exhausted
	if releasing:
		v = hero.release_velocity()
		attached = false
		swing_turn = .0
		delaying = false
		held = hero.air_braking and not hero._exhausted
	elif launch:
		if axis!=Vector3.ZERO and wish==Vector3.ZERO:
			wish = axis
			delaying = true
		attached = true
		hang = .0
		swing_turn = .0
		v = launch.velocity
		rope = launch.rope_length
		slack = launch.take_up
		pull = launch.pending_pull
		plant = .0
		held = false
	var look: Vector2 = chase.held_look(DT) if chase else Vector2.ZERO
	var heading_step: float = chase.look_turn(look) if chase else .0
	var follow: bool = attached and wish!=Vector3.ZERO and chase and chase.follows_swing(look)
	var yaw: float = chase.yaw if chase else .0
	var wait: float = chase._look_time if chase else .0
	var hit := KinematicCollision3D.new()
	var descended := false
	var bends: Climber.RopeContact
	path.points.append(hero.chest())
	if attached:
		path._swing.append(hero.chest())
		if hero.bends.surface:
			bends = Climber.RopeContact.new()
			bends.surface = hero.bends.surface
			if not launch:
				bends.inherit_path(hero.bends)
	for tick in path.steps*TICKS:
		var offset := feet+Climber.CHEST_OFFSET-swing_pivot
		if attached and is_finite(climb_to):
			if feet.y>=climb_to or rope<3.5:
				climb_to = -INF
				wind = .0
			else:
				var inward := -v.dot(offset.normalized())
				wind = -maxf(smoothstep(.0,.16,hang),minf(1.,inward/Climber.REEL_SPEED))
		if attached and wind!=.0:
			axis = Vector3.ZERO
			pull = .0
			slack = .0
			rope = clampf(rope+wind*Climber.REEL_SPEED*DT,Climber.MIN_ROPE,Climber.MAX_ROPE)
		elif attached and pull>.0:
			var gain := minf(pull,DT*Climber.TRANSFER_PULL)
			v -= offset.normalized()*gain
			pull -= gain
		var braking := false
		if held and charge>.0:
			braking = hero.air_braking or hero._jump_age+(tick+1)*DT>=Climber.BRAKE_HOLD
		if braking:
			charge -= DT
			held = charge>=.00001
		elif held:
			charge = minf(hero.tuning.brake_capacity,charge+DT*hero.tuning.brake_recharge)
		if heading_step!=.0:
			wish = wish.rotated(Vector3.UP,heading_step)
			if attached and hang>.0:
				swing_turn = clampf(swing_turn+heading_step,-PI,PI)
		var tapping := delaying and hang<Climber.CAST_TAP
		var steer := Vector3.ZERO if tapping else wish
		if plant>.0:
			var span := minf(plant,DT)
			v = hero.plant_velocity(feet,v,steer,span)
			plant -= span
		var turn := Climber.turn_step(swing_turn,DT)
		swing_turn -= turn
		if turn!=.0 or braking or (axis!=Vector3.ZERO and not tapping and wish.dot(axis)<.99):
			axis = Vector3.ZERO
		v = hero.flight_velocity(v,steer,DT,attached,braking,turn,axis,(tick+1)*DT,feet)
		hang += DT

		var motion := v*DT
		rounding = rounding and (wind<.0 or hero.recovering) and steer==Vector3.ZERO and not braking
		if rounding:
			v = hero.rim_velocity(feet)
			motion = v*DT
			rope = clampf((offset+motion).length(),Climber.MIN_ROPE,Climber.MAX_ROPE)
			rounding = v.y<=Climber.REEL_SPEED*.99
		elif attached:
			if constraint.solve(offset,v,rope,slack,DT):
				path._first_loaded = mini(path._first_loaded,tick)
				motion = constraint.sweep_velocity*DT
				v = constraint.outgoing
			rope = constraint.length
			slack = constraint.take_up
		var impact := hero.test_move(from,motion,hit,hero.safe_margin)
		var travel := hit.get_travel()
		if not impact and travel!=motion and not motion.is_zero_approx():
			var along := travel.project(motion)
			if travel.distance_to(along)<=hero.safe_margin+.00001:
				travel = along
		feet = from.origin+travel
		if Grove.out_of_bounds(feet,hero.solo):
			break
		if attached:
			if bends:
				bends.advance(from.origin+Climber.CHEST_OFFSET,feet+Climber.CHEST_OFFSET,swing_pivot,rope,slack)
				swing_pivot = bends.swing_pivot
				rope = bends.length
				slack = bends.take_up
			path._swing.append(feet+Climber.CHEST_OFFSET)
		if impact:
			path.contact_tick = tick+1
			path.normal = hit.get_normal()
			if hero.solo and not attached and path.normal.y<cos(hero.floor_max_angle):
				path.climbable = hero.grip.can_catch_at(hero,hit,v,steer,path.contact_tick*DT)
			path.points.append(feet+Climber.CHEST_OFFSET)
			break
		if launch and not path.rose:
			descended = descended or v.y<-.45
			path.rose = Climber.rising(descended,hang,v)
		if (tick+1)%TICKS==0:
			path.points.append(feet+Climber.CHEST_OFFSET)
		if follow:
			wait = maxf(.0,wait-DT)
			if wait==.0:
				var pan: float = chase.follow_turn(yaw,v,DT)
				if pan!=.0:
					wish = wish.rotated(Vector3.UP,pan)
					yaw += pan
		from.origin = feet
	return path
