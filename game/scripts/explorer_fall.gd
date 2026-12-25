extends Node3D
## Inherit live poses and velocities. Apply only ragdoll rotations to prevent stretching.

const Actor := preload("res://scripts/actor.gd")
const SIDES := ["L", "R"]
var bodies := {}
var offsets := {}
var _pose := {}
var _previous := {}
var _offset_rotation := {}
var _ground := PhysicsMaterial.new()
var _spin := Vector3.ZERO
var _impulse := Vector3.ZERO
var _pivot := Vector3.ZERO
var _dt := 0.0
var _age := 0.0
var _roll_side := 1.
var _joints: Array[Joint] = []

class Joint:
	var a: RigidBody3D
	var b: RigidBody3D
	var arrival: Basis
	var neutral: Basis
	var arc: float
	var flexion: bool
	var relaxed: float
	var softness := .11


func release(frame: Transform3D, ids: Dictionary, pose: Array[Transform3D],
		previous: Array[Transform3D], impulse: Vector3, dt: float, visible_pose: Array[Transform3D]):
	top_level = true
	global_transform = Transform3D.IDENTITY
	_ground.bounce = .29
	_ground.friction = .48
	_dt = dt
	for key: StringName in ids:
		_pose[key] = frame*pose[ids[key]]
		_previous[key] = frame*previous[ids[key]]
	# Start the tumble in the last visible pose without applying its
	# extra shoulder clearance or leg drive to the simulated velocities.
	for key in [&"Head",&"ArmL",&"ArmR",&"ElbowL",&"ElbowR",
			&"ThighL",&"ThighR",&"KneeL",&"KneeR",&"BootL",&"BootR"]:
		var i: int = ids[key]
		if pose[i].basis!=visible_pose[i].basis:
			_offset_rotation[key] = pose[i].basis.inverse()*visible_pose[i].basis
	for s: String in SIDES:
		var elbow := "Elbow"+s
		var hand := "Hand"+s
		_pose[hand] = _pose[elbow]*(visible_pose[ids[elbow]].affine_inverse()*visible_pose[ids[hand]])
	_impulse = impulse
	_pivot = _pose.Hip.origin
	var flat := Vector3(impulse.x,0.,impulse.z)
	var aim := flat.normalized() if flat.length_squared()>.25 else -frame.basis.z
	var roll := signf(aim.dot(frame.basis.x)+.001)
	_roll_side = roll
	var omega := 4.18+minf(4.4,flat.length()*.217)
	_spin = Vector3.UP.cross(aim)*omega+aim*(roll*2.48)+Vector3.UP*1.73

	_capsule("Hip",Vector3(0,.016,0),.276,.136,3.1)
	_capsule("Waist",Vector3(0,.178,0),.418,.13,3.9)
	var pack_shape := BoxShape3D.new()
	pack_shape.size = Vector3(.25,.292,.16)
	_shape(bodies.Waist,pack_shape,Vector3(0,-.009,.186))
	_capsule("Head",Vector3(0,.105,-.008),.241,.106,1.45)
	_cone("Hip","Waist",.47,.47)
	_cone("Waist","Head",.57,.53)
	for s in SIDES:
		_capsule("Arm"+s,Vector3(0,-.149,0),.335,.064,.58)
		_capsule("Elbow"+s,Vector3(0,-.192,0),.417,.045,.48)
		_capsule("Thigh"+s,Vector3(0,-.213,0),.459,.086,1.29)
		_capsule("Knee"+s,Vector3(0,-.21,0),.444,.068,.84)
		var shoe := BoxShape3D.new()
		shoe.size = Vector3(.136,.182,.281)
		_segment("Boot"+s,Vector3(0,-.009,-.067),shoe,.52)
		_cone("Waist","Arm"+s,1.25,.76)
		_hinge("Arm"+s,"Elbow"+s,.01,2.40)
		_cone("Hip","Thigh"+s,.82,.38)
		_hinge("Thigh"+s,"Knee"+s,-2.21,-.018)
		_cone("Knee"+s,"Boot"+s,.37,.32)


func _capsule(key: StringName, center: Vector3, height: float, radius: float, mass: float):
	var shape := CapsuleShape3D.new()
	shape.height = height
	shape.radius = radius
	_segment(key,center,shape,mass)


func _shape(body: RigidBody3D, shape: Shape3D, at: Vector3):
	var hitbox := CollisionShape3D.new()
	hitbox.shape = shape
	hitbox.position = at
	body.add_child(hitbox)


func _segment(key: StringName, center: Vector3, shape: Shape3D, mass: float):
	var body := RigidBody3D.new()
	body.name = key
	body.mass = mass
	body.collision_layer = 0
	body.collision_mask = 1
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	body.gravity_scale = Actor.GRAVITY / gravity
	body.angular_damp = .85
	body.inertia = Vector3.ONE*(mass*.032)
	body.linear_damp = .022
	body.continuous_cd = true
	body.physics_material_override = _ground
	_shape(body,shape,Vector3.ZERO)
	var now: Transform3D = _pose[key]
	var last: Transform3D = _previous[key]
	body.transform = now.translated_local(center)
	var carried := ((now*center-last*center)/_dt).limit_length(5.2)
	var rotation := (now.basis*last.basis.inverse()).get_rotation_quaternion()
	if rotation.w<0:
		rotation = -rotation
	var omega := rotation.get_axis()*(rotation.get_angle()/_dt)
	body.linear_velocity = _impulse+_spin.cross(body.position-_pivot)+.56*carried
	body.angular_velocity = _spin+.42*omega.limit_length(12)
	add_child(body)
	bodies[key] = body
	offsets[key] = center


func _connect(joint: Joint3D, a: StringName, b: StringName):
	add_child(joint)
	joint.node_a = joint.get_path_to(bodies[a])
	joint.node_b = joint.get_path_to(bodies[b])


func _cone(a: StringName, b: StringName, swing: float, twist: float):
	var joint := PinJoint3D.new()
	var frame: Transform3D = _pose[b]
	joint.transform = frame
	joint.set_param(PinJoint3D.PARAM_BIAS,.21)
	joint.set_param(PinJoint3D.PARAM_DAMPING,.76)
	_connect(joint,a,b)
	var link := Joint.new()
	link.a = bodies[a]
	link.b = bodies[b]
	link.arrival = initial(a,b)
	link.neutral = link.arrival
	link.arc = swing
	link.flexion = twist<0
	var side := 1. if String(b).ends_with("R") else -1.
	var near := side*_roll_side
	if link.flexion:
		# On a glancing hit, fold the near leg and opposite forearm. Let the other
		# limbs follow through.
		link.relaxed = (.92+.52*near) if swing>0 else (.89-.67*near)
	elif a==&"Hip" and b!=&"Waist":
		# Close the leap into a fall, leading with one knee and rolling the opposite hip.
		link.neutral = Basis.from_euler(Vector3(.36-.45*near,-.11*side,.17*side))
		link.softness = .27
	elif a==&"Waist" and b!=&"Head":
		link.neutral = Basis.from_euler(Vector3(.14+.51*near,-.14*side,(.83-.25*near)*side))
		link.softness = .21
	_joints.append(link)


func _hinge(a: StringName, b: StringName, minimum: float, maximum: float):
	_cone(a,b,minimum if minimum<0 else maximum,-1.)


# Pins hold segments together. Limit motor torque and soften the spring within range.
func _damp(link: Joint):
	var a := link.a
	var b := link.b
	var rel := (a.global_basis.inverse()*b.global_basis).orthonormalized()
	var goal: Basis
	if link.flexion:
		var d := signf(link.arc)
		var flex := wrapf(d*atan2(rel.y.z,rel.y.y),-1.6,TAU-1.6)
		var x := lerpf(clampf(flex,.045,absf(link.arc)),link.relaxed,
				.49-.34*smoothstep(.29,.71,_age))
		goal = Basis(Vector3.RIGHT,d*x)
	else:
		var rest := link.arrival.slerp(link.neutral,smoothstep(.038,.275,_age))
		var rotation := (rel*rest.inverse()).get_rotation_quaternion()
		if rotation.w<0:
			rotation = -rotation
		var angle := rotation.get_angle()
		var axis := Vector3(rotation.x,rotation.y,rotation.z).normalized()
		var spring := link.softness*(1.-.51*smoothstep(.5,1.2,_age))
		goal = Basis(axis,minf(angle*(1.-spring),link.arc))*rest if axis.length_squared()>.99 else rel
	var q := (goal*rel.inverse()).get_rotation_quaternion()
	if q.w<0:
		q = -q
	var desired := a.global_basis*q.get_axis()*q.get_angle()*27.
	var delta := (desired-(b.angular_velocity-a.angular_velocity)).limit_length(27.)*.72
	a.angular_velocity -= delta*(b.mass/(a.mass+b.mass))
	b.angular_velocity += delta*(a.mass/(a.mass+b.mass))


func sync(actor: Actor):
	_age += _dt
	for link in _joints:
		_damp(link)
	var pelvis: RigidBody3D = bodies.Hip
	actor.global_position = pelvis.global_transform*(-offsets.Hip)-Vector3.UP*.953
	actor.velocity = pelvis.linear_velocity
	actor.ragdoll_active = true


func orientation(key: StringName) -> Basis:
	var body: RigidBody3D = bodies[key]
	var result := body.global_basis.orthonormalized()
	if _age<.22 and _offset_rotation.has(key):
		var offset: Basis = _offset_rotation[key]
		result *= offset.slerp(Basis.IDENTITY,smoothstep(.016,.22,_age))
	return result


func initial(a: StringName, b: StringName) -> Basis:
	return _pose[a].basis.inverse()*_pose[b].basis


func spin() -> Vector3:
	return bodies.Waist.angular_velocity
