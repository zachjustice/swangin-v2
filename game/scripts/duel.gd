extends "res://scripts/match.gd"
## Canopy rounds, targeting and bots. Match resolves swept contacts.

signal scored(winner: int, victim: int, at: Vector3)
signal restored(index: int)
signal practice_reset
signal grappled(at: Vector3)
signal shifted
signal dashed(index: int)
signal finished
signal warning(index: int)
signal approaching(index: int)
signal bounced(at: Vector3)

const Grove := preload("res://scripts/grove.gd")
const Climber := preload("res://scripts/climber.gd")
const ArenaKeys := preload("res://scripts/arena_keys.gd")
const READY := 0
const ACTIVE := 1
const SETTLE := 2
const VICTORY_HOLD := 1.18
const WON := 3
const DASH_BUFFER := 4./60.
const PORTRAIT := PI-.704
const TINTS := [Color("ace1bc"), Color("7ec3f0"), Color("f0bd79"), Color("ef8391")]
const ROUND_TARGETS := [5,10,0,100]
const DEFAULT_TARGET := 100
# New root sections extend below play. Leave room for a full rope and the
# distance from the chest to the feet, even on the lowest manual catch.
const MIN_GRIP_Y := Grove.FALL_LIMIT + Actor.MAX_ROPE + Actor.CHEST_OFFSET.y + 1.

var state := READY
var controller
var bindings := ArenaKeys.new()
var free_look := false
var _held_yaw := .0
var _free_turn := .0
var _quick_held := false
var _quick_armed := false
var _chase
var scores: Array[int] = [0,0,0,0]
var falls: Array[int] = [0,0,0,0]
var chains: Array[int] = [0,0,0,0]
var record := 0
var target := DEFAULT_TARGET
var difficulty := 1
var aim_help := true
var winner := -1
var elapsed := 0.
var last_hit := -1
var last_speeds := Vector2.ZERO
var recalled := false
var started := false
var lock_key := false
var lock_index := -1
var _blind := 0.
var _break_lock := 0.
var intro := 0.
var nearest_pad := 0
var peak_speed := .0
var aiming_grip := -1
var recentering := false
var low_grip := .0
var grip_blocked := false
var _guided := Vector3.INF
var _high := preload("res://scripts/high_grip.gd").new()
var incoming := -1
var clear_view: Array[bool] = [true,true,true,true]
var _grapple_keys := 0
var _released_hook := false
var keyboard_hook := false
var quick_hook := false
var quick_key := KEY_NONE
var quick_miss := .0
var reel_input := .0
# Expose the assisted impulse to dash and takeoff cues during the player step.
var dash_direction := Vector3.ZERO
var _local_move := Vector3.ZERO
var _brake_held := false
var _dive_held := false
var _drop_requested := false
var _jump_side := .0
var _dash_move := Vector3.ZERO
var _queued_dash := Vector3.ZERO
var _dash_neutral := false
var _quick_pending := KEY_NONE
var _tap_direction := KEY_NONE
var _climb_to := -INF
var _round_end := .0
var _bank := 0.
var _next_shift := 0.
var _brains : Array[Brain] = []
var _grove: Grove


class Brain:
	var wait := .0
	var target := -1
	var goal := Vector3.ZERO
	var pad := -1
	var flying := false
	var charge := 0.
	var period := .75
	var elapsed := .0
	var hops := 0
	var interception := false
	var next_cast := .0
	var last_attack := -5.
	var dive := Vector3.INF
	var rush_until := .0
	var approach := .0
	var next_cue := .0
	var crossing := false


func _new_actor() -> Actor:
	return Climber.new()


func setup(arena, camera: Camera3D) -> void:
	_grove = arena
	super(arena,camera)
	(player as Climber).player_controlled = true
	for i in actors.size():
		actors[i].tint = TINTS[i]
		_brains.append(Brain.new())
	deflected.connect(_bump)
	present()


func change_arena(arena: Grove):
	# Match and Duel both look up spawn points during play.
	_arena = arena
	_grove = arena


func present():
	state = READY
	_clear_round()
	for i in range(1,actors.size()):
		actors[i].hide()
	player.rotation.y = PORTRAIT
	player.reset_physics_interpolation()


func begin(goal: int, mode: int, assist: bool, animate: bool):
	var walk_on := animate and state==READY and player.grounded
	var start_position := player.position
	target = goal
	difficulty = mode
	aim_help = assist
	_clear_round()
	intro = .71 if animate else .0
	state = ACTIVE
	if animate:
		# Reuse the title pose’s foot contacts to avoid a jump at the opening cut.
		if walk_on:
			player.position = start_position
			player.grounded = true
		player.rotation.y = PORTRAIT
		player.reset_physics_interpolation()


func _clear_round():
	release_inputs()
	scores.fill(0)
	falls.fill(0)
	chains.fill(0)
	winner = -1
	intro = 0.
	kills = 0
	record = 0
	peak_speed = 0.
	last_hit = -1
	last_speeds = Vector2.ZERO
	recalled = false
	_round_end = 0.
	_time = 0.
	elapsed = 0.
	_active = false
	started = false
	_next_contact.clear()
	_bank = 0.
	_next_shift = 0.
	_next_intercept = 0.
	_next_charge = .0
	can_grapple = false
	aim_point = _grove.spawn_points[2]
	aiming_grip = -1
	recentering = false
	incoming = -1
	clear_view.fill(true)
	nearest_pad = 0
	low_grip = .0
	grip_blocked = false
	cancel_grip()
	for i in actors.size():
		_brains[i] = Brain.new()
		var bot := _brains[i]
		bot.wait = [.0,.94,.18,.55][i]
		var runner := actors[i]
		runner.spawn(_grove.spawn_points[i]+Vector3.UP*.07)
		runner.protection = 0.
		runner.show()
		runner.run_speed = 12. if i==0 else [7.35,8.65,10.0][difficulty]


func _jump_held() -> bool:
	return _pressed.has(KEY_SPACE) or (controller and controller.jump_held)


func resume_inputs() -> void:
	# Let jump_input process a release on the first tick back. Clearing
	# the jump here would discard the early cutoff on a rope launch.
	super()
	_released_hook = false
	_clear_taps()
	if not Input.is_physical_key_pressed(bindings.brake.x):
		_brake_held = false
	if not Input.is_physical_key_pressed(bindings.dive.x):
		_dive_held = false
	_quick_pending = KEY_NONE
	if not Input.is_physical_key_pressed(bindings.free_look.x):
		free_look = false
	if not Input.is_physical_key_pressed(bindings.quick_cast.x):
		_release_quick()
	_grapple_keys = (int(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) |
			int(Input.is_physical_key_pressed(KEY_F))*2) & _grapple_keys
	_hook_held = _grapple_keys != 0
	lock_key = lock_key and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not lock_key:
		lock_index = -1


func release_inputs() -> void:
	super()
	if controller:
		controller.brake_held = false
		controller.dive_held = false
	_local_move = Vector3.ZERO
	_clear_taps()
	if player:
		(player as Climber).clear_jump()
		(player as Climber).grip.reset()
	release_bindings()
	quick_miss = .0
	_grapple_keys = 0
	_released_hook = false
	lock_key = false
	lock_index = -1
	_blind = 0.
	_break_lock = .0


func _clear_taps():
	_drop_requested = false
	_jump_side = .0
	_dash_move = Vector3.ZERO
	_queued_dash = Vector3.ZERO


func release_bindings() -> void:
	_brake_held = false
	_dive_held = false
	free_look = false
	_free_turn = .0
	_release_quick()


func _release_quick() -> void:
	_quick_held = false
	_disarm_quick()


func _disarm_quick() -> void:
	_quick_armed = false
	quick_hook = false
	quick_key = KEY_NONE
	_quick_pending = KEY_NONE
	_tap_direction = KEY_NONE
	_climb_to = -INF


func quick_cast_needs_release() -> bool:
	return _quick_held and not _quick_armed


func note_hook_release():
	if not _hook_held and not quick_hook and not (controller and controller.swing):
		_released_hook = player.hooked


# If the player lets go of a shimmy after pressing jump, keep the
# direction that distinguished the jump from a neutral pull-up.
func note_jump():
	if (player as Climber).grip.mode==Climber.SurfaceGrip.Mode.LEDGE:
		_jump_side = _movement().x


func note_dash():
	# Direction can return to neutral before the next physics tick.
	_dash_move = _movement()


func release_binding(key: Vector2i):
	if key==bindings.free_look and free_look:
		# The last motion and key-up can arrive together between physics ticks.
		_free_turn = _chase.look_turn() if _chase else .0
		free_look = false
	elif key==bindings.brake:
		_brake_held = false
	elif key==bindings.dive:
		_dive_held = false
	elif key==bindings.quick_cast:
		_release_quick()
		note_hook_release()


func _unhandled_input(event: InputEvent) -> void:
	if state!=ACTIVE or player.dead:
		return
	var held := _grapple_keys!=0 or quick_hook
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			lock_key = event.pressed
			lock_index = -1
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			_grapple_keys = _grapple_keys|1 if event.pressed else _grapple_keys&~1
	elif event is InputEventKey and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		var key := ArenaKeys.physical(event)
		if key==bindings.brake:
			_brake_held = event.pressed
			return
		if key==bindings.dive:
			_dive_held = event.pressed
			return
		if key==bindings.free_look or key==bindings.quick_cast:
			if not event.pressed:
				release_binding(key)
			elif key==bindings.free_look:
				if not free_look:
					_held_yaw = player.rotation.y
					free_look = true
					(player as Climber).swing_turn = .0
			elif not _quick_held:
				_quick_held = true
				_quick_armed = true
				# R and the modifier can arrive in reverse order in a single tick.
				if _reset and _pressed.has(KEY_R):
					_reset = false
					_quick_pending = KEY_R
				else:
					# A runner can keep holding a direction through the cast.
					for held_key in _pressed:
						if held_key==KEY_S and player.hooked:
							continue
						if KEYS.has(held_key) or (held_key in [KEY_Q,KEY_E] and _quick_pending==KEY_NONE):
							_quick_pending = held_key
			return
		if event.pressed and not _pressed.has(code):
			match code:
				KEY_S: _drop_requested = true
				KEY_SHIFT: note_dash()
				KEY_SPACE:
					if controller and controller.jump_held:
						# Take over a gamepad jump without starting a second jump.
						_pressed[code] = true
						return
					note_jump()
		if not event.pressed and code==_tap_direction:
			_tap_direction = KEY_NONE
		if event.pressed and _quick_held:
			# After a jump these chords still belong to Quick Cast until key-up.
			if code in [KEY_Q,KEY_E,KEY_R,KEY_F]:
				if _quick_armed:
					_quick_pending = code
				return
			# Back can launch the first cast. Once attached it always steers.
			if _quick_armed and KEYS.has(code) and not (code==KEY_S and player.hooked):
				_quick_pending = code
				_tap_direction = code
		if code==KEY_F:
			_grapple_keys = _grapple_keys|2 if event.pressed else _grapple_keys&~2
	super(event)
	_hook_held = _grapple_keys!=0
	if held and not _hook_held and not quick_hook:
		note_hook_release()
	if _hook_held:
		keyboard_hook = _grapple_keys==2


func _out_of_bounds(point: Vector3) -> bool:
	return Grove.out_of_bounds(point)


func _physics_process(dt: float) -> void:
	if not player:
		return
	if state==READY or state==WON:
		var index := winner if state==WON else 0
		actors[index].step(dt,Vector3.ZERO,false,Vector3.ZERO,0.)
		return
	if _grove.practice and _reset:
		# Restart before Match samples chest positions. Never sweep a strike
		# across the room on the way back to the launch pad.
		begin(target,difficulty,aim_help,false)
		practice_reset.emit()
		restored.emit(0)
		return
	if state==SETTLE:
		_round_end += dt
		for runner in actors:
			if runner==actors[winner]:
				(runner as Climber).settle(dt)
			else:
				runner.step(dt,Vector3.ZERO,false,Vector3.ZERO,0.)
		if _round_end>=VICTORY_HOLD:
			_podium()
		return
	intro = maxf(.0,intro-dt)
	if started:
		elapsed += dt
	if intro>0.:
		player.rotation.y = lerp_angle(PORTRAIT,0.,1.-smoothstep(.0,.71,intro))
	# A knockout can end a round inside the parent's swept contact loop.
	super(dt)
	started = _active
	if _active:
		intro = 0.
		_anticipate()
	_sightlines()
	if not player.dead:
		peak_speed = maxf(peak_speed,player.velocity.length())
		nearest_pad = _nearest(player.position)
		if started and state==ACTIVE and not _grove.practice:
			_cross_grove()
	_climb(dt)
	if _break_lock>.0:
		_break_lock = maxf(.0,_break_lock-dt)
		if not lock_key and not (controller and controller.track):
			_break_lock = .0
	elif lock_key or (controller and controller.track):
		if lock_index>0:
			_blind = .0 if clear_view[lock_index] else _blind+dt
		if lock_index < 1 or actors[lock_index].dead or _blind>.44:
			lock_index = best_opponent()
			_blind = .0
	else:
		lock_index = -1
		_blind = .0


func finish_blend(duration: float) -> float:
	if state!=SETTLE:
		return 0.
	return smoothstep(VICTORY_HOLD-duration,VICTORY_HOLD,_round_end)


func doorway() -> float:
	return _grove.outposts.doorway(player.position)


# Only sightlines ignore cutaways. Hooks and strikes need a clear path from the chest.
func _view_ray(eye: Vector3, to: Vector3) -> Dictionary:
	var hit := _ray(eye,to)
	var site := _grove.outposts
	if hit and hit.collider==site.faded_post and site.pole_fade>.5:
		var query := PhysicsRayQueryParameters3D.create(eye,to,1,[site.faded_post.get_rid()])
		return get_world_3d().direct_space_state.intersect_ray(query)
	if not hit or hit.collider!=site.cutaway:
		return hit
	var plane := _grove.outposts.sight
	if plane.distance_to(hit.position)<.125:
		return hit
	var start := plane.distance_to(eye)-.125
	var end := plane.distance_to(to)-.125
	if end>=.0 or start<=.0:
		return hit
	return _ray(eye.lerp(to,start/(start-end)),to)


func _sightlines():
	var eye := _camera.global_position
	for i in range(1,actors.size()):
		var foe := actors[i]
		clear_view[i] = not foe.dead and (_view_ray(eye,foe.chest()).is_empty() or
				_view_ray(eye,foe.position+Vector3.UP*1.74).is_empty())


func _fall_offset(p: Actor,t: float) -> float:
	var rise := p.velocity.y*t
	return maxf(.0,rise) if p.grounded else rise-.5*Actor.GRAVITY*t*t


# Keep each rival’s dash marked through a counterdash, even if the speed lead changes.
func threat(index: int) -> float:
	var rival := actors[index] as Climber
	if player.dead or rival.dead or state!=ACTIVE:
		return .0
	var brain := _brains[index]
	if _time<brain.rush_until and rival.velocity.dot(player.position-rival.position)>.0:
		return 1.
	return maxf(brain.approach,rival.warn if brain.target==0 else .0)


func _attack(index: int,brain: Brain):
	if brain.target==0:
		brain.rush_until = _time+.49
	dashed.emit(index)


func dive_focus(index: int) -> Vector3:
	if state==ACTIVE and not actors[index].dead:
		var point := _brains[index].dive
		if point.is_finite():
			return point+Actor.CHEST_OFFSET
	return Vector3.INF


# Predict crossing threats, including windup and gravity, for early warnings.
func _crossing(i: int, a: Climber, brain: Brain) -> float:
	if player.dead or a.dead or state!=ACTIVE or (brain.target==0 and a.warn>.0):
		return .0
	if _time<brain.rush_until or _time<_next_contact.get(Vector2i(0,i),.0):
		return .0
	var line := player.chest()-a.chest()
	if line.length_squared()>20.*20. or maxf(a.protection,player.protection)>.0:
		return .0
	var delay := brain.charge
	var attack := a.drift()
	var hero := (player as Climber).drift()
	if delay>.0:
		if delay>.24 or not a.grounded:
			return .0
		line += hero*delay
		var direction := (brain.goal-a.position)*Vector3(1,0,1)
		attack = direction.normalized()*(a.run_speed*2.)
		attack.y = 3.8-.5*Actor.GRAVITY*.28
	elif a.velocity.length_squared()<7.8*7.8 or a.velocity.length()+3.<player.velocity.length():
		return .0
	if attack.length_squared()<LETHAL_SPEED*LETHAL_SPEED or attack.dot(line)<=.0:
		return .0
	var closing := attack-hero
	var eta := line.dot(closing)/maxf(.01,closing.length_squared())
	var when := eta+delay
	if eta<.0 or when<.155 or when>.448 or attack.length()<hero.length()-.5:
		return .0
	var gap := line-closing*eta
	gap.y = move_toward(gap.y,.0,.86)
	if gap.length_squared()>1.55*1.55 or _ray(a.chest(),player.chest()):
		return .0
	return lerpf(.34,.08,smoothstep(.265,.45,when))


func _anticipate():
	# Predictions drive poses and warnings. Only swept contacts score.
	incoming = -1
	var danger := INF
	for i in actors.size():
		var a := actors[i] as Climber
		var brain := _brains[i]
		var forecast := _crossing(i,a,brain) if i>0 else .0
		# Require two samples to filter flicker unless contact is imminent.
		brain.approach = forecast if brain.crossing else .0
		brain.crossing = forecast>.0
		if brain.approach>.0 and _time>=brain.next_cue:
			brain.next_cue = _time+.92
			approaching.emit(i)
		a.strike_eta = INF
		a.strike_point = Vector3.INF
		var speed := a.velocity.length()
		if a.dead or speed<LETHAL_SPEED:
			continue
		for j in actors.size():
			var b := actors[j]
			if j==i or b.dead:
				continue
			# Warn of a close pass. A swing can accelerate as the player's dash slows.
			var lead := speed-b.velocity.length()
			if lead<=TIE_SPEED and (j!=0 or speed<15. or lead< -7.):
				continue
			var line := b.chest()-a.chest()
			var closing := a.velocity-b.velocity
			var eta := line.dot(closing)/maxf(.01,closing.length_squared())
			if eta<.0 or eta>.31 or eta>=a.strike_eta or maxf(a.protection,b.protection)>eta:
				continue
			var gap := line-closing*eta
			gap.y = line.y+_fall_offset(b,eta)-_fall_offset(a,eta)
			var miss := Vector3(gap.x,move_toward(gap.y,.0,.86),gap.z)
			if miss.length_squared()>3.42 or _ray(a.chest(),b.chest()):
				continue
			if j==0:
				brain.approach = 1.
			if lead<=TIE_SPEED:
				continue
			a.strike_eta = eta
			# Preserve the direction of approach when the centres coincide.
			gap += closing.normalized()*maxf(.0,.79-gap.dot(closing.normalized()))
			a.strike_point = a.chest()+gap
			if j==0 and eta<danger:
				danger = eta
				incoming = i


func best_opponent() -> int:
	var best := INF
	var selected := -1
	var front := -_camera.basis.z
	for i in range(1,actors.size()):
		var other := actors[i]
		if other.dead:
			continue
		var towards := other.chest()-player.chest()
		if not clear_view[i]:
			continue
		var score := towards.length()-10.*front.dot(towards.normalized())
		if other.protection>.26:
			score += 8.
		if score<best:
			selected = i
			best = score
	return selected


# Short ropes and low footholds can leave a runner trapped below the main lanes.
func _climb(dt: float):
	var p := player as Climber
	var floor_y := .0 if _grove.practice else maxf(.0,_grove.spawn_points[nearest_pad].y)
	var below := _high.perched(p,floor_y,dt)
	if not below or not aim_help or p.velocity.length_squared()>.16:
		grip_blocked = false
	if p.dead or p.grip.mode!=Climber.SurfaceGrip.Mode.FREE or (p.grounded and not below) or state!=ACTIVE:
		low_grip = .0
		cancel_grip()
		return
	low_grip = maxf(.0,low_grip-dt)
	if below or (not p.hooked and p.position.y< -6.):
		low_grip = 1.15
	elif p.hooked:
		if p.anchor.y>floor_y+2.:
			low_grip = .0
		elif p.rope_length<4.2 and p.position.y<floor_y-.96:
			if p.anchor.y<floor_y-.34 or (p.hang_time>.21 and p.velocity.y<3.):
				low_grip = 1.15
	if low_grip==.0 or lock_index>0 or not aim_help:
		cancel_grip()


# Hints lie at the wood. Resolve to the actual first hit so a hook never floats
# off the limb or passes through a closer branch. Shape zero is living wood.
func bark_grip(origin: Vector3, hint: Vector3) -> Vector3:
	var delta := hint-origin
	if delta.length()>Actor.MAX_ROPE+.8 or delta.is_zero_approx():
		return Vector3.INF
	# The exact triangle is the ray's endpoint. Extend the ray slightly
	# through its surface so floating-point rounding cannot hide it.
	var hit := _ray(origin,hint+delta.normalized()*.12)
	if not hit or hit.shape!=0 or not hit.collider.has_meta(&"bark"):
		return Vector3.INF
	var point: Vector3 = hit.position
	var reach := point.distance_to(origin)
	if point.y<MIN_GRIP_Y or point.distance_to(hint)>.8 or reach>Actor.MAX_ROPE or reach<Actor.MIN_ROPE:
		return Vector3.INF
	return point


func cancel_grip():
	_guided = Vector3.INF


func finding_grip() -> bool:
	return _guided.is_finite() and aim_help


func grip_ready() -> bool:
	return finding_grip() and can_grapple and aim_point.distance_to(_guided)<.81


# Keep the current anchor clear while highlighting a different grip for a recast.
func grip_available() -> bool:
	return (state==ACTIVE and intro<=.0 and can_grapple and not player.dead
		and (not player.hooked or player.anchor.distance_to(aim_point)>.8))


func grip_radius() -> float:
	return .08


func grip_goal() -> Vector3:
	return _guided


func recenter_goal() -> Vector3:
	cancel_grip()
	if aim_help and low_grip>.0:
		_guided = _high.recover(self)
		grip_blocked = player.grounded and not finding_grip()
		if finding_grip():
			return grip_goal()
	if _grove.practice:
		return Vector3(0.,16.,-60. if player.position.z>=.0 else 60.)
	var fork := _grove.spawn_points[2]
	if (player.position-fork).slide(Vector3.UP).length()<6.:
		# At the fork keep looking down the player's current lane.
		return _grove.spawn_points[1 if _camera.basis.z.z>0. else 0]
	return fork


func _visible_grip(point: Vector3) -> bool:
	if not _camera.is_position_in_frustum(point):
		return false
	var hit := _view_ray(_camera.global_position,point)
	return not hit or hit.position.distance_to(point)<.16


func _update_aim() -> void:
	var previous := aiming_grip
	aiming_grip = -1
	can_grapple = false
	if recentering:
		recentering = false
		return
	if player.dead or state!=ACTIVE:
		return
	var chest := player.chest()
	if finding_grip():
		var point := bark_grip(chest,_guided)
		aim_point = _guided
		if point.is_finite() and _visible_grip(point):
			aim_point = point
			can_grapple = true
		return
	var eye := _camera.global_transform
	var forward := -eye.basis.z
	var end := eye.origin+forward*(Actor.MAX_ROPE+15.)
	var ray := _view_ray(eye.origin,end)
	_free_grip(ray,end)
	if aim_point.y<MIN_GRIP_Y:
		can_grapple = false
	if not aim_help:
		return
	# During the opening dolly the lens still faces the player. Use the lane
	# ahead rather than casting back into the shelter or waiting for the cut.
	if intro>.0:
		var opening: Vector3 = _high.directed(self,KEY_W,Basis.IDENTITY)
		if opening.is_finite():
			aim_point = opening
			can_grapple = true
		return
	# Respect a deliberate shot into high wood or down at a landing. When
	# looking along a gap, search above the crosshair for a pivot in the lane.
	var precise := can_grapple and (aim_point.y>chest.y+3. or forward.y<-.16)
	var best := INF
	for i in _grove.anchors.size():
		var hint := _grove.anchors[i]
		var local := eye.basis.transposed()*(hint-eye.origin)
		if local.z> -1. or hint.y<chest.y+2.5:
			continue
		var miss := Vector2(local.x,local.y)/-local.z
		var sticky := .055 if i==previous else .0
		if precise and miss.length()>.06+sticky:
			continue
		if absf(miss.x)>.34+sticky or miss.y<-.15-sticky or miss.y>.58+sticky:
			continue
		var across := (hint-chest).slide(Vector3.UP).length()
		var score := Vector2(miss.x,miss.y*.52).length()+absf(across-14.)*.014-sticky
		if not precise:
			score += maxf(.0,8.-(hint.y-chest.y))*.031
		if score>=best:
			continue
		var point := bark_grip(chest,hint)
		if not point.is_finite() or not _visible_grip(point):
			continue
		aiming_grip = i
		aim_point = point
		can_grapple = true
		best = score


func _low_handoff(hero: Climber, key: Key, view: Basis) -> bool:
	if not aim_help or key!=quick_key or not hero.hooked or hero.grounded:
		return false
	if hero.hang_time<Climber.CAST_INTERVAL or hero.in_window() or not _high.DIRECTIONS.has(key):
		return false
	# A second cast before the upswing can send the player straight into a
	# ledge. Check a capsule along the requested lane with room for a dip.
	var lane: Vector3 = view*_high.DIRECTIONS[key].normalized()
	var speed := hero.velocity.dot(lane)
	return speed>7. and hero.test_move(hero.global_transform,lane*minf(20.,speed*1.25)-Vector3.UP)


func _quick_cast(view: Basis, movement: Vector3) -> void:
	# A reel held before a quick cast must return to neutral. Otherwise
	# it can shorten a new swing or cancel the recovery lift.
	_pressed.erase(KEY_Q)
	_pressed.erase(KEY_E)
	var key := _quick_pending
	_quick_pending = KEY_NONE
	var hero := player as Climber
	var nearby := _low_handoff(hero,key,view)
	var pull := Climber.Pull.NORMAL
	if nearby:
		pull = Climber.Pull.WINCH
	elif hero.hooked:
		pull = Climber.Pull.TRANSFER if key==KEY_W else Climber.Pull.DIRECT
	# Judge a direction press as a tap. Movement held before the cast
	# already steers on the first tick.
	if _tap_direction==key and _local_move==KEYS[key]:
		movement = Vector3.ZERO
	var point := _high.directed(self,key,view,pull,movement)
	if not point.is_finite():
		# A failed switch must never drop a good rope.
		_tap_direction = KEY_NONE
		quick_miss = .85
		return
	cancel_grip()
	quick_key = key
	quick_miss = .0
	quick_hook = true
	_climb_to = minf(point.y-3.5,.5) if key==KEY_F else -INF
	if nearby:
		_climb_to = _high.winch_top(hero,point)
	aim_point = point
	can_grapple = true
	var axis := Vector3.ZERO
	if aim_help and key==KEY_W and pull==Climber.Pull.NORMAL:
		axis = _high.straight_axis(hero,point,pull,view*Vector3.FORWARD,movement)
	hero.launch_hook(point,pull)
	hero.recovering = key==KEY_F and hero.position.y<=.5
	hero.cast_axis = axis
	grappled.emit(point)


func _heading() -> float:
	if free_look:
		return _held_yaw
	# Use the requested view before obstacle framing and include this tick's
	# input. Chase composes the shoulder camera after the capsule has moved.
	return _chase.control_heading() if _chase else _camera.global_rotation.y


func held_movement() -> Vector3:
	return Basis(Vector3.UP,_heading())*_local_move


func _braking() -> bool:
	return _brake_held or (controller and controller.brake_held)


func _jump_from_rope(hero: Climber, movement: Vector3):
	hero.jump_from_rope(movement)
	# A held cast cannot undo the jump. Require a fresh press on each
	# device, even if several bindings were holding the same line.
	_disarm_quick()
	_grapple_keys = 0
	_hook_held = false
	if controller:
		controller.release_swing()


func _movement() -> Vector3:
	var wish := Vector3.ZERO
	for key in KEYS:
		if _pressed.has(key):
			wish += KEYS[key]
	if controller and wish==Vector3.ZERO:
		return controller.move
	return wish.normalized()


func _control(delta: float) -> void:
	var hero := player as Climber
	if _reset:
		recalled = true
		_eliminate(player,null)
		return
	var heading := _heading()
	var view := Basis(Vector3.UP,heading)
	_local_move = _movement()
	var movement := view*_local_move
	var dash := Vector3.ZERO
	# A tap just before the meter fills waits for the actual cooldown.
	# Keep the requested direction. Assist still checks sight at launch.
	if _dash_requested and hero.dash_cooldown<=delta+DASH_BUFFER:
		var wish := view*_dash_move if _dash_move!=Vector3.ZERO else movement
		_dash_neutral = wish==Vector3.ZERO
		_queued_dash = view*Vector3.FORWARD if _dash_neutral else wish.normalized()
	_dash_move = Vector3.ZERO
	if _queued_dash!=Vector3.ZERO and hero.dash_cooldown<=delta:
		dash = _queued_dash
		_queued_dash = Vector3.ZERO
		if aim_help:
			dash = _dash_towards(dash,_dash_neutral)
		dash_direction = dash
		dashed.emit(0)
	quick_miss = maxf(.0,quick_miss-delta)
	# A direction pressed with jump is air steering, even when the quick
	# cast modifier is still down. Leave the original rope before a recast.
	var jumping_off := _jump and hero.hooked
	if jumping_off:
		_jump_from_rope(hero,movement)
	elif _quick_pending!=KEY_NONE:
		_quick_cast(Basis.IDENTITY if intro>.0 else view,movement)
	var holding: bool = quick_hook or _hook_held or (controller and controller.swing)
	_active = _active or movement!=Vector3.ZERO or _jump or holding or _dash_requested
	# Don't lose a fast release and recast between physics ticks. Switching
	# bindings while continuously holding the same line still preserves it.
	if _released_hook and holding and not quick_hook and can_grapple:
		hero.let_go(true)
	_released_hook = false
	if holding and not hero.hooked and can_grapple:
		hero.launch_hook(aim_point)
		grappled.emit(aim_point)
	elif not holding:
		hero.let_go(true)
	# A short cast selects wood without also nudging the arc. Preserve
	# steering that was already held when casting.
	hero.steer_after_tap = Vector3.ZERO
	var tapping := quick_hook and _tap_direction==quick_key and hero.hang_time<Climber.CAST_TAP
	if tapping and _local_move==KEYS[_tap_direction]:
		hero.steer_after_tap = movement
		movement = Vector3.ZERO
	if _wheel!=.0:
		hero.cast_axis = Vector3.ZERO
		hero.reel(_wheel)
	var wind := float(_pressed.has(KEY_E)) - float(_pressed.has(KEY_Q))
	if controller and wind==0.:
		wind = controller.wind
	reel_input = wind
	# A crest over empty air can lead straight back to a brace. Wait for
	# footing or a line short enough to keep the whole swing above deck.
	if hero.recovering:
		var landed := hero.grounded and hero.position.y>=-hero.floor_snap_length
		var clear := hero.position.y>=.0 and hero.anchor.y-hero.rope_length>=Actor.CHEST_OFFSET.y
		if not quick_hook or landed or clear or wind>.0 or _wheel>.0:
			hero.recovering = false
	# Either reel direction stops automatic take-up. Only paying out
	# also cancels the turn around a brace.
	if hero.position.y>=_climb_to or hero.rope_length<3.5 or wind!=.0 or _wheel!=.0:
		_climb_to = -INF
	else:
		# Arrest a fall immediately, then ease into climbing. If already
		# moving in, keep up with the runner so slack cannot snap taut later.
		var inward := hero.velocity.dot(hero.chest().direction_to(hero.anchor))
		wind = -maxf(smoothstep(.0,.16,hero.hang_time),minf(1.,inward/Actor.REEL_SPEED))
	# Keep an entire tap between physics ticks, including S + jump.
	if _drop_requested:
		hero.grip.request_drop()
		_drop_requested = false
	var jump := hero.jump_input(delta,_jump and not jumping_off,_jump_held(),_braking())
	# Only deliberate horizontal look steers a swing. Camera tracking, pitch
	# and obstruction avoidance must never supply a turn or a forward push.
	if hero.hooked and hero.hang_time>.0 and not free_look and _chase and dash==Vector3.ZERO:
		hero.swing_turn = clampf(hero.swing_turn+_chase.look_turn()-_free_turn,-PI,PI)
	else:
		hero.swing_turn = .0
	_free_turn = .0
	var climb := Vector2(_local_move.x,-_local_move.z)
	if jump and absf(climb.x)<=Climber.SurfaceGrip.SHIMMY_INPUT:
		climb.x = _jump_side
	_jump_side = .0
	hero.dive_held = _dive_held or (controller and controller.dive_held)
	hero.player_step(delta,movement,climb,jump,dash,wind,_wheel!=.0)
	dash_direction = Vector3.ZERO
	if intro<=.0 and hero.grip.mode==Climber.SurfaceGrip.Mode.FREE:
		hero.rotation.y = heading
	_active = _active or hero.grip.mode!=Climber.SurfaceGrip.Mode.FREE


func _dash_towards(direction: Vector3, free := false) -> Vector3:
	var best := (.29 if free else .78) if lock_index>0 else .93
	var aim := direction
	for i in range(1,actors.size()):
		if lock_index>0 and i!=lock_index:
			continue
		var other := actors[i]
		var line := other.chest()-player.chest()
		if (other.dead or other.protection>.33 or not clear_view[i] or
				line.length()>15. or absf(line.y)>5. or _ray(player.chest(),other.chest())):
			continue
		var match_dir := direction.dot(line.normalized())
		if match_dir>best:
			best = match_dir
			if lock_index>0:
				aim = direction.slerp(_intercept(line,other),.96 if free else .84)
			else:
				var lead := line + other.velocity.limit_length(15.)*minf(.28,line.length()*.031)
				lead.y = clampf(lead.y,.0,lead.length()*.31)
				aim = direction.slerp(lead.normalized(),.65)
	return aim


func _intercept(line: Vector3, other: Actor) -> Vector3:
	# The dash adds an impulse. Aim that impulse once at launch, accounting
	# for speed already carried into it from a swing. Rivals can still dodge.
	var forward := line.normalized()
	var speed := 2.*player.run_speed-other.velocity.dot(forward)
	var eta := clampf(line.length()/maxf(15.,speed),.04,.55)
	var lead := line+other.velocity.limit_length(19.)*eta
	if other.grounded:
		lead.y += .5*Actor.GRAVITY*eta*eta
	lead -= (player.velocity*eta).limit_length(line.length()*.72)
	var span := maxf(.1,Vector2(lead.x,lead.z).length())
	var dive := not player.grounded and line.y<-.9
	lead.y = clampf(lead.y,-.52*span if dive else .0,.51*span)
	# As we descend toward a lower deck, avoid turning a level dash into
	# a jump. Leave the player in charge of the release and approach angle.
	if dive and player.velocity.y<.0:
		lead.y = minf(lead.y,-.05*span)
	if lead.dot(line)<=.0:
		return forward
	return forward.slerp(lead.normalized(),minf(1.,.58/maxf(.001,forward.angle_to(lead))))


# Reward a full run past the fork. Merely weaving around the middle or
# respawning on the other side should never flash the lighting.
func _cross_grove() -> void:
	var p := player.position
	if p.y < -9. or absf(p.x)>21.:
		return
	if _bank!=0. and p.z*_bank < -3.:
		_bank = 0.
		if elapsed>=_next_shift:
			_next_shift = elapsed+7.
			_grove.cycle_sky()
			shifted.emit()
	if absf(p.z)>=13.:
		_bank = signf(p.z)


func _respawn(i: int) -> void:
	if i==0:
		recalled = false
		_bank = 0.
	var safe := i
	var best := -INF
	for j in _grove.spawn_points.size():
		var p := _grove.spawn_points[j]
		var near := 11.
		for other in actors:
			if not other.dead:
				near = minf(near,p.distance_to(other.position))
		var weight := near+(1.25 if j==i else 0.)
		if weight>best:
			best = weight
			safe = j
	actors[i].spawn(_grove.spawn_points[safe]+Vector3.UP*.15)
	_brains[i] = Brain.new()
	_brains[i].wait = .43
	restored.emit(i)


static func deflect(impulse: Vector3, separation: Vector3) -> Vector3:
	# Turn glancing hits toward the contact normal without adding horizontal energy.
	var flat := Vector3(impulse.x,.0,impulse.z)
	var normal := Vector3(separation.x,.0,separation.z)
	if normal.length_squared()<.04 or normal.dot(flat)<=.0:
		return impulse
	var angle := clampf(flat.signed_angle_to(normal,Vector3.UP),-.62,.62)
	return impulse.rotated(Vector3.UP,angle*.79)


func _eliminate(victim: Actor, scorer: Actor) -> void:
	if state!=ACTIVE or victim.dead:
		return
	var v := actors.find(victim)
	var w := actors.find(scorer) if scorer else -1
	if v==0 and scorer:
		# The hit transfers momentum. Show the speeds that decided it.
		last_speeds = Vector2(scorer.velocity.length(),victim.velocity.length())
	super(victim,scorer)
	if scorer:
		# Transfer forward momentum on a planted hit. Separate the pair as the defender lifts.
		victim.velocity *= Vector3(1.25,1.,1.25)
		if not victim.grounded:
			victim.velocity = deflect(victim.velocity,victim.position-scorer.position)
		scorer.velocity *= Vector3(.79,1.,.79)
		(scorer as Climber).confirm_hit()
	falls[v] += 1
	chains[v] = 0
	if w!=-1:
		scores[w] += 1
		chains[w] += 1
		record = maxi(record,chains[0])
	if victim==player:
		last_hit = w
	elif v==lock_index:
		# Keep the target through impact so a held trigger cannot snap to a rival behind.
		lock_index = -1
		_break_lock = .54
	scored.emit(w,v,victim.chest())
	if w!=-1 and target>0 and scores[w]>=target:
		winner = w
		state = SETTLE
		release_inputs()
		for a in actors:
			a.hooked = false


func _bump(a: Actor,b: Actor):
	if (a==player or b==player) and (player as Climber).grip.mode!=Climber.SurfaceGrip.Mode.FREE:
		(player as Climber).grip.release()
	(a as Climber).stagger = 1.
	(b as Climber).stagger = 1.
	bounced.emit((a.chest()+b.chest())*.5)


func _podium():
	state = WON
	for i in actors.size():
		actors[i].spawn(_grove.spawn_points[i if i!=winner else 0]+Vector3.UP*.075)
		actors[i].visible = i==winner
		actors[i].protection = .0
	var champ := actors[winner]
	champ.rotation.y = PORTRAIT
	champ.reset_physics_interpolation()
	finished.emit()


func _nearest(at: Vector3) -> int:
	var best := INF
	var result := 0
	for i in _grove.spawn_points.size():
		var gap := (at-_grove.spawn_points[i])*Vector3(1,.125,1)
		if gap.length_squared()<best:
			best = gap.length_squared()
			result = i
	return result


func _quarry(i: int) -> int:
	var seeker := actors[i]
	var best := INF
	var picked := -1
	for j in actors.size():
		var target_runner := actors[j]
		if i==j or target_runner.dead or target_runner.position.y < -6.:
			continue
		# The two climbers on the split fork open into separate gaps.
		# Otherwise they can trade a point before either has swung.
		if elapsed<1.5 and i>=2 and j>=2 and _brains[i].hops==0:
			continue
		var value := seeker.position.distance_to(target_runner.position)
		if target_runner.protection>.0:
			value += 13.
		if j==0:
			value -= [0.,4.,5.5][difficulty]
		if difficulty==2:
			for k in range(1,actors.size()):
				if k!=i and not actors[k].dead and _brains[k].flying and _brains[k].target==j:
					value += 7.
		if scores[j]>scores[i]:
			value -= 2.
		value += bot_random.randf_range(-1.4,1.4)
		if value<best:
			best = value
			picked = j
	return picked


func _choose_landing(i: int, brain: Brain):
	var runner := actors[i]
	var best := INF
	var chase := _grove.spawn_points[0]
	if brain.target >= 0:
		var foe := actors[brain.target]
		chase = foe.position+foe.velocity.limit_length(12.)*.35
	var index := _nearest(runner.position)
	for j in _grove.spawn_points.size():
		if j==index:
			continue
		var dest := _grove.spawn_points[j]
		var dist := runner.position.distance_to(dest)
		if dist>31.:
			continue
		# Cross a gap when possible, rather than shuttling between two
		# branches of the same oak directly above and below one another.
		var short := maxf(0.,12.-dist)
		var value := dest.distance_to(chase)+dist*.19+short+bot_random.randf_range(.0,4.)
		if value<best:
			best = value
			brain.pad = j
	if best==INF:
		brain.pad = index
	var d := _grove.spawn_points[brain.pad]
	brain.goal = d+(chase-d).limit_length(1.15)*Vector3(1,0,1)
	brain.goal += Vector3(bot_random.randf_range(-.5,.5),0,bot_random.randf_range(-.5,.5))


# Score boughs by their distance from a useful pivot along the flight.
# A falling runner needs a high line close by before attempting to cross.
func _cast_towards(runner: Climber, brain: Brain, dest: Vector3, rescue: bool) -> bool:
	var origin := runner.chest()
	var pivot := origin.lerp(dest,.32 if rescue else .58)
	var best := INF
	var selected := Vector3.INF
	for hint in _grove.anchors:
		var rise := hint.y-origin.y
		if rise<2. or hint.distance_to(origin)>Actor.MAX_ROPE:
			continue
		var flat := (hint-pivot).slide(Vector3.UP).length()
		var low := maxf(.0,dest.y+7.-hint.y)
		var grade := flat+low*1.6+absf(rise-13.)*.27
		if grade>=best:
			continue
		var grip := bark_grip(origin,hint)
		if not grip.is_finite():
			continue
		best = grade
		selected = grip
	brain.next_cast = _time+.24
	if not selected.is_finite():
		return false
	runner.launch_hook(selected)
	return true


func _jump_to(i: int, brain: Brain):
	var runner := actors[i] as Climber
	brain.hops += 1
	brain.flying = true
	brain.elapsed = 0.
	brain.interception = false
	_choose_landing(i,brain)
	if _time>=_next_intercept and brain.target>=0:
		var foe := actors[brain.target]
		var crossing := foe.position+foe.velocity.limit_length(17.)*.48
		if (not foe.grounded and foe.protection<.24 and runner.position.distance_to(crossing)<29.
				and _cast_towards(runner,brain,crossing,false)):
			brain.interception = true
			_next_intercept = _time+2.25
			return
	_cast_towards(runner,brain,brain.goal,false)


# Fix the target at windup so the player can dodge the dive.
func _dive(i: int, brain: Brain, bot: Climber, dt: float) -> bool:
	if brain.dive.is_finite():
		brain.charge = maxf(.0,brain.charge-dt)
		bot.warn = clampf(1.-brain.charge/brain.period,.01,1.)
		var goal := brain.dive-bot.position
		var strike := Vector3.ZERO
		if brain.charge<=.0 or actors[brain.target].dead:
			var eta := clampf(goal.length()/(bot.run_speed*2.),.03,.41)
			var lead := goal-bot.velocity.limit_length(14.)*eta
			lead.y += .5*Actor.GRAVITY*eta*eta
			var flat := Vector2(lead.x,lead.z).length()
			lead.y = clampf(lead.y,-.52*flat if not bot.grounded else .0,.51*flat)
			if not actors[brain.target].dead and lead.dot(goal)>.0 and goal.length()<13.:
				strike = lead.normalized()
				_attack(i,brain)
			brain.charge = .0
			brain.dive = Vector3.INF
			brain.last_attack = _time
		bot.step(dt,Vector3.ZERO,false,strike,.0)
		return true
	if (not brain.flying or brain.interception or brain.elapsed<.26 or bot.grounded
			or bot.dash_cooldown>.0 or bot.protection>.34 or _time<_next_charge
			or _time-brain.last_attack<1.84 or bot.velocity.y< -6.):
		return false
	var foe := actors[brain.target] if brain.target>=0 else null
	if not foe or foe.dead or foe.protection>.28 or not foe.grounded:
		return false
	var gap := foe.position-bot.position
	var radius := gap.length()
	if radius<6.4 or radius>14.8 or gap.dot(bot.velocity)<.0:
		return false
	var delay := .36
	var dive := foe.position+foe.velocity.limit_length(6.)*.36
	var away := dive-bot.position-bot.velocity*delay
	away.y += .5*Actor.GRAVITY*delay*delay
	if absf(away.y)>4.1 or away.length()>11.8 or _ray(bot.chest(),foe.chest()):
		return false
	brain.charge = delay
	brain.period = delay
	brain.dive = dive
	bot.let_go()
	bot.warn = .01
	_next_charge = _time+.51
	if brain.target==0:
		warning.emit(i)
	bot.step(dt,Vector3.ZERO,false,Vector3.ZERO,.0)
	return true


# A travel dash has no attack windup. Wait when it would start at
# point-blank range and convert a losing collision into a surprise KO.
func _clear_to_dash(bot: Climber, heading: Vector3) -> bool:
	for other in actors:
		if other==bot or other.dead or maxf(other.protection,bot.protection)>.14:
			continue
		var toward := other.chest()-bot.chest()
		if toward.length_squared()>4.8*4.8 or heading.dot(toward)<.0:
			continue
		var closing := heading*(bot.run_speed*2.)-other.velocity
		var soon := Geometry3D.get_closest_point_to_segment(toward,Vector3.ZERO,closing*.14)
		var miss := toward-soon
		miss.y = move_toward(miss.y,.0,1.19)
		if miss.length_squared()<1.45*1.45:
			return false
	return true


func _pilot(i: int, dt: float) -> void:
	var bot := actors[i] as Climber
	var brain := _brains[i]
	if not _active or state!=ACTIVE or _grove.practice:
		bot.step(dt,Vector3.ZERO,false,Vector3.ZERO,0.)
		return
	var wish := Vector3.ZERO
	var dash := Vector3.ZERO
	var jump := false
	var reel := 0.
	brain.elapsed += dt
	bot.warn = 0.
	if difficulty==2 and _dive(i,brain,bot,dt):
		return
	if brain.flying and bot.grounded and brain.elapsed>.26:
		bot.let_go()
		brain.flying = false
		brain.interception = false
		brain.wait = bot_random.randf_range(.24,.76)
		brain.elapsed = 0.
	if not brain.flying:
		brain.wait -= dt
		if brain.charge>0.:
			brain.charge = maxf(.0,brain.charge-dt)
			bot.warn = clampf(1.-brain.charge/brain.period,.01,1.)
			var line := brain.goal-bot.position
			line.y = 0.
			bot.rotation.y = lerp_angle(bot.rotation.y,atan2(-line.x,-line.z),1.-exp(-14.*dt))
			if brain.charge==.0:
				dash = line.normalized()
				_attack(i,brain)
				brain.last_attack = _time
				brain.wait = .4
		elif not bot.grounded and bot.air_time>.21:
			brain.flying = true
			brain.elapsed = .0
			brain.pad = _nearest(bot.position+bot.velocity*.43)
			brain.goal = _grove.spawn_points[brain.pad]
		elif brain.wait<=.0 and bot.grounded:
			brain.target = _quarry(i)
			var within := false
			if brain.target >= 0:
				var foe := actors[brain.target]
				var gap := foe.position-bot.position
				within = (gap.length()<10.5 and absf(gap.y)<2.6 and foe.protection<.24 and
						_ray(bot.chest(),foe.chest()).is_empty())
				if within and _time-brain.last_attack>1.84 and _time>=_next_charge:
					brain.goal = foe.position+foe.velocity.limit_length(6.)*.155
					brain.period = [1.,.69,.46][difficulty]
					brain.charge = brain.period
					bot.warn = .01
					_next_charge = _time+.45
					if brain.target==0:
						warning.emit(i)
				elif within:
					brain.wait = .14
					wish = gap.cross(Vector3.UP).normalized()
			# Bram guards the far deck and counters an approach. He gives chase sooner
			# on higher difficulties.
			if not within and i==1 and brain.hops==0 and elapsed<[4.1,3.12,1.75][difficulty]:
				brain.wait = .073
				if brain.target>=0:
					var line := actors[brain.target].position-bot.position
					bot.rotation.y = lerp_angle(bot.rotation.y,atan2(-line.x,-line.z),.3)
			elif not within:
				jump = true
				_jump_to(i,brain)
		elif bot.grounded:
			var home := _grove.spawn_points[_nearest(bot.position)]
			if bot.position.distance_to(home)>2.4:
				wish = (home-bot.position).normalized()
	if brain.flying:
		if brain.interception:
			# A rival knocked out mid-flight can lure the guard off the deck.
			if brain.target<0 or actors[brain.target].dead:
				brain.target = _quarry(i)
			if brain.elapsed<1.56 and brain.target>=0 and bot.hooked:
				var quarry := actors[brain.target]
				var toward := quarry.position+quarry.velocity*.32-bot.position
				wish = (toward*Vector3(1,0,1)).normalized()
				bot.step(dt,wish,jump,Vector3.ZERO,-.12)
				return
			bot.let_go()
			brain.interception = false
			brain.pad = _nearest(bot.position+bot.velocity*.61)
			brain.goal = _grove.spawn_points[brain.pad]
			brain.elapsed = 0.
		var gap := (brain.goal-bot.position)*Vector3(1,0,1)
		var height := bot.position.y-brain.goal.y
		var lead := gap - bot.velocity*Vector3(.22,0,.22)
		wish = lead.limit_length(1.)
		if bot.hooked:
			reel = -1. if height<-.45 and bot.velocity.y<3. else .0
			var rise := (bot.velocity.y + sqrt(maxf(0.,bot.velocity.y**2+2.*Actor.GRAVITY*height)))/Actor.GRAVITY
			var landing := gap-bot.velocity.slide(Vector3.UP)*rise
			if ((height>.42 and (landing.length()<4.2 or gap.length()<3.6)) or
					bot.hang_time>2.18 or bot.rope_length<1.7):
				bot.let_go()
				brain.next_cast = _time+.24
		if not bot.hooked and height<-.7 and _time>=brain.next_cast and brain.elapsed<5.:
			_cast_towards(bot,brain,brain.goal,true)
		if (not bot.hooked and bot.dash_cooldown==0. and brain.elapsed>.46 and
				gap.length()>5.4 and bot.velocity.y<.0 and height<1.3 and _clear_to_dash(bot,gap.normalized())):
			dash = gap.normalized()
			dashed.emit(i)
	bot.step(dt,wish,jump,dash,reel)
