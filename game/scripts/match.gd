extends Node3D
## Shared runner contacts and Cloud Circuit rules. Canopy overrides round and bot logic in duel.gd.

signal burst(at: Vector3, color: Color)
signal notice(message: String)
signal deflected(a: Actor, b: Actor)

const Actor := preload("res://scripts/actor.gd")
const COLORS := [Color("#ff5469"), Color("#20dbcc"), Color("#ffbb32"), Color("#9472ff")]
const NAMES := ["Player", "Mint", "Sunny", "Plum"]
const LETHAL_SPEED := 10.0
const TIE_SPEED := 0.5
const ORB := Vector3(0.0, 5.0, 0.0)
const KEYS := {
	KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT
}


class Pilot:
	var goal := Vector3.ZERO
	var wait := 0.0
	var elapsed := 0.0
	var hops := 0
	var flying := false
	var charging := false
	var intercepting := false


var player: Actor
var actors: Array[Actor] = []
var kills := 0
var bot_random := RandomNumberGenerator.new()
var aim_point := Vector3.ZERO
var can_grapple := false
var aiming_orb := false

var _arena
var _camera: Camera3D
var _pilots: Array[Pilot] = []
var _time := 0.0
var _orb_cooldown := 0.0
var _orb_active := false
var _next_charge := 0.0
var _next_intercept := 0.0
var _next_contact := {}
var _pressed := {}
var _dash_requested := false
var _jump := false
var _reset := false
var _hook_held := false
var _wheel := 0.0
var _active := false


func _new_actor() -> Actor:
	return Actor.new()


func setup(arena, camera: Camera3D) -> void:
	_arena = arena
	_camera = camera
	for i in COLORS.size():
		var runner := _new_actor()
		runner.name = NAMES[i]
		runner.tint = COLORS[i]
		add_child(runner)
		actors.append(runner)
		_pilots.append(Pilot.new())
		runner.spawn(arena.spawn_points[i])
		if i == 0:
			player = runner
		else:
			runner.run_speed = 7.5
			_pilots[i].wait = i * 0.32


func resume_inputs() -> void:
	# Ignore releases missed while paused. An uninterrupted hold keeps a swing.
	for key in _pressed.keys():
		if not Input.is_physical_key_pressed(key):
			_pressed.erase(key)
	_dash_requested = false
	_jump = false
	_wheel = 0.0
	_reset = false
	_hook_held = _hook_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func release_inputs() -> void:
	_pressed.clear()
	_jump = false
	_dash_requested = false
	_wheel = 0.0
	_reset = false
	_hook_held = false
	if player:
		player.hooked = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if not event.pressed:
			_pressed.erase(key)
			return
		if _pressed.has(key):
			return
		_pressed[key] = true
		if key == KEY_SHIFT:
			_dash_requested = true
		elif key == KEY_SPACE:
			_jump = true
		elif key == KEY_R:
			_reset = true
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_hook_held = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel -= 2.0
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel += 2.0


func _physics_process(delta: float) -> void:
	if not player:
		return
	_time += delta
	_orb_cooldown = maxf(0.0, _orb_cooldown - delta)
	_update_aim()
	var previous: Array[Vector3] = []
	for i in actors.size():
		var runner := actors[i]
		if runner.dead and runner.death_left <= 0.0:
			_respawn(i)
		previous.append(runner.chest())
		if runner.dead:
			runner.step(delta, Vector3.ZERO, false, Vector3.ZERO, 0.0)
			continue
		if runner == player:
			_control(delta)
		else:
			_pilot(i, delta)
		if runner.dead:
			continue
		if _out_of_bounds(runner.global_position):
			_eliminate(runner, null)
		elif runner == player:
			var touching := false
			for j in runner.get_slide_collision_count():
				if runner.get_slide_collision(j).get_collider().is_in_group("orb"):
					touching = true
			if touching and not _orb_active:
				_cycle_sky()
			if not touching and not player.hooked:
				_orb_active = false
	_contacts(previous)
	_dash_requested = false
	_jump = false
	_reset = false
	_wheel = 0.0


func _out_of_bounds(point: Vector3) -> bool:
	return point.y < -22.0 or point.length() > 85.0


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_aim() -> void:
	var view := _camera.get_camera_transform()
	var end := view.origin - view.basis.z * (Actor.MAX_ROPE + 15.0)
	_free_grip(_ray(view.origin,end),end)


func _free_grip(hit: Dictionary, end: Vector3) -> void:
	aim_point = hit.get("position", end)
	can_grapple = (
		not player.dead
		and not hit.is_empty()
		and player.chest().distance_to(aim_point) <= Actor.MAX_ROPE
	)
	# The camera can see around corners that block the hook.
	if can_grapple:
		var blocker := _ray(player.chest(), aim_point)
		can_grapple = blocker.is_empty() or blocker.position.distance_to(aim_point) < 0.4
	aiming_orb = can_grapple and hit.collider.is_in_group("orb")


func _control(delta: float) -> void:
	if _reset:
		_eliminate(player, null)
		return
	var wish := Vector3.ZERO
	for key in KEYS:
		if _pressed.has(key):
			wish += KEYS[key]
	var view := Basis(Vector3.UP, _camera.global_rotation.y)
	var movement := view * wish.normalized()
	var dash := Vector3.ZERO
	if _dash_requested:
		dash = movement if movement != Vector3.ZERO else view * Vector3.FORWARD
	_active = _active or wish != Vector3.ZERO or _jump or _hook_held or _dash_requested
	if not _hook_held:
		player.hooked = false
	elif not player.hooked and can_grapple:
		player.launch_hook(aim_point)
		if aiming_orb:
			_cycle_sky()
	player.reel(_wheel)
	var wind := float(_pressed.has(KEY_E)) - float(_pressed.has(KEY_Q))
	player.step(delta, movement, _jump, dash, wind)


func _cycle_sky() -> void:
	_orb_active = true
	if _orb_cooldown == 0.0:
		_orb_cooldown = 2.5
		_arena.cycle_sky()
		burst.emit(ORB, Color("#ffcd59"))
		notice.emit("Sky shift!")


func _respawn(i: int) -> void:
	var point: Vector3 = _arena.spawn_points[i]
	if i > 0:
		# Avoid dropping a fresh opponent on the local runner.
		if point.distance_to(player.global_position) < 6.0:
			point = _arena.spawn_points[0]
		_pilots[i] = Pilot.new()
		_pilots[i].wait = 0.6
	actors[i].spawn(point)


func _eliminate(victim: Actor, winner: Actor) -> void:
	var impulse := victim.velocity * 0.35 + Vector3.UP * 7.0
	if winner:
		impulse = winner.velocity * 0.72
		impulse.y = maxf(impulse.y, 0.0) + 9.0
		winner.velocity *= 0.84
		if winner == player:
			kills += 1
			notice.emit("%s KO!" % victim.name)
		elif victim == player:
			notice.emit("Hit by %s!" % winner.name)
	elif victim == player:
		notice.emit("Respawning")
	victim.tumble(impulse)
	if victim == player:
		release_inputs()
	burst.emit(victim.chest(), victim.tint)


func _contacts(previous: Array[Vector3]) -> void:
	for i in actors.size():
		for j in range(i + 1, actors.size()):
			var a := actors[i]
			var b := actors[j]
			var pair := Vector2i(i, j)
			if a.dead or b.dead or _time < _next_contact.get(pair, 0.0):
				continue
			# Sweep relative motion because dashers can cross between ticks.
			var start := previous[i] - previous[j]
			var finish := a.chest() - b.chest()
			var closest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, start, finish)
			closest.y = move_toward(closest.y, 0.0, 0.82)
			if closest.length_squared() > 1.08 * 1.08:
				continue
			# Walls and decks block hits even when the capsules overlap.
			if _ray(a.chest(), b.chest()):
				continue
			_next_contact[pair] = _time + 0.4
			var speed_a := a.velocity.length()
			var speed_b := b.velocity.length()
			var loser := b if speed_a > speed_b else a
			if (
				maxf(speed_a, speed_b) >= LETHAL_SPEED
				and absf(speed_a - speed_b) > TIE_SPEED
				# Shielded runners can neither score nor concede a knockout.
				and maxf(a.protection, b.protection) <= 0.0
			):
				_eliminate(loser, a if loser == b else b)
				continue
			var normal := start.normalized() if start != Vector3.ZERO else Vector3.RIGHT
			var push := normal * clampf((b.velocity - a.velocity).dot(normal) * 0.75, 4.0, 18.0)
			a.velocity += push + Vector3.UP * 2.5
			b.velocity -= push - Vector3.UP * 2.5
			deflected.emit(a, b)


func _pilot(i: int, delta: float) -> void:
	var runner := actors[i]
	var pilot := _pilots[i]
	var wish := Vector3.ZERO
	var jump := false
	var wind := 0.0
	var dash := Vector3.ZERO
	pilot.elapsed += delta
	if runner.grounded and pilot.flying and pilot.elapsed > 0.25:
		pilot.flying = false
		pilot.intercepting = false
		pilot.wait = bot_random.randf_range(0.55, 1.25)
		runner.hooked = false
		# Commit to a fixed aim point so players can dodge, jump or counterdash.
		if (
			_active
			and _time >= _next_charge
			and player.grounded
			and not player.dead
			and player.protection <= 0.0
			and player.position.distance_to(runner.position) < 7.5
		):
			pilot.charging = true
			pilot.goal = player.position
			pilot.wait = 0.8
			_next_charge = _time + 8.0
	if not pilot.flying:
		pilot.wait -= delta
		if pilot.charging:
			var toward := pilot.goal - runner.position
			toward.y = 0.0
			runner.rotation.y = lerp_angle(
				runner.rotation.y, atan2(-toward.x, -toward.z), 12.0 * delta
			)
			if pilot.wait <= 0.0:
				dash = toward.normalized()
				pilot.charging = false
				pilot.wait = 0.75
		elif pilot.wait <= 0.0 and runner.grounded:
			pilot.hops += 1
			pilot.goal = _next_goal(runner, i)
			pilot.flying = true
			pilot.elapsed = 0.0
			jump = true
			if (
				_time >= _next_intercept
				and player.hooked
				and player.chest().distance_to(ORB) < 14.0
			):
				var hit := _ray(runner.chest(), ORB)
				if hit and hit.collider.is_in_group("orb"):
					runner.launch_hook(hit.position)
					pilot.intercepting = true
					_next_intercept = _time + 3.0
			if not pilot.intercepting:
				_swing_to(runner, pilot.goal)
	if pilot.intercepting:
		if pilot.elapsed < 2.7 and not player.dead:
			var intercept := player.position + player.velocity * 0.25 - runner.position
			intercept.y = 0.0
			runner.step(delta, intercept.normalized(), jump, Vector3.ZERO, 0.0)
			return
		# Leave the orb on a second tether, picking a landing pad ahead.
		pilot.intercepting = false
		pilot.elapsed = 0.0
		var landing := runner.position + runner.velocity * 0.55
		for pad: Vector3 in _arena.spawn_points:
			if pad.distance_to(landing) < pilot.goal.distance_to(landing):
				pilot.goal = pad
		runner.hooked = false
		_swing_to(runner, pilot.goal)
	if pilot.flying:
		var gap := pilot.goal - runner.global_position
		gap.y = 0.0
		var lead := gap - Vector3(runner.velocity.x, 0.0, runner.velocity.z) * 0.28
		wish = lead.limit_length(1.0)
		if runner.hooked:
			wind = -1.0 if runner.position.y < 0.0 else -0.25
			var time_to_land := (
				(
					runner.velocity.y
					+ sqrt(
						maxf(0.0, runner.velocity.y ** 2 + 2.0 * Actor.GRAVITY * runner.position.y)
					)
				)
				/ Actor.GRAVITY
			)
			if (
				(runner.position.y >= 0 and gap.length() < maxf(5.0, time_to_land * 9.5))
				or pilot.elapsed > 2.0
			):
				runner.hooked = false
	runner.step(delta, wish, jump, dash, wind)


func _swing_to(runner: Actor, goal: Vector3) -> void:
	# High anchors sit above cardinal pads. Swing from one at a pad and toward one from a corner.
	var point := runner.position
	if (absf(point.x) > 8.0 and absf(point.z) > 8.0) or point.y < 0.0:
		point = goal
	var overhead := Vector3.ZERO
	var distance := INF
	for anchor: Vector3 in _arena.ANCHORS:
		if anchor.y < 12.0:
			continue
		var offset := anchor - point
		offset.y = 0.0
		if offset.length_squared() < distance:
			overhead = anchor
			distance = offset.length_squared()
	var hit := _ray(runner.chest(), overhead)
	if hit and hit.position.y > 6.0:
		runner.launch_hook(hit.position)


func _next_goal(runner: Actor, i: int) -> Vector3:
	var best := Vector3.ZERO
	var cost := INF
	var hunt := _active and not player.dead and (_pilots[i].hops + i) % 3 != 0
	for point: Vector3 in _arena.spawn_points:
		var distance := point.distance_to(runner.position)
		if distance < 7.0 or distance > 23.0:
			continue
		if not _active and point.distance_to(_arena.spawn_points[0]) < 1.0:
			continue
		var score := (
			point.distance_to(player.position) if hunt else bot_random.randf_range(0.0, 30.0)
		)
		if score < cost:
			best = point
			cost = score
	if best.distance_to(player.position) < 7.0 and hunt:
		return player.position + player.velocity.limit_length(3.0) * 0.3
	return best + Vector3(bot_random.randf_range(-2.0, 2.0), 0.0, bot_random.randf_range(-2.0, 2.0))
