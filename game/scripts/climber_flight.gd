extends "res://scripts/actor.gd"

enum Jump { GROUND, AIR, ROPE, WALL }
signal launched(kind: int)

const REACH_TO_FLOOR := 1.1
const CAST_INTERVAL := .36
const SWING_TURN_RATE := TAU
const AIR_TURN_GAIN := 1.25
const AIR_REVERSE_GAIN := 1.5
const DIVE_ACCEL := 25.
const BRAKE_HOLD := .18
const SPRING_SPEED := 4.5
const SPRING_AHEAD := 2.5/60.
const FlightSettings := preload("res://scripts/flight_settings.gd")
const SurfaceGrip := preload("res://scripts/surface_grip.gd")

var player_controlled := false
var tuning := FlightSettings.new()
var grip := SurfaceGrip.new()
var _steer := Vector3.ZERO
var steer_after_tap := Vector3.ZERO
var swing_turn := .0
var cast_axis := Vector3.ZERO
var released := false
var good_release := false
var hang_time := 0.
var _brake_capacity := tuning.brake_capacity
var air_brake_left := _brake_capacity
var air_braking := false
var dive_held := false
var _jump_age := -1.
var _jump_cut := INF
var jump_gravity := GRAVITY
var _stride_left := .0
var _stride_weight := .0
var _spring_face := Vector3.ZERO
var _air_jump := true
var _exhausted := false
var _descended := false
var _plant_left := 0.
var _reel_exit := Vector3.INF
var _pending_pull := 0.


func clear_jump():
	air_braking = false
	_jump_age = -1.
	_jump_cut = INF
	_spring_face = Vector3.ZERO


func sync_brake_capacity():
	if _brake_capacity!=tuning.brake_capacity:
		air_brake_left = air_brake_left/_brake_capacity*tuning.brake_capacity
		_brake_capacity = tuning.brake_capacity


func _recharge(dt: float):
	air_brake_left = minf(_brake_capacity,air_brake_left+dt*tuning.brake_recharge)


func jump_input(dt: float, pressed: bool, held: bool, brake := false) -> bool:
	if hooked:
		clear_jump()
		_brake(dt,brake)
		return false
	var gripping := grip.mode!=SurfaceGrip.Mode.FREE
	var jump := pressed
	if pressed:
		clear_jump()
		_jump_age = .0
		if grip.jump_after_drop(self):
			jump = false
			launched.emit(Jump.WALL)
		elif not gripping and not grounded and _coyote_time<=dt and _plant_left<=dt and _air_jump:
			interrupt_stride()
			var rise := clampf(velocity.y+3.,JUMP_SPEED,JUMP_SPEED+GRAVITY*BRAKE_HOLD)
			velocity.y = maxf(velocity.y,rise)
			_air_jump = false
			jump = false
			launched.emit(Jump.AIR)
	if not held:
		if _jump_cut!=INF:
			velocity.y = minf(velocity.y,_jump_cut)
		clear_jump()
	elif _jump_age>=.0:
		_jump_age += dt
		if _jump_age>=BRAKE_HOLD:
			_jump_cut = INF
	_brake(dt,brake or _jump_age>=BRAKE_HOLD)
	return jump


func _jump_from_ground(dt: float, dashing: bool) -> void:
	super(dt,dashing)
	if player_controlled:
		var speed := velocity.slide(Vector3.UP).length()
		_stride_weight = .0 if hooked or dashing else smoothstep(.65,.89,speed/run_speed)
		if _stride_weight>.0:
			var duration := tuning.jump_distance/run_speed
			var gravity := 8.*tuning.jump_height/(duration*duration)
			jump_gravity = lerpf(GRAVITY,gravity,_stride_weight)
			var lift := .5*gravity*(duration+dt)-safe_margin/duration
			velocity.y = lerpf(JUMP_SPEED,lift,_stride_weight)
			_stride_left = 2.*velocity.y/jump_gravity-dt
		launched.emit(Jump.GROUND)


func _end_stride():
	_stride_left = .0
	_stride_weight = .0
	jump_gravity = GRAVITY


func stride_exit_velocity(incoming: Vector3) -> Vector3:
	if _stride_left==.0 or incoming.y<=.0:
		return incoming
	var half_step := .5*get_physics_process_delta_time()
	var speed := maxf(.0,incoming.y-half_step*jump_gravity)
	incoming.y = speed*sqrt(GRAVITY/jump_gravity)+half_step*GRAVITY
	return incoming


func interrupt_stride():
	velocity = stride_exit_velocity(velocity)
	_end_stride()


func gravity_drop(time: float) -> float:
	if not air_braking and _stride_left==.0:
		return .5*GRAVITY*time*time
	var dt := get_physics_process_delta_time()
	var projected := velocity
	var drop := .0
	for tick in ceili(time/dt):
		var elapsed := tick*dt
		var braking := air_braking and air_brake_left-elapsed>=.00001
		projected = flight_velocity(projected,Vector3.ZERO,dt,hooked,braking,.0,Vector3.ZERO,elapsed+dt)
		drop += (velocity.y-projected.y)*minf(dt,time-elapsed)
	return drop


func _brake(dt: float, requested: bool):
	if not requested:
		_exhausted = false
	air_braking = requested and not grounded and grip.mode==SurfaceGrip.Mode.FREE and not _exhausted and air_brake_left>.0
	if air_braking:
		air_brake_left = maxf(.0,air_brake_left-dt)
		_exhausted = air_brake_left<.00001
		if _exhausted:
			air_brake_left = .0
	else:
		_recharge(dt)


func jump_from_rope(wish := Vector3.ZERO):
	var out := grip.spring_normal(self)
	let_go()
	clear_jump()
	grip.reset()
	_jump_buffer = .0
	_coyote_time = .0
	steer_after_tap = Vector3.ZERO
	_jump_age = .0
	_jump_cut = maxf(velocity.y,JUMP_SPEED)
	velocity.y = maxf(velocity.y,JUMP_SPEED+GRAVITY*BRAKE_HOLD)
	var push := lerpf(SPRING_SPEED,8.,maxf(.0,-wish.dot(out)))
	velocity += out*maxf(.0,push-velocity.dot(out))
	if out!=Vector3.ZERO and get_slide_collision_count()==0 and test_move(global_transform,CHEST_OFFSET):
		_spring_face = out
	launched.emit(Jump.ROPE)


static func turn_step(remaining: float, dt: float) -> float:
	return clampf(remaining,-SWING_TURN_RATE*dt,SWING_TURN_RATE*dt)


func _air_velocity(v: Vector3, wish: Vector3, dt: float) -> Vector3:
	var turn := turn_step(swing_turn,dt)
	swing_turn -= turn
	return flight_velocity(v,wish,dt,hooked,air_braking,turn,cast_axis)


func flight_velocity(v: Vector3, wish: Vector3, dt: float, attached: bool, braking: bool,
		turn := .0, axis := Vector3.ZERO, ahead := .0, at := Vector3.INF) -> Vector3:
	if attached and turn!=.0:
		v = v.rotated(Vector3.UP,turn)
	elif attached and not braking and axis!=Vector3.ZERO and wish.dot(axis)>.99:
		var flat := v.slide(Vector3.UP)
		if flat.dot(axis)>run_speed*.5:
			var limit := 5.*dt/flat.length()
			v = v.rotated(Vector3.UP,clampf(flat.signed_angle_to(axis,Vector3.UP),-limit,limit))
	if not player_controlled or (attached and not braking):
		return super._air_velocity(v,wish,dt)
	var flat := v.slide(Vector3.UP)
	var target := wish*run_speed*tuning.air_speed
	var gravity := GRAVITY
	if _stride_left>.0 and not attached:
		var span := _stride_left-maxf(.0,ahead-dt)
		gravity = lerpf(GRAVITY,jump_gravity,clampf(span/dt,.0,1.))
		if span>.00001 and tuning.air_speed>1.:
			target = target.lerp(wish*run_speed,_stride_weight)
	if braking:
		var excess := maxf(.0,flat.length()-target.length())
		flat = flat.limit_length(target.length()+excess*exp(-tuning.brake_drag*dt))
		var sink := -tuning.brake_fall
		if v.y<sink:
			v.y = lerpf(v.y,sink,1.-exp(-8.*dt))
		else:
			v.y = maxf(sink,v.y-gravity*dt)
	else:
		if dive_held and not attached:
			v.y -= DIVE_ACCEL*smoothstep(.0,7.,-v.y)*dt
		v.y -= gravity*dt
	if wish!=Vector3.ZERO:
		if wish.length_squared()>.99:
			target += wish*maxf(.0,flat.dot(wish)-target.length())
		if braking or _jump_age>=.0:
			flat = flat.move_toward(target,tuning.air_accel*dt)
		else:
			flat = _steer_air(flat,wish,target,dt,at,v.y)
	v = Vector3(flat.x,v.y,flat.z).limit_length(SPEED_LIMIT)
	if (not attached and _spring_face!=Vector3.ZERO and v.y>.0
			and wish.dot(_spring_face)<.0 and _jump_age+ahead<SurfaceGrip.SPRING_WINDOW):
		return _round_lip(v,at)
	return v


func _steer_air(flat: Vector3, wish: Vector3, target: Vector3, dt: float, at: Vector3, vertical: float) -> Vector3:
	var speed := flat.length()
	var strength := minf(1.,wish.length())
	var pressure := strength*(2.-strength)
	var step := tuning.air_accel*dt
	var fast := smoothstep(run_speed*.65,run_speed,speed)
	var heading := wish.normalized()
	var opposed := smoothstep(.0,.7,-flat.normalized().dot(heading))
	var boost := opposed*strength*fast
	if boost>.0 and _over_floor(at if at.is_finite() else global_position):
		boost = .0
	var brake_step := step*minf(1.,strength*2.)*lerpf(1.,AIR_REVERSE_GAIN,boost)
	var brake := flat.move_toward(target,brake_step)
	if fast==.0 or opposed>=1.:
		return brake
	var error := flat.signed_angle_to(wish,Vector3.UP)
	var turn := maxf(step*AIR_TURN_GAIN/speed,absf(error)*step/(run_speed*.75))
	var rate := minf(turn,SWING_TURN_RATE*AIR_TURN_GAIN*dt)*pressure
	var angle := clampf(error,-rate,rate)
	var change := step*pressure if speed<target.length() else step*AIR_TURN_GAIN*2.*strength*(1.-strength)
	var pace := move_toward(speed,target.length(),change)
	var corrected := flat.rotated(Vector3.UP,angle).normalized()*pace
	var arc := smoothstep(.9,1.1,absf(vertical)/(run_speed*.25))
	var forward := flat.dot(heading)
	var cruising := smoothstep(run_speed*.95,run_speed,forward)
	var drift := flat.cross(heading).length()
	var trim := 1.-smoothstep(run_speed*.5,run_speed*.65,drift)
	var along := heading*maxf(target.length(),forward)
	var aligned := flat.move_toward(along,brake_step).limit_length(pace)
	corrected = corrected.lerp(aligned,arc*cruising*trim)
	return brake.lerp(corrected,fast*(1.-opposed))


func _round_lip(v: Vector3, at: Vector3) -> Vector3:
	var from := global_transform
	if at.is_finite():
		from.origin = at
	var hit := KinematicCollision3D.new()
	if not test_move(from,v*SPRING_AHEAD,hit,safe_margin) or not hit.get_collider().has_meta(&"bark"):
		return v
	var n := hit.get_normal()
	var approach := -v.dot(n)
	if n.dot(_spring_face)<.65 or approach<=.0 or approach>=.42*v.length():
		return v
	var gap := -hit.get_travel().dot(n)-safe_margin
	var along := v.slide(n)-n*clampf(gap*8.,.0,approach)
	var slope := smoothstep(.0,.05,absf(n.y))
	var separate := .08
	if n.y<.0:
		separate = approach*lerpf(-.25,.04,smoothstep(2.9,3.1,approach))
	else:
		n.y *= .7
		n = n.normalized()
	var slide := (v.slide(n)+n*separate).normalized()*v.length()
	slide = along.lerp(slide,slope)
	slide.y = minf(slide.y,v.y)
	return slide


static func rising(descended: bool, hang: float, v: Vector3) -> bool:
	return descended and hang>CAST_INTERVAL and v.length()>=10. and v.y>3.


func in_window() -> bool:
	return hooked and rising(_descended,hang_time,velocity)


func release_velocity() -> Vector3:
	if in_window() and chest().distance_to(swing_pivot)>=rope_length-.12:
		var line := chest().direction_to(swing_pivot)
		if line.y>.5 and velocity.y<7.25:
			var tug := minf(4.8,(7.25-velocity.y)/line.y)
			return (velocity+line*tug).limit_length(SPEED_LIMIT)
	return velocity


func let_go(pull_up := false) -> void:
	if not hooked:
		return
	released = true
	cast_axis = Vector3.ZERO
	swing_turn = .0
	_pending_pull = .0
	good_release = in_window() or velocity.y>-3.
	if pull_up:
		velocity = release_velocity()
	hooked = false
	_reel_exit = Vector3.INF


func _over_floor(at: Vector3) -> bool:
	return grounded or _floor_below(at)


func _floor_below(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(
			at+Vector3.UP*.08,at-Vector3.UP*REACH_TO_FLOOR,collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y>=cos(floor_max_angle)


func drift() -> Vector3:
	if grounded or grip.mode!=SurfaceGrip.Mode.FREE:
		return velocity
	return flight_velocity(velocity,_steer,.175,hooked,air_braking,.0,cast_axis)
