extends CharacterBody3D
## Center-of-mass controller for a runner. The visual joints ride this capsule.

const GRAVITY := 21.0
const JUMP_SPEED := 10.5
const MAX_ROPE := 52.0
const MIN_ROPE := 1.15
const REEL_SPEED := 12.0
const SPEED_LIMIT := 42.0
const DASH_PERIOD := 0.85
const DEATH_TIME := 1.65
const PROTECT_TIME := 1.5
const CHEST_OFFSET := Vector3.UP * 1.02

var tint: Color
var protection := 0.0
var dash_cooldown := 0.0
var dead := false
var death_left := 0.0
var grounded := false
var ragdoll_active := false
var hooked := false
var anchor := Vector3.ZERO
var rope_length := 0.0
var run_speed := 12.0

var _coyote_time := 0.0
var _jump_buffer := 0.0
var _take_up := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.13
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.85
	capsule.radius = 0.49
	var hitbox := CollisionShape3D.new()
	hitbox.shape = capsule
	hitbox.position.y = capsule.height * 0.5
	add_child(hitbox)


func spawn(at: Vector3) -> void:
	global_position = at + Vector3.UP * 0.03
	rotation.y = atan2(at.x, at.z)
	velocity = Vector3.ZERO
	dead = false
	death_left = 0.0
	dash_cooldown = 0.0
	protection = PROTECT_TIME
	grounded = false
	hooked = false
	_coyote_time = 0.10
	_jump_buffer = 0.0
	reset_physics_interpolation()


func chest() -> Vector3:
	return global_position + CHEST_OFFSET


class Launch:
	var velocity: Vector3
	var rope_length: float
	var take_up: float
	var lifted: bool
	var pending_pull := 0.0


# Compute the line and impulse before the climber applies any extra pull.
func _launch(offset: Vector3, incoming: Vector3) -> Launch:
	var line := Launch.new()
	line.rope_length = clampf(offset.length(), MIN_ROPE, MAX_ROPE)
	line.take_up = maxf(line.rope_length * 0.48, 2.0)
	# Give a stationary runner lift without slowing a moving one.
	var pull := offset.normalized()
	line.velocity = incoming + pull * clampf(12.5 - incoming.dot(pull), 0.0, 11.5)
	line.lifted = grounded and pull.y > -0.2
	if line.lifted:
		line.velocity.y = maxf(line.velocity.y, 10.0)
	return line


func _attach(point: Vector3, line: Launch) -> void:
	anchor = point
	hooked = true
	rope_length = line.rope_length
	_take_up = line.take_up
	velocity = line.velocity
	if line.lifted:
		_coyote_time = 0.0


func launch_hook(point: Vector3) -> void:
	if not dead:
		_attach(point, _launch(point - chest(), velocity))


func reel(meters: float) -> void:
	if hooked and meters != 0.0:
		_take_up = 0.0
		rope_length = clampf(rope_length + meters, MIN_ROPE, MAX_ROPE)


func tumble(impulse: Vector3) -> void:
	velocity = impulse
	dead = true
	death_left = DEATH_TIME
	hooked = false


func step(delta: float, wish: Vector3, jump: bool, dash: Vector3, wind: float) -> void:
	if dead:
		death_left -= delta
		if ragdoll_active:
			return
		velocity.y -= GRAVITY * delta
		var hit := move_and_collide(velocity * delta)
		if hit:
			velocity = velocity.bounce(hit.get_normal()) * 0.62
		return

	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	protection = maxf(0.0, protection - delta)
	_coyote_time = maxf(0.0, _coyote_time - delta)
	_jump_buffer = 0.13 if jump else maxf(0.0, _jump_buffer - delta)
	if _jump_buffer > 0.0 and _coyote_time > 0.0:
		_jump_from_ground()
	if dash != Vector3.ZERO and dash_cooldown == 0.0:
		velocity += dash * clampf(2.0 * run_speed - velocity.dot(dash), 6.0, 32.0)
		if dash.y >= -0.03:
			velocity.y = maxf(velocity.y, 3.8)
		dash_cooldown = DASH_PERIOD
		_coyote_time = 0.0

	if grounded and velocity.y <= 0.0 and not hooked:
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		var braking := 32.0 if horizontal.length() > run_speed else 54.0
		horizontal = horizontal.move_toward(wish * run_speed, braking * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
		velocity.y -= GRAVITY * delta
		velocity = velocity.limit_length(SPEED_LIMIT)
	else:
		velocity = _air_velocity(velocity, wish, delta)

	if hooked:
		reel(wind * REEL_SPEED * delta)
		_constrain_rope(delta)
	else:
		_sweep()
	grounded = is_on_floor()
	if grounded:
		_coyote_time = 0.11
	var facing := Vector3(velocity.x, 0.0, velocity.z)
	if facing.length_squared() > 0.55:
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), 1.0 - exp(-14.0 * delta))


func _jump_from_ground() -> void:
	velocity.y = JUMP_SPEED
	_coyote_time = 0.0
	_jump_buffer = 0.0


# A taut rope changes the sweep velocity just before contact.
func _sweep() -> void:
	move_and_slide()


func _air_velocity(v: Vector3, wish: Vector3, delta: float) -> Vector3:
	# Preserve momentum perpendicular to air steering.
	var extra := run_speed + 2.0 - wish.dot(v)
	v += wish * clampf(extra, 0.0, 20.0 * delta)
	v.y -= GRAVITY * delta
	return v.limit_length(SPEED_LIMIT)


func _constrain_rope(delta: float) -> void:
	# Limit extension before the capsule sweep so reeling cannot bypass obstacles.
	var offset := chest() - anchor
	var predicted := offset + velocity * delta
	# Auto-reel takes up slack until the runner swings away. Manual input takes priority.
	if _take_up > 0.0:
		if predicted.length() < offset.length() and rope_length > _take_up:
			rope_length = minf(rope_length, maxf(_take_up, predicted.length()))
		else:
			_take_up = 0.0
	var radius := maxf(rope_length, offset.length() - 22.0 * delta)
	if predicted.length() <= radius:
		_sweep()
		return

	var radial := predicted.normalized()
	var entry_speed := velocity.length()
	var tangent := velocity.slide(offset.normalized())
	velocity = ((radial * radius - offset) / delta).limit_length(SPEED_LIMIT)
	_sweep()
	if get_slide_collision_count() == 0:
		# Rotate tangential speed along the arc to avoid losing energy each tick.
		var angular := velocity.slide(radial).normalized() * tangent.length()
		velocity = angular + radial * minf(0.0, (radius - offset.length()) / delta)
	else:
		# Pay out slack when blocked. Resume reeling in a slide without adding tangential speed.
		rope_length = clampf(chest().distance_to(anchor), rope_length, MAX_ROPE)
		velocity = velocity.limit_length(maxf(entry_speed, REEL_SPEED))
	velocity = velocity.limit_length(SPEED_LIMIT)
