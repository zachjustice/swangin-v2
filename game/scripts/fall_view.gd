extends RefCounted

const OFFSETS := [.0,.48,-.48,.96,-.96,1.52,-1.52,2.06,-2.06,2.59,-2.59,PI]
const UP := Vector3.UP
var _ray := PhysicsRayQueryParameters3D.new()
var _guard: PhysicsShapeQueryParameters3D
var _radius := .0
var _orbit := .0
var _speed := .0
var _rise := .0
var _height := .0


func reset(guard: PhysicsShapeQueryParameters3D):
	_guard = guard
	_ray.collision_mask = guard.collision_mask
	_ray.exclude = guard.exclude
	_radius = (guard.shape as SphereShape3D).radius
	_orbit = .0
	_speed = .0
	_height = .0
	_rise = .0


func follow(space: PhysicsDirectSpaceState3D,eye: Vector3,goal: Vector3,body: Vector3,
		velocity: Vector3,dt: float) -> Vector3:
	if not _guard:
		return eye
	var speed := velocity.limit_length(23.)
	var drift := speed*.37
	var future := body+drift*_room(space,body,drift)
	var face := Vector3.ZERO
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(body,body+speed*.53,1))
	if hit:
		var normal: Vector3 = hit.normal
		if normal.y>.41:
			_rise = 3.6
		elif normal.y>-.94:
			face = normal.slide(UP).normalized()
	_height = move_toward(_height,_rise,dt*11.)
	var arm := goal+UP*_height-body
	var drop := maxf(.0,arm.y-6.7)
	arm.y -= drop*drop/(drop+3.7)
	var excess := maxf(.0,arm.length()-6.5)
	arm = arm.limit_length(6.5+2.4*excess/(excess+2.4))
	var offset := _angle(space,eye,body,future,arm,drift.slide(UP),face)
	var turn := clampf(angle_difference(_orbit,offset)*13.,-3.53,3.53)
	_speed = move_toward(_speed,turn,dt*55.)
	_orbit = wrapf(_orbit+_speed*dt,-PI,PI)
	var path := body+arm.rotated(UP,_orbit)-eye
	var rate := clampf(velocity.length()+2.,28.,43.)
	return _slide(space,eye,path.limit_length(rate*dt))


func _angle(space: PhysicsDirectSpaceState3D,eye: Vector3,body: Vector3,future: Vector3,
		arm: Vector3,travel: Vector3,face: Vector3) -> float:
	var course := arm.slide(UP).signed_angle_to(travel,UP)
	var reversal := .30*smoothstep(1.,4.,travel.length())
	var choice := .0
	var best := INF
	for offset:float in OFFSETS:
		var cost := absf(offset)*.71+absf(angle_difference(_orbit,offset))*.81
		if offset*course<.0:
			cost += reversal
		var beam := arm.rotated(UP,offset)
		if face!=Vector3.ZERO:
			cost += maxf(.0,.34-beam.normalized().dot(face))*5.
		if cost>=best:
			continue
		cost += _obstruction(space,eye,body,future,beam)
		if cost<best:
			var edge := beam.cross(UP).normalized()*.42
			var left := _room(space,body+beam,edge-beam)
			var right := _room(space,body+beam,-edge-beam)
			if minf(left,right)<1.-.63/maxf(.02,beam.length()):
				cost += 1.13
		if cost<best:
			best = cost
			choice = offset
			if cost==.0:
				break
	return choice


func _obstruction(space: PhysicsDirectSpaceState3D,eye: Vector3,body: Vector3,
		future: Vector3,arm: Vector3) -> float:
	var step := _room(space,eye,body+arm-eye)
	var sight := minf(_room(space,body,arm),_room(space,body+arm,-arm))
	var path := _room(space,eye,future+arm-eye)
	var ahead := minf(_room(space,future,arm),_room(space,future+arm,-arm))
	var cost := .0
	if step<1.:
		cost += 1.3+(1.-step)*10.
	if sight<1.:
		cost += 4.+(1.-sight)*8.
	for i in range(1,6):
		var near := body.lerp(future,i/6.)
		var soon := minf(_room(space,near,arm),_room(space,near+arm,-arm))
		if soon<1.:
			cost += 3.5+(1.-soon)*6.
	if path<1.:
		cost += 2.+(1.-path)*4.
	if ahead<1.:
		cost += 3.+(1.-ahead)*5.
	return cost


func _room(space: PhysicsDirectSpaceState3D,origin: Vector3,arm: Vector3) -> float:
	var length := arm.length()
	if length<.001:
		return 1.
	_ray.from = origin
	_ray.to = origin+arm
	var hit := space.intersect_ray(_ray)
	return maxf(.0,(origin.distance_to(hit.position)-_radius)/length) if hit else 1.


func _slide(space: PhysicsDirectSpaceState3D,at: Vector3,motion: Vector3) -> Vector3:
	for i in 2:
		_guard.transform = Transform3D(Basis.IDENTITY,at)
		_guard.motion = motion
		var safe := space.cast_motion(_guard)[0]
		if safe>=1.:
			return at+motion
		at += motion*maxf(.0,safe-.044)
		_guard.transform.origin += motion*safe+motion.normalized()*.025
		_guard.motion = Vector3.ZERO
		var contact := space.get_rest_info(_guard)
		if not contact:
			break
		motion = (motion*(1.-safe)).slide(contact.normal)
	return at
