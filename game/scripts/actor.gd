extends CharacterBody3D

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
var last_slide_tick := -1
var ragdoll_active := false
var hooked := false
var swing_pivot := Vector3.ZERO
var rope_length := 0.0
var rope_acceleration := .0
var rope_loaded := false
var _rope := RopeStep.new()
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
	rope_acceleration = .0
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


func _launch(offset: Vector3, incoming: Vector3) -> Launch:
	var line := Launch.new()
	line.rope_length = clampf(offset.length(), MIN_ROPE, MAX_ROPE)
	line.take_up = maxf(line.rope_length * 0.48, 2.0)
	var pull := offset.normalized()
	line.velocity = incoming + pull * clampf(12.5 - incoming.dot(pull), 0.0, 11.5)
	line.lifted = grounded and pull.y > -0.2
	if line.lifted:
		line.velocity.y = maxf(line.velocity.y, 10.0)
	return line


func _attach(target_anchor: Vector3, line: Launch) -> void:
	rope_acceleration = .0
	swing_pivot = target_anchor
	hooked = true
	rope_length = line.rope_length
	_take_up = line.take_up
	velocity = line.velocity
	if line.lifted:
		_coyote_time = 0.0


func launch_hook(target_anchor: Vector3) -> void:
	if not dead:
		_attach(target_anchor, _launch(target_anchor - chest(), velocity))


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
	rope_acceleration = .0
	rope_loaded = false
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
	var dashing := dash != Vector3.ZERO and dash_cooldown == 0.0
	if _jump_buffer > 0.0 and _coyote_time > 0.0:
		_jump_from_ground(delta, dashing)
	if dashing:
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


func _jump_from_ground(_dt: float, _dashing: bool) -> void:
	velocity.y = JUMP_SPEED
	_coyote_time = 0.0
	_jump_buffer = 0.0


func _sweep() -> void:
	slide_body()


func slide_body() -> void:
	last_slide_tick = Engine.get_physics_frames()
	move_and_slide()


func _air_velocity(v: Vector3, wish: Vector3, delta: float) -> Vector3:
	var extra := run_speed + 2.0 - wish.dot(v)
	v += wish * clampf(extra, 0.0, 20.0 * delta)
	v.y -= GRAVITY * delta
	return v.limit_length(SPEED_LIMIT)


class RopeStep:
	var length: float
	var take_up: float
	var sweep_velocity: Vector3
	var outgoing: Vector3

	func solve(offset: Vector3, incoming: Vector3, rope: float, slack: float, dt: float) -> bool:
		var predicted := offset+incoming*dt
		var distance := offset.length()
		var reach := predicted.length()
		length = rope
		take_up = slack
		if slack>.0:
			if reach<distance and rope>slack:
				length = minf(rope,maxf(slack,reach))
			else:
				take_up = .0
		var radius := maxf(length,distance-22.*dt)
		if reach<=radius:
			return false

		var radial := offset.normalized()
		var tangent := incoming.slide(radial)
		var speed := tangent.length()
		var end := predicted.normalized()
		var angle := speed*dt/radius
		if absf(radius-distance)<.0001 and angle>.05:
			var arc := radial*cos(angle)+tangent*(sin(angle)/speed)
			end = end.lerp(arc,smoothstep(.05,.1,angle)).normalized()
		sweep_velocity = ((end*radius-offset)/dt).limit_length(SPEED_LIMIT)
		var inward := minf(.0,(radius-distance)/dt)
		outgoing = (sweep_velocity.slide(end).normalized()*speed+end*inward).limit_length(SPEED_LIMIT)
		return true


func _constrain_rope(delta: float) -> void:
	var offset := chest()-swing_pivot
	rope_loaded = _rope.solve(offset,velocity,rope_length,_take_up,delta)
	rope_length = _rope.length
	_take_up = _rope.take_up
	if not rope_loaded:
		_sweep()
		return

	var incoming := velocity
	velocity = _rope.sweep_velocity
	_sweep()
	if get_slide_collision_count()==0:
		velocity = _rope.outgoing
		rope_acceleration = maxf(.0,(incoming-velocity).dot(offset.normalized())/delta)
	else:
		rope_length = clampf(chest().distance_to(swing_pivot),rope_length,MAX_ROPE)
		velocity = velocity.limit_length(maxf(incoming.length(),REEL_SPEED)).limit_length(SPEED_LIMIT)
