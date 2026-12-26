extends RefCounted
## Turn the rig separately from the capsule. Hold each planted boot’s world yaw.

const Actor := preload("res://scripts/actor.gd")

var ready := .0
var guard := .0
var twist := .0
var shift := Vector3.ZERO
var lead := .0
var looking := .0
var turn := .0
var lag := .0
var foot := Vector2.ZERO
var lift := Vector2.ZERO
var threat := Vector3.INF

var _ahead := INF
var _active := false
var _boot := Vector2.ZERO
var _moving := -1
var _from := .0
var _to := .0
var _step := .0
var _rate := .0
var _follow := .0
var _previous := .0
var _release := .0
var _watch := PhysicsRayQueryParameters3D.new()
var _focus := .0
var _spot := .0
var _cross := .0
var _walk := Vector2.ZERO
var _side := .0
var _strafe := .0
var _height := .0


func reset() -> void:
	_ahead = INF
	_active = false
	_relax(1.)
	_spot = .0
	_height = .0
	threat = Vector3.INF
	_release = .0
	ready = .0
	guard = .0
	twist = .0
	lead = .0
	looking = .0
	shift = Vector3.ZERO
	foot = Vector2.ZERO
	lift = Vector2.ZERO


func follow(actor: Actor, old_yaw: float, local_yaw: float, target: Vector3,
		locked: bool, nearby: Array[Actor], dt: float) -> float:
	var facing := old_yaw+local_yaw
	var cap := actor.rotation.y
	var velocity: Vector3 = actor.velocity
	var speed := Vector2(velocity.x,velocity.z).length()
	var resting := actor.grounded and not actor.hooked and speed<.76
	threat = Vector3.INF
	var running := actor.name==&"Player" and actor.grounded and not locked and not actor.hooked
	running = running and actor.dash_cooldown<Actor.DASH_PERIOD-.26
	if not running or (speed<=.76 and (ready>=.18 or not target.is_finite())):
		_ahead = INF
	if resting and actor.name!=&"Player" and not target.is_finite():
		threat = _notice(actor,nearby)
		if threat.is_finite():
			target = threat
			locked = true
	var line := target-actor.global_position if target.is_finite() else Vector3.ZERO
	if resting and Vector2(line.x,line.z).length_squared()>.09:
		_relax(dt)
		var aim := atan2(-line.x,-line.z)
		if not _active:
			_active = true
			_boot = Vector2(facing,facing)
			_moving = -1
			_previous = aim
			_follow = .0
		_release = 1.
		_follow = lerpf(_follow,clampf(angle_difference(_previous,aim)/dt,-4.,4.),1.-exp(-17.*dt))
		_previous = aim
		var heading := _pivot(aim,locked,dt)
		var gap := angle_difference(heading,aim)
		ready = move_toward(ready,1.,dt*5.5)
		guard = move_toward(guard,1. if locked else .0,dt*6.5)
		looking = clampf(gap,-1.25,1.25)
		_spot = looking
		lead = lerpf(lead,clampf(gap,-.56,.56),1.-exp(-23.*dt))
		twist = lerpf(twist,clampf(gap*.62,-.52,.52),1.-exp(-11.7*dt))
		var transfer := lift.x-lift.y
		shift = Vector3(.065*transfer,-.034-.057*guard-.035*absf(transfer),-.025*guard)*ready
		turn = angle_difference(facing,heading)/dt
		# Through a momentary stop, spot the shoulder already opening into the turn.
		if is_finite(_ahead) and absf(gap)>1.98 and absf(turn)>.5:
			_ahead = .73*signf(turn)
		lag = .0
		return angle_difference(cap,heading)
	_active = false
	ready = move_toward(ready,.0,dt*9.)
	lead = move_toward(lead,.0,dt*7.)
	twist = lerpf(twist,.0,1.-exp(-15.*dt))
	foot = foot.move_toward(Vector2.ZERO,dt*7.)
	lift = lift.move_toward(Vector2.ZERO,dt*10.)
	# On reverse jumps, keep the feet facing takeoff while the capsule turns.
	var goal := cap
	if _release>.0:
		if speed>.76:
			goal = lerp_angle(cap,atan2(-velocity.x,-velocity.z),smoothstep(.0,.56,_release))
		_release = move_toward(_release,.0,dt*2.58)
	elif running and speed>.76:
		# Open the hips into lateral travel without changing the aim or
		# turning a backpedal into a full reversal.
		var side := actor.global_basis.x.dot(velocity)/speed
		var reverse := actor.global_basis.z.dot(velocity)/speed
		var angle := lerpf(1.16,1.32,smoothstep(3.,9.,speed))
		goal -= side*angle*smoothstep(.76,3.7,speed)*(1.-smoothstep(.0,.8,reverse))
	goal = _track(actor,facing,goal,line,speed,locked,dt)
	guard = move_toward(guard,_strafe*.82,dt*8.)
	shift = shift.move_toward(Vector3.DOWN*(.073*_strafe),dt*.81)
	var damping := 15.5 if actor.grounded else 19.5
	var yaw_gap := angle_difference(facing,goal)
	turn = clampf(yaw_gap*(1.-exp(-damping*dt))/dt,-17.,17.)
	lag = clampf(turn*dt-yaw_gap,-1.38,1.38)
	# A reversing runner spots the exit before the hips square up.
	if running and speed>.76 and (is_finite(_ahead) or absf(turn)>14.):
		var travel := atan2(-velocity.x,-velocity.z)
		var gap := angle_difference(facing+turn*dt,travel)
		if is_finite(_ahead) or absf(gap)>1.98:
			_ahead = clampf(gap*.67,-.73,.73)
	_advance(actor,facing+turn*dt,dt)
	return angle_difference(cap,facing+turn*dt)


func _pivot(aim: float, locked: bool, dt: float) -> float:
	var heading := .5*(_boot.x+_boot.y)
	var gap := angle_difference(heading,aim)
	lift = Vector2.ZERO
	if _moving<0:
		# Step into the turn and shift weight before lifting the trailing boot.
		var spread := _boot.x-_boot.y
		var threshold := .23 if locked else .53
		if absf(gap)>threshold or absf(spread)>.22:
			var side := gap if absf(gap)>.11 else spread
			var trail := 0 if side*spread<0 else 1
			_moving = trail if absf(spread)>.16 else (0 if side>0 else 1)
			var planted := _boot[1-_moving]
			var prediction := .0 if locked else _follow*.112
			var goal := heading+gap+prediction
			_from = _boot[_moving]
			_to = planted+clampf(goal-planted,-1.15,1.15)
			_step = .0
			_rate = 7.58 if locked else 5.88
	if _moving>=0:
		_step = minf(1.,_step+dt*_rate)
		_boot[_moving] = lerpf(_from,_to,smoothstep(.0,1.,_step))
		lift[_moving] = sin(_step*PI)*smoothstep(.0,.6,absf(_from-_to))
		if _step>=1.:
			_moving = -1
	heading = .5*(_boot.x+_boot.y)
	foot = _boot-Vector2(heading,heading)
	return heading


# Idle rivals can spot a dash and guard without turning their capsule.
func _notice(actor: Actor, nearby: Array[Actor]) -> Vector3:
	var gap := 28.
	var seen := Vector3.INF
	for other in nearby:
		if other==actor or other.dead or not other.visible:
			continue
		var span := actor.global_position.distance_squared_to(other.global_position)
		if span>gap:
			continue
		_watch.from = actor.chest()
		_watch.to = other.chest()
		_watch.collision_mask = 1
		if actor.get_world_3d().direct_space_state.intersect_ray(_watch).is_empty():
			gap = span
			seen = _watch.to+Vector3.UP*.32
	return seen


func _relax(dt: float):
	_focus = move_toward(_focus,.0,dt*12.)
	_cross = move_toward(_cross,.0,dt*11.)
	_side = .0
	_strafe = .0


# Glance over the shoulder at speed. Face the locked rival at a sidestep.
func _track(actor: Actor, facing: float, goal: float, line: Vector3,
		speed: float, locked: bool, dt: float) -> float:
	var launch := actor.dash_cooldown>Actor.DASH_PERIOD-.25
	var moving := locked and not actor.hooked and actor.name==&"Player" and (actor.grounded or launch)
	if not moving or Vector2(line.x,line.z).length_squared()<.35:
		_relax(dt)
		return goal
	var bearing := atan2(-line.x,-line.z)
	var gap := angle_difference(facing,bearing)
	var magnitude := absf(gap)
	var travel := atan2(-actor.velocity.x,-actor.velocity.z)
	# A dodge away from the locked target must still read as an escape.
	var escaping := launch and absf(angle_difference(travel,bearing))>1.12
	if escaping or (_side==0. and magnitude<.88):
		_relax(dt)
		return goal
	# Keep the chosen shoulder near a half turn, where the shorter path can flip.
	if _side==0. or magnitude<2.19:
		_side = signf(gap)
	if magnitude>2.19:
		gap = magnitude*_side
	var wind := smoothstep(.51,1.26,magnitude)
	_focus = move_toward(_focus,wind,dt*9.)
	var stride := smoothstep(.16,1.2,absf(angle_difference(facing,travel)))
	_cross = move_toward(_cross,maxf(stride,wind),dt*7.8)
	_spot = gap
	_height = clampf(atan2(line.y-Actor.CHEST_OFFSET.y,Vector2(line.x,line.z).length()),-.33,.46)
	if launch:
		# Turn the trailing boot into the dash as the capsule catches up.
		_strafe = .0
		var arc := angle_difference(facing,travel)
		if absf(arc)>2.52:
			arc = minf(absf(arc),PI-.01)*_side
		return facing+arc
	_strafe = 1.-smoothstep(2.8,6.1,speed)
	var delta := angle_difference(facing,goal)
	delta += _side*_focus*(.32+.41*smoothstep(1.68,2.56,magnitude))
	delta = lerpf(delta,gap,_strafe)
	return facing+delta


func _advance(actor: Actor, facing: float, dt: float):
	if _focus<=0 and _cross<=0:
		return
	var travel := atan2(-actor.velocity.x,-actor.velocity.z)
	var stride := angle_difference(facing,travel)
	_walk = Vector2(sin(stride),cos(stride))
	_spot = clampf(_spot-turn*dt,-1.34,1.34)


func shoulders(counter: float) -> float:
	var loaded := clampf(.21*counter+.48*_spot,-.65,.65)
	return lerpf(counter,loaded,_focus)


func watch(yaw: float) -> float:
	if is_finite(_ahead):
		return lerpf(yaw,_ahead,.91)
	return lerpf(yaw,_spot,_focus)


func follow_point(previous: Vector3, desired: Vector3, dt: float) -> Vector3:
	var aim := maxf(_focus,ready)
	var seeking := .64*smoothstep(.72,1.34,absf(_spot))*_focus
	previous.y -= turn*dt*aim*(1.-seeking)
	return previous.lerp(desired,1-exp(-(10.+10.*aim)*dt))


func reach(strike: Basis) -> Basis:
	if _focus<=0:
		return strike
	var adjust := Vector3(.86*_height,clampf(.79*_spot,-.79,.79),0)
	return Basis.from_euler(adjust*_focus)*strike


func path(boot: Vector3, side: float) -> Vector3:
	if _cross<=0:
		return boot
	var shuffle := Vector3(.15*side,.107,0.)
	shuffle.x += clampf(_walk.x*boot.z,-.091,.091)
	shuffle.z += _walk.y*boot.z
	shuffle.y += (boot.y-.107)*(.44+.56*maxf(.0,_walk.y))
	return boot.lerp(shuffle,_cross)
