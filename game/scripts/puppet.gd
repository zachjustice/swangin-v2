extends Node3D
## Active ragdoll with angular velocity, limits and a spring per joint. The controller
## drives the hip.

const PELVIS := Vector3(0, 0.47, 0)
const Tumble := preload("res://scripts/tumble.gd")
var actor
var greeting := false
var parts := {}
var rest := {}
var omega := {}
var angle := {}
var previous_velocity := Vector3.ZERO
var previous_basis := Basis.IDENTITY
var phase := 0.0
var age := 0.0
var squash := 0.0
var squash_v := 0.0
var fallen: Tumble
var model: Node3D
var hand: Vector3
var tips: Array[Vector3] = []


func setup(subject, scene: PackedScene):
	actor = subject
	model = scene.instantiate()
	add_child(model)
	for key in ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR", "EarL", "EarR"]:
		var part = model.find_child(key, true, false)
		assert(part != null, "Runner missing pivot " + key)
		parts[key] = part
		rest[key] = part.transform
		omega[key] = Vector3.ZERO
		angle[key] = Vector3.ZERO
	var paints := {}
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat = mesh.get_active_material(i)
			if mat and mat.resource_name.begins_with("Suit"):
				if not paints.has(mat):
					paints[mat] = mat.duplicate()
					paints[mat].albedo_color = actor.tint
				mesh.set_surface_override_material(i, paints[mat])
	previous_basis = actor.global_basis
	hand = actor.chest()


func drive(
	key: String, goal: Vector3, inertia: Vector3, frequency: float, dt: float, limit: float
) -> Basis:
	var a: Vector3 = angle[key]
	var w: Vector3 = omega[key]
	# Implicitly damped angular spring, with inertial torque from the parent.
	var f := frequency * dt
	w += (goal - a) * frequency * f + inertia * dt
	w /= 1.0 + 1.24 * f + f * f
	a += w * dt
	for i in 3:
		if absf(a[i]) > limit:
			a[i] = clampf(a[i], -limit, limit)
			w[i] *= -0.26
	angle[key] = a
	omega[key] = w
	return Basis.from_euler(a)


func _physics_process(dt):
	age += dt
	var v: Vector3 = actor.velocity
	var local: Basis = actor.global_basis.inverse()
	var diff: Vector3 = (local * (v - previous_velocity) / dt).limit_length(250)
	var turn := clampf(
		previous_basis.z.signed_angle_to(actor.global_basis.z, Vector3.UP) / dt, -9, 9
	)
	var speed := Vector2(v.x, v.z).length()
	if speed > 0.1 or v.y > 1.0 or actor.dead:
		greeting = false
	var run := clampf(speed / 7.0, 0, 1) if actor.grounded else 0.0
	phase += (6 + minf(speed, 13) * 1.27) * dt
	var stride := sin(phase) * run
	if actor.dead:
		if not fallen:
			fallen = Tumble.new()
			add_child(fallen)
			fallen.release(parts, v)
			actor.ragdoll_active = true
		fallen.update_pose(actor, parts)
		return
	if fallen:
		fallen.queue_free()
		fallen = null
		actor.ragdoll_active = false
		for key in omega:
			omega[key] = Vector3.ZERO
			angle[key] = Vector3.ZERO
		squash_v = -2.5
		diff = Vector3.ZERO
		previous_velocity = Vector3.ZERO
		turn = 0
	if actor.grounded and previous_velocity.y < -3:
		squash_v = -minf(4.2, absf(previous_velocity.y) * 0.22)
	squash_v += (-squash * 360 - squash_v * 19) * dt
	squash = clampf(squash + squash_v * dt, -0.16, 0.1)
	var tap := sin(age * 3) * 0.014
	var lift := absf(stride) * 0.095 + tap + squash * 0.4
	var stretch := Vector3(1 - squash * 0.45, 1 + squash, 1 - squash * 0.45)
	model.transform = Transform3D(Basis.from_scale(stretch), Vector3.UP * lift)
	var air: bool = not actor.grounded
	var tow := Vector3.ZERO
	if actor.hooked:
		tow = local * actor.chest().direction_to(actor.anchor)
	var load := Vector3(-diff.z, -turn * 3, diff.x)
	var lean := Vector3(
		-0.19 * run + tow.z * 0.24, stride * 0.12, -turn * 0.037 - stride * 0.072 - tow.x * 0.25
	)
	if air:
		lean.x -= 0.36 * smoothstep(6, 25, speed)
		lean.z += clampf(turn * -0.019, -0.16, 0.16)
	var trunk := drive("Body", lean, load * 0.68, 16, dt, 0.62)
	var trunk_pose := Transform3D(trunk, PELVIS - trunk * PELVIS)
	parts.Body.transform = trunk_pose * rest.Body
	var nod := drive(
		"Head", -lean * 0.55 + Vector3(tap, -turn * 0.05, 0), load * 0.42, 13, dt, 0.56
	)
	parts.Head.transform = trunk_pose * rest.Head * Transform3D(nod, Vector3.ZERO)
	tips.clear()
	for side in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		var swing: float = side * stride
		var ear := "Ear" + suffix
		var flap := drive(
			ear,
			Vector3(-minf(0.68, speed * 0.036) + tap * 4, 0, side * tap * 2),
			Vector3(-diff.y, turn, diff.x) * 0.68,
			12,
			dt,
			0.78
		)
		parts[ear].transform = rest[ear] * Transform3D(flap, Vector3.ZERO)
		var arm := "Arm" + suffix
		var goal := Vector3(-swing * 0.9, 0, side * (0.05 + tap * 2 + run * 0.15))
		if air:
			goal = Vector3(
				-0.35 + sin(age * 6 + side) * 0.27,
				0,
				side * (0.76 - clampf(v.y * 0.04, -0.52, 0.5))
			)
		var reaching: bool = actor.hooked and side == 1 and not actor.dead
		if reaching:
			var toward := trunk.inverse() * tow
			goal = Vector3(atan2(-toward.z, -toward.y), 0, asin(clampf(toward.x, -0.9, 0.9)) - 0.4)
			goal.z = maxf(goal.z, lerpf(-0.21, 0.31, smoothstep(-0.1, 0.85, toward.y)))
			goal.x = angle[arm].x + wrapf(goal.x - angle[arm].x, -PI, PI)
		if greeting and side == 1 and age < 2.15:
			goal = (
				Vector3(0.65, 0, 1.31 + sin(age * 10.5) * 0.28)
				* smoothstep(0.0, 0.35, age)
				* (1 - smoothstep(1.7, 2.15, age))
			)
		var torque := Vector3(diff.z, -turn, -diff.x) * 0.85
		var arm_basis := drive(
			arm, goal, torque, 26 if reaching else 16, dt, TAU if reaching else 2.35
		)
		parts[arm].transform = trunk_pose * rest[arm] * Transform3D(arm_basis, Vector3.ZERO)
		deflect(arm, Vector3(0.235 * side, -0.46, -0.06), 0.15)
		var wrist: Vector3 = parts[arm].to_global(Vector3(0.235 * side, -0.46, -0.06))
		if side == 1:
			hand = wrist
		tips.append(wrist)
		var leg := "Leg" + suffix
		goal = Vector3(swing * 0.94, 0, side * 0.025)
		if air:
			goal = Vector3(side * 0.48 - minf(speed * 0.03, 0.62), 0, side * 0.16)
		var leg_basis := drive(leg, goal, torque * 0.59, 23 if not air else 10, dt, 1.55)
		parts[leg].transform = rest[leg] * Transform3D(leg_basis, Vector3.ZERO)
		if air:
			deflect(leg, Vector3(0, -0.32, -0.07), 0.12)
		tips.append(parts[leg].to_global(Vector3(0, -0.32, 0)))
	previous_velocity = v
	previous_basis = actor.global_basis


# Apply impacts to joint velocities. The capsule carries the mass so hands and feet cannot snag.
func deflect(key: String, tip: Vector3, radius: float):
	var pivot: Node3D = parts[key]
	var arm: Vector3 = pivot.global_basis * tip
	var ray := PhysicsRayQueryParameters3D.create(
		pivot.global_position, pivot.global_position + arm + arm.normalized() * radius, 1
	)
	var contact := get_world_3d().direct_space_state.intersect_ray(ray)
	if contact.is_empty():
		return
	var normal: Vector3 = contact.normal
	var penetration: float = radius - (pivot.global_position + arm - contact.position).dot(normal)
	if penetration > 0:
		var torque: Vector3 = model.global_basis.inverse() * arm.cross(normal)
		omega[key] = (omega[key] + torque * minf(penetration * 90, 18)).limit_length(16)
