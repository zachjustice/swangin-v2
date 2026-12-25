extends Node3D
## On KO, six world-space bodies inherit the puppet’s joint origins and rest transforms.
const CENTERS := {
	"Body": Vector3(0, 0.27, 0),
	"Head": Vector3(0, 0.34, 0),
	"ArmL": Vector3(-0.14, -0.26, -0.03),
	"ArmR": Vector3(0.14, -0.26, -0.03),
	"LegL": Vector3(0, -0.20, -0.03),
	"LegR": Vector3(0, -0.20, -0.03),
}
const RADII := [0.36, 0.45, 0.155, 0.155, 0.17, 0.17]
const MASSES := [3.0, 1.6, 0.4, 0.4, 0.53, 0.53]

var bodies := {}


func release(parts: Dictionary, impulse: Vector3):
	top_level = true
	global_transform = Transform3D.IDENTITY
	var pivot: Vector3 = parts.Body.global_position
	var spin: Vector3 = parts.Body.global_basis * Vector3(-5.7, 2.4, 3.5)
	for key in CENTERS:
		var index := bodies.size()
		var frame: Transform3D = parts[key].global_transform.orthonormalized()
		var body := RigidBody3D.new()
		body.name = key
		body.collision_layer = 0
		body.collision_mask = 1
		body.mass = MASSES[index]
		body.gravity_scale = 21.0 / 9.8
		body.angular_damp = 0.58
		body.continuous_cd = true
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.34
		var hitbox := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.height = [0.78, 0.90, 0.66, 0.66, 0.52, 0.52][index]
		shape.radius = RADII[index]
		hitbox.shape = shape
		if index == 2 or index == 3:
			hitbox.rotation.z = signf(CENTERS[key].x) * 0.45
		body.add_child(hitbox)
		body.transform = frame.translated_local(CENTERS[key])
		body.linear_velocity = impulse + spin.cross(body.position - pivot)
		body.angular_velocity = spin
		add_child(body)
		bodies[key] = body
		if index == 0:
			continue
		var joint := ConeTwistJoint3D.new()
		joint.transform = Transform3D(frame.basis * Basis(Vector3.FORWARD, PI / 2), frame.origin)
		joint.swing_span = 0.43 if index == 1 else 1.1
		joint.twist_span = 0.46
		add_child(joint)
		joint.node_a = joint.get_path_to(bodies.Body)
		joint.node_b = joint.get_path_to(body)


func update_pose(actor, parts: Dictionary):
	actor.global_position = bodies.Body.global_position - Vector3.UP * 0.74
	actor.velocity = bodies.Body.linear_velocity
	for key in CENTERS:
		parts[key].global_transform = bodies[key].global_transform.translated_local(-CENTERS[key])
