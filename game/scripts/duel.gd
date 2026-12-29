extends "res://scripts/duel_aim.gd"

const Bots := preload("res://scripts/duel_bots.gd")

signal scored(winner: int, victim: int, at: Vector3)
signal restored(index: int)
signal practice_reset
signal shifted
signal finished
signal bounced(at: Vector3)
const SETTLE := 2
const VICTORY_HOLD := 1.18
const WON := 3
const DASH_BUFFER := 4./60.
const PORTRAIT := PI-.704
const TINTS := [Color("ace1bc"), Color("7ec3f0"), Color("f0bd79"), Color("ef8391")]
const ROUND_TARGETS := [5,10,0,100]
const DEFAULT_TARGET := 100
var target := DEFAULT_TARGET
var controller
var bindings := ArenaKeys.new()
var free_look := false
var _held_yaw := .0
var _free_turn := .0
var _quick_held := false
var _quick_armed := false
var _chase
var falls: Array[int] = [0,0,0,0]
var chains: Array[int] = [0,0,0,0]
var record := 0
var winner := -1
var last_hit := -1
var last_speeds := Vector2.ZERO
var recalled := false
var started := false
var lock_key := false
var _blind := 0.
var _break_lock := 0.
var peak_speed := .0
var _grapple_keys := 0
var _released_hook := false
var keyboard_hook := false
var reel_input := .0
var dash_direction := Vector3.ZERO
var _brake_held := false
var _dive_held := false
var _drop_requested := false
var _jump_side := .0
var _dash_move := Vector3.ZERO
var _queued_dash := Vector3.ZERO
var _dash_neutral := false
var _round_end := .0
var _bank := 0.
var _next_shift := 0.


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


func note_jump():
	if (player as Climber).grip.mode==Climber.SurfaceGrip.Mode.LEDGE:
		_jump_side = _movement().x


func note_dash():
	_dash_move = _movement()


func release_binding(key: Vector2i):
	if key==bindings.free_look and free_look:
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
				if _reset and _pressed.has(KEY_R):
					_reset = false
					_quick_pending = KEY_R
				else:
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
						_pressed[code] = true
						return
					note_jump()
		if not event.pressed and code==_tap_direction:
			_tap_direction = KEY_NONE
		if event.pressed and _quick_held:
			if code in [KEY_Q,KEY_E,KEY_R,KEY_F]:
				if _quick_armed:
					_quick_pending = code
				return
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
	super(dt)
	started = _active
	if _active:
		intro = 0.
		_anticipate()
	_sightlines()
	if not player.dead:
		peak_speed = maxf(peak_speed,player.velocity.length())
		nearest_pad = _nearest(player.position)
		if started and state==ACTIVE and not _grove.practice and _grove.changes_sky:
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


func _heading() -> float:
	if free_look:
		return _held_yaw
	return _chase.control_heading() if _chase else _camera.global_rotation.y


func held_movement() -> Vector3:
	return Basis(Vector3.UP,_heading())*_local_move


func _braking() -> bool:
	return _brake_held or (controller and controller.brake_held)


func _jump_from_rope(hero: Climber, movement: Vector3):
	hero.jump_from_rope(movement)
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
	var jumping_off := _jump and hero.hooked
	if jumping_off:
		_jump_from_rope(hero,movement)
	elif _quick_pending!=KEY_NONE:
		_quick_cast(Basis.IDENTITY if intro>.0 else view,movement)
	var holding: bool = quick_hook or _hook_held or (controller and controller.swing)
	_active = _active or movement!=Vector3.ZERO or _jump or holding or _dash_requested
	if _released_hook and holding and not quick_hook and can_grapple:
		hero.let_go(true)
	_released_hook = false
	if holding and not hero.hooked and can_grapple:
		hero.launch_hook(aim_point)
		grappled.emit(aim_point)
	elif not holding:
		hero.let_go(true)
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
	if hero.recovering:
		var landed := hero.grounded and hero.position.y>=-hero.floor_snap_length
		var clear := hero.position.y>=.0 and hero.anchor.y-hero.rope_length>=Actor.CHEST_OFFSET.y
		if not quick_hook or landed or clear or wind>.0 or _wheel>.0:
			hero.recovering = false
	if hero.position.y>=_climb_to or hero.rope_length<3.5 or wind!=.0 or _wheel!=.0:
		_climb_to = -INF
	else:
		var inward := hero.velocity.dot(hero.chest().direction_to(hero.anchor))
		wind = -maxf(smoothstep(.0,.16,hero.hang_time),minf(1.,inward/Actor.REEL_SPEED))
	if _drop_requested:
		hero.grip.request_drop()
		_drop_requested = false
	var jump := hero.jump_input(delta,_jump and not jumping_off,_jump_held(),_braking())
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
	for j in _grove.start_count():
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
		last_speeds = Vector2(scorer.velocity.length(),victim.velocity.length())
	super(victim,scorer)
	if scorer:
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
	(a as Climber).interrupt_stride()
	(b as Climber).interrupt_stride()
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


func _pilot(i: int, dt: float) -> void:
	Bots.pilot(self,i,dt)
