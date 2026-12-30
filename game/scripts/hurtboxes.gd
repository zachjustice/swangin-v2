extends RefCounted

const NAMES := ["head","torso","torso","arm","arm","arm","arm","leg","leg","leg","leg","leg","leg"]
const RADII := [.177,.188,.154,.082,.082,.079,.079,.106,.106,.083,.083,.089,.089]
const BONES := [&"Head",&"Waist",&"Hip",&"ArmL",&"ArmR",&"ElbowL",&"ElbowR",&"ThighL",&"ThighR",&"KneeL",&"KneeR",&"BootL",&"BootR"]
var starts := PackedVector3Array()
var ends := PackedVector3Array()
var zone := ""
var side := 1.
var center := Vector3.ZERO
var _right := Vector3.RIGHT


func _init():
	starts.resize(NAMES.size())
	ends.resize(NAMES.size())


func sample(rig, chest: Vector3):
	center = chest
	if not rig:
		_right = Vector3.RIGHT
		starts[0] = chest+Vector3.UP*.62
		ends[0] = starts[0]
		starts[1] = chest+Vector3.DOWN*.11
		ends[1] = chest+Vector3.UP*.37
		for i in range(2,NAMES.size()):
			starts[i] = chest
			ends[i] = chest
		return
	var root: Transform3D = rig.global_transform
	_right = root.basis.x.normalized()
	for i in BONES.size():
		var bone: Transform3D = root*rig._frames[rig._bones[BONES[i]]]
		starts[i] = bone.origin
		match i:
			0:
				starts[i] = bone*Vector3(0,.084,-.022)
				ends[i] = bone*Vector3(0,.176,-.023)
			1: ends[i] = bone*Vector3(0,.298,0)
			2: ends[i] = bone*Vector3(0,.092,0)
			5,6:
				var hand: Transform3D = root*rig._frames[rig._bones[&"HandL" if i==5 else &"HandR"]]
				ends[i] = hand*Vector3(0,-.078,0)
			11,12: ends[i] = bone*Vector3(0,-.036,-.152)
	for i in [3,4,7,8,9,10]:
		ends[i] = starts[i+2]


static func sphere(ray: Vector3, offset: Vector3, radius: float) -> float:
	var c := offset.length_squared()-radius*radius
	if c<=.0:
		return .0
	var b := offset.dot(ray)
	var d := b*b-c
	return -b-sqrt(d) if d>=.0 and b<.0 else INF


static func capsule(origin: Vector3, ray: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var axis := b-a
	var length := axis.length()
	var rel := origin-a
	if length<.00001:
		return sphere(ray,rel,r)
	axis /= length
	var x := axis.dot(rel)
	var y := axis.dot(ray)
	var o := rel-axis*x
	var d := ray-axis*y
	var aa := d.length_squared()
	var bb := o.dot(d)
	var cc := o.length_squared()-r*r
	if cc<=.0 and x>=.0 and x<=length:
		return .0
	var disc := bb*bb-aa*cc
	if aa>.0000001 and disc>=.0:
		var t := (-bb-sqrt(disc))/aa
		var axial := x+t*y
		if t>=.0 and axial>=.0 and axial<=length:
			return t
	return minf(sphere(ray,rel,r),sphere(ray,origin-b,r))


func trace(origin: Vector3, ray: Vector3, limit: float, padding := .0) -> float:
	var delta := center-origin
	if (delta-ray*clampf(delta.dot(ray),.0,limit)).length_squared()>4.:
		return INF
	var nearest := limit
	zone = ""
	for i in NAMES.size():
		var t := capsule(origin,ray,starts[i],ends[i],RADII[i]+padding)
		if t<nearest:
			nearest = t
			zone = NAMES[i]
			if i<3:
				var point := origin+ray*t
				var axis := Geometry3D.get_closest_point_to_segment(point,starts[i],ends[i])
				var across := (point-axis).dot(_right)
				if absf(across)<.016:
					across = -ray.dot(_right)
				side = -1. if across<.0 else 1.
			else:
				side = -1. if i%2 else 1.
	return nearest if zone!="" else INF
