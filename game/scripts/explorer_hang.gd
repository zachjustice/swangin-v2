extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const IK := preload("res://scripts/explorer_ik.gd")
const Pivot := preload("res://scripts/explorer_stance.gd")
const UP := Vector3.UP
const TOE := Vector3(.0,-.079,-.212)

var weight := .0
var pressure := .0
var release := .0
var load := .0
var side := -1.
var normal := Vector3.ZERO
var _recover := .0
var _touch := .0
var _clock := .0
var _next := .0
var _toe := Vector3.INF
var _ankle := Vector3.ZERO
var _boot := Vector3.ZERO
var _query := PhysicsRayQueryParameters3D.new()


func reset():
	weight = .0
	pressure = .0
	release = .0
	load = .0
	normal = Vector3.ZERO
	_touch = .0
	_clock = .0
	_recover = .0
	_next = .0
	_toe = Vector3.INF


func _wall(actor: Actor) -> Vector3:
	for i in actor.get_slide_collision_count():
		var n := actor.get_slide_collision(i).get_normal()
		if absf(n.y)<.68:
			return Vector3(n.x,0,n.z).normalized()
	return Vector3.ZERO


func follow(actor: Actor, facing: float, offset: float, pivot: Pivot, dt: float) -> float:
	var suspended := actor.hooked and not actor.grounded and actor.dash_cooldown<.46
	var slow := suspended and actor.velocity.length_squared()<(53.29 if weight>.0 else 30.25)
	if not slow and weight==.0 and _recover==.0:
		_touch = .0
		return offset
	var wall := _wall(actor) if slow else Vector3.ZERO
	var line := actor.anchor-actor.chest()
	var caught := wall!=Vector3.ZERO and line.y>.12 and actor.rope_length-line.length()<.15
	_touch = move_toward(_touch,.38 if caught else .0,dt)
	var rest := slow and _touch>.06 and (caught or weight>0)
	if weight==.0 and not rest and _recover==.0:
		return offset
	if weight==.0 and rest:
		normal = wall
		side = -1. if UP.cross(normal).dot(line)>=-.64 else 1.
	var rate := 5.7 if rest else (3.2 if slow else 6.4)
	weight = move_toward(weight,1. if rest else .0,dt*rate)
	_recover = .33 if rest else maxf(.0,_recover-dt)
	if weight==.0 and _recover==.0:
		reset()
		return offset
	if caught:
		normal = normal.lerp(wall,1.-exp(-16.*dt)).normalized()
	_clock += dt
	var heading := atan2(normal.x,normal.z)
	var pull := line.normalized()
	var lean := UP.cross(normal).dot(pull)
	var goal := heading-.72*lean
	var unbraced := angle_difference(facing,actor.rotation.y+offset)
	var change := clampf(angle_difference(facing,goal),-8.2*dt,8.2*dt)
	release = smoothstep(.005,.225,_recover) if not actor.hooked and not actor.grounded else .0
	var steer := maxf(smoothstep(.0,.74,weight),smoothstep(.25,.94,release))
	var cap := lerpf(17.,7.6,smoothstep(.0,.16,_recover))
	var step := clampf(lerpf(unbraced,change,steer),-cap*dt,cap*dt)
	var behind := pull.dot(Vector3.BACK.rotated(UP,facing+step))
	load = smoothstep(.08,.65,weight)*(1.-smoothstep(.28,.74,behind))
	pivot.turn = step/dt
	pivot.lag *= 1.-steer
	_footing(actor,facing+step,heading,caught,dt)
	return angle_difference(actor.rotation.y,facing+step)


func _footing(actor: Actor, yaw: float, heading: float, caught: bool, dt: float):
	_next -= dt
	var turn := angle_difference(yaw,heading)
	var can_reach := _touch>.05 and weight>.32 and absf(turn)<.87
	if caught and can_reach and _next<=0 and not _toe.is_finite():
		var across := clampf((.233*side+.633*sin(turn))/cos(turn),-.42,.42)
		var step := UP.cross(normal)*across
		_query.from = actor.global_position+(step+UP*.715)*actor.body_scale
		_query.to = _query.from-normal*.81*actor.body_scale
		_query.collision_mask = actor.collision_mask
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(_query)
		if not hit.is_empty() and absf(hit.normal.y)<.68 and hit.normal.dot(normal)>.57:
			_toe = hit.position+.035*normal*actor.body_scale
		_next = .18
	var planted := false
	if _toe.is_finite():
		var point := (_toe-actor.global_position).rotated(UP,-yaw)/actor.body_scale
		_boot = Vector3(.92,turn,-.12*side)
		_ankle = point-Basis.from_euler(_boot)*TOE
		planted = can_reach and point.y>.42 and point.y<.985
		planted = planted and (actor.hooked or pressure==1.)
		planted = planted and point.x*side>-.075 and point.x*side<.59
		planted = planted and _ankle.distance_to(Vector3(.112*side,.86,.083))<.803
		if not planted:
			_toe = Vector3.INF
			_next = .16
	pressure = move_toward(pressure,1. if planted else .0,dt*7.5)


func foot(s: float) -> Vector3:
	var breath := sin(_clock*3.1+s)
	if s==side:
		var loose := Vector3(.246*s,.416+.034*breath,-.197)
		return loose.lerp(_ankle,pressure)
	return Vector3(.172*s,.172+.029*breath,.072+.083*sin(_clock*3.6))


func boot(s: float) -> Vector3:
	var loose := Vector3(-.48,-s*.24,.06*s)
	return loose.lerp(_boot,pressure) if s==side else loose


func knee(s: float, pole: Vector3) -> Vector3:
	if s!=side:
		return pole
	return pole.lerp(Vector3(.94*s,.55,-.09),pressure*weight)


func _reach(chest: Transform3D, pivot: Vector3, direction: Vector3, axis: Vector3,
		palm: Vector3, braced: bool, alignment: float) -> float:
	var length := .55 if braced else .6
	var spacing := .049 if braced else .058
	for i in 2:
		var s := float(2*i-1)
		var shoulder := Vector3(.165*s,.212+.024*s,0) if braced else Vector3(.23*s,.213+.036*s,-.060)
		var wrist := pivot+axis*spacing*s-IK.handle(axis,s,true,alignment)*(palm*Vector3(s,1,1))
		var start := wrist-chest*shoulder
		var free := sqrt(maxf(.0,.54*.54-start.slide(direction).length_squared()))
		length = minf(length,free-start.dot(direction))
	return maxf(.0,length)


func grip(chest: Transform3D, anchor: Vector3, s: float, palm: Vector3,
		descent: float, physical: bool, swing_weight: float) -> Transform3D:
	var alignment := .0 if physical else swing_weight
	var pivot := chest*Vector3(0,.205,0)
	var toward := pivot.direction_to(anchor)
	var line := toward
	var stack := pivot+line*(.451+.049*s-.013*descent)
	if not physical and weight<1.:
		var start := chest*Vector3(.0,.211,-.05)
		var aim := chest.basis.inverse()*start.direction_to(anchor)
		var reach := chest.basis*Vector3(.05*aim.x,1.,clampf(.31*aim.z-.29,-.51,-.18)).normalized()
		var axis := (start+reach*.55).direction_to(anchor)
		var center := start+reach*_reach(chest,start,reach,axis,palm,false,alignment)
		line = center.direction_to(anchor)
		stack = center+line*.058*s
	if weight>0:
		var rise := smoothstep(.20,.74,toward.y)
		pivot += Vector3(-.173*toward.x,.046+.104*rise,-.127)
		var axis := pivot.direction_to(anchor)
		var center := pivot+axis*_reach(chest,pivot,axis,axis,palm,true,alignment)
		stack = stack.lerp(center+axis*.049*s,weight)
		line = line.lerp(axis,weight).normalized()
	var cuff := IK.handle(line,s,not physical or weight==1.,alignment)
	if physical and weight>0 and weight<1.:
		cuff = cuff.slerp(IK.handle(line,s,true),weight)
	return Transform3D(cuff,stack-cuff*(palm*Vector3(s,1,1)))
