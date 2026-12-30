extends RefCounted

const UP := Vector3.UP
const SOLE := .107
var incline := Vector3.ZERO
var slope := [Vector3.ZERO,Vector3.ZERO]
var effort := .0
var _weight := .0
var _contact := [0.,0.]
var _bank := Vector3.ZERO
var _ray := PhysicsRayQueryParameters3D.new()


func reset():
	_bank = Vector3.ZERO
	_contact.fill(.0)
	slope.fill(Vector3.ZERO)


func follow(actor: CharacterBody3D, frame: Basis, settled: float, dt: float):
	var down := Vector3.ZERO
	if actor.is_on_floor():
		down = actor.get_floor_normal().slide(UP)
		down *= settled*smoothstep(.06,.31,down.length())
	_bank = _bank.lerp(down,1.-exp(-17.*dt))
	incline = frame.inverse()*_bank
	effort = smoothstep(.08,.69,incline.length())
	_weight = smoothstep(.10,.49,incline.length())


func place(i: int, ankle: Vector3, rig: Node3D, grounded: bool, dt: float, snap: bool, plant := .0) -> Vector3:
	var stance := 1.-_weight*lerpf(.145,.25,smoothstep(.39,.57,absf(incline.x)))
	ankle.x *= stance
	ankle.z *= stance
	ankle -= incline*.194
	var sample := Vector3.ZERO
	_contact[i] = maxf(_weight,plant)
	if grounded:
		var at := rig.to_global(Vector3(ankle.x,0,ankle.z))
		sample = _sample(rig,at,plant)
	slope[i] = sample if snap else slope[i].lerp(sample,1.-(1.-plant)*exp(-18.*dt))
	ankle.y += slope[i].y
	return ankle


func _sample(rig, at: Vector3, plant: float) -> Vector3:
	_ray.collision_mask = 1
	var size: float = rig.actor.body_scale
	_ray.from = at+UP*.34*size
	_ray.to = at-UP*(.33+maxf(plant,_bank.length())*.49)*size
	var hit: Dictionary = rig.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit and _bank.length_squared()>.014 and hit.collider.has_meta(&"bark"):
		var wood: TriangleMesh = hit.collider.get_meta(&"bark")
		var origin: Vector3 = hit.collider.global_position
		var skin := wood.intersect_segment(_ray.from-origin,_ray.to-origin)
		if skin and skin.normal.y>.52:
			hit = skin
			hit.position += origin
	if not hit:
		return Vector3(-.29,-.092,0.)*_weight
	if hit.normal.y<.515:
		return Vector3.ZERO
	var n: Vector3 = rig.pose_basis().inverse()*hit.normal
	var height: float = (hit.position.y-at.y)/size
	var step := Vector3(n.z,height,-n.x).limit_length(.48)
	var tilt := Vector2(n.z,-n.x).limit_length(.666+.11*plant)
	var pressure := maxf(_weight,plant)
	height += (SOLE/n.y-SOLE-.002)*pressure
	return step.lerp(Vector3(tilt.x,height,tilt.y),pressure)


func orient(i: int, angles: Vector3) -> Basis:
	var s: Vector3 = slope[i]
	var pressure: float = _contact[i]
	var boot := Basis.from_euler(angles+Vector3(s.x,0,s.z)*(1.-pressure))
	if pressure==.0:
		return boot
	var normal := Vector3(-s.z,sqrt(1.-s.x*s.x-s.z*s.z),s.x)
	return Basis(Quaternion.IDENTITY.slerp(Quaternion(UP,normal),pressure))*boot
