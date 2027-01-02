extends "res://scripts/duel_combat.gd"

const BotWeapons := preload("res://scripts/bot_weapons.gd")
var _shooters: Array[BotWeapons] = [null,null,null,null]
const Bots := preload("res://scripts/duel_bots.gd")
const TimeTrial := preload("res://scripts/time_trial.gd")

signal scored(winner: int, victim: int, at: Vector3)
signal restored(index: int)
signal coin_collected
signal practice_reset
signal shifted
signal finished
signal bounced(at: Vector3)
const SETTLE := 2
const VICTORY_HOLD := 1.18
const WON := 3
const DASH_BUFFER := 4./60.
const CAST_KEYS := {"grapple":KEY_F, "reel_in":KEY_Z, "reel_out":KEY_E, "high_cast":KEY_T}
const PORTRAIT := PI-.704
const TINTS := [Color("ace1bc"), Color("7ec3f0"), Color("f0bd79"), Color("ef8391")]
const ROUND_TARGETS := [5,10,20,100,0]
const DEFAULT_TARGET := 20
var trial: TimeTrial
var target := DEFAULT_TARGET
var controller
var bindings := ArenaKeys.new()
var free_look := false
var _held_yaw := .0
var _free_turn := .0
var _quick_held := false
var _quick_armed := false
var _chase
var chains: Array[int] = [0,0,0,0]
var record := 0
var winner := -1
var last_hit := -1
var last_speeds := Vector2.ZERO
var recalled := false
var started := false
var peak_speed := .0
var _grapple_keys := 0
var _released_hook := false
var keyboard_hook := true
var reel_input := .0
var dash_direction := Vector3.ZERO
var _brake_held := false
var _dive_held := false
var _drop_requested := false
var _jump_side := .0
var _dash_move := Vector3.ZERO
var _queued_dash := Vector3.ZERO
var _fire_sources := 0
var _aim_sources := 0
var _look_sources := 0
var _quick_sources := 0
var _aim_on_rope := false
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
	mode = "explore" if _grove.solo else "combat"
	state = READY
	_clear_round()
	for i in range(1,actors.size()):
		actors[i].hide()
	player.rotation.y = PORTRAIT
	player.reset_physics_interpolation()


func begin(goal: int, challenge: int, assist: bool, animate: bool):
	var walk_on := animate and state==READY and player.grounded
	var start_position := player.position
	target = goal
	difficulty = challenge
	aim_help = assist
	_clear_round()
	if mode=="trial":
		player.grounded = player.move_and_collide(Vector3.DOWN*.25)!=null
		player.reset_physics_interpolation()
		trial = TimeTrial.new(_grove)
		add_child(trial)
		trial.collected.connect(coin_collected.emit)
	intro = .71 if animate else .0
	state = ACTIVE
	for i in actors.size():
		_kit(i).enabled = not peaceful
		_kit(i).aim_dir = -actors[i].basis.z
	if animate:
		if walk_on:
			player.position = start_position
			player.grounded = true
		player.rotation.y = PORTRAIT
		player.reset_physics_interpolation()


func _clear_round(keep_course := false):
	if trial and not keep_course:
		remove_child(trial)
		trial.queue_free()
		trial = null
	release_inputs()
	_clear_combat()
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
	grapple_aim_point = _grove.spawn_points[2]
	target_anchor_index = -1
	recentering = false
	incoming = -1
	clear_view.fill(true)
	nearest_pad = 0
	low_recovery_time = .0
	recovery_blocked = false
	cancel_recovery_aim()
	for i in actors.size():
		_brains[i] = Brain.new()
		_shooters[i] = BotWeapons.new()
		var bot := _brains[i]
		bot.wait = [.0,.94,.18,.55][i]
		var runner := actors[i]
		runner.spawn(_grove.spawn_points[i]+Vector3.UP*.07)
		runner.protection = 0.
		(runner as Climber).solo = _grove.solo
		(runner as Climber).bends.surface = _grove.rope_surface
		_kit(i).enabled = false
		runner.visible = i==0 or not peaceful
		runner.run_speed = 12. if i==0 else [7.35,8.65,10.0][difficulty]


func _jump_held() -> bool:
	return _pressed.has(KEY_SPACE) or (controller and controller.jump_held)


func resume_inputs() -> void:
	for key in KEYS:
		if not Input.is_physical_key_pressed(key):
			_pressed.erase(key)
	for action in bindings.keys:
		if not ArenaKeys.held(bindings.keys[action]):
			release_binding(bindings.keys[action])
	_released_hook = false
	_clear_taps()
	_quick_pending = KEY_NONE
	_jump = false
	_dash_requested = false
	_reset = false
	_wheel = .0
	_fire_sources = 0
	_aim_sources = 0
	(player as Climber).kit.release_inputs()


func release_inputs() -> void:
	super()
	_local_move = Vector3.ZERO
	_clear_taps()
	if player:
		(player as Climber).clear_jump()
		(player as Climber).grip.reset()
	release_bindings()
	quick_miss = .0
	_released_hook = false


func _clear_taps():
	_drop_requested = false
	_jump_side = .0
	_dash_move = Vector3.ZERO
	_queued_dash = Vector3.ZERO


func release_bindings() -> void:
	for code in [KEY_SPACE,KEY_SHIFT,KEY_Z,KEY_E,KEY_T]:
		_pressed.erase(code)
	_brake_held = false
	_dive_held = false
	_grapple_keys = 0
	_hook_held = false
	free_look = false
	_aim_on_rope = false
	_free_turn = .0
	_fire_sources = 0
	_aim_sources = 0
	_look_sources = 0
	_quick_sources = 0
	if controller:
		controller.clear_actions()
	if player:
		(player as Climber).kit.release_inputs()
	_release_quick()


func _release_quick() -> void:
	_quick_held = false
	_disarm_quick()


func _disarm_quick() -> void:
	recast_target_anchor = Vector3.INF
	_next_update = .0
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


func _begin_quick():
	_quick_held = true
	_quick_armed = true
	for held_key in _pressed:
		if held_key==KEY_S and player.hooked:
			continue
		if KEYS.has(held_key) or (held_key in [KEY_Z,KEY_E,KEY_T] and _quick_pending==KEY_NONE):
			_quick_pending = held_key


func pad_cast(direction: Vector3):
	if not _quick_armed:
		return
	if absf(direction.x)>.45 and direction.z<-.45:
		_quick_pending = KEY_Z if direction.x<.0 else KEY_E
	elif absf(direction.x)>absf(direction.z):
		_quick_pending = KEY_A if direction.x<.0 else KEY_D
	elif direction.z>.45:
		_quick_pending = KEY_S
	else:
		_quick_pending = KEY_W


func command(action: String, down: bool, pad := false):
	if peaceful and action not in ["quick_cast","free_look","recall"]:
		return
	var kit := (player as Climber).kit
	var bit := 2 if pad else 1
	match action:
		"fire":
			_fire_sources = _fire_sources|bit if down else _fire_sources&~bit
			kit.trigger(_fire_sources!=0)
		"aim":
			_aim_sources = _aim_sources|bit if down else _aim_sources&~bit
			kit.aim(_aim_sources!=0)
		"free_look":
			_look_sources = _look_sources|bit if down else _look_sources&~bit
			if not free_look and _look_sources!=0:
				_held_yaw = player.rotation.y
				(player as Climber).swing_turn = .0
			if free_look and _look_sources==0:
				_free_turn = _chase.look_turn() if _chase else .0
			free_look = _look_sources!=0
		"quick_cast":
			_quick_sources = _quick_sources|bit if down else _quick_sources&~bit
			if not _quick_held and _quick_sources!=0:
				_begin_quick()
			elif _quick_held and _quick_sources==0:
				_release_quick()
				note_hook_release()
		_:
			if not down:
				return
			match action:
				"reload": kit.reload()
				"rifle": kit.select(0)
				"laser": kit.select(1)
				"sword": kit.select(2)
				"previous": kit.select(kit.previous)
				"next": kit.cycle(1)
				"reverse": kit.cycle(-1)
				"recall": _reset = true


func _grapple(action: String, down: bool):
	var bit := 2 if action=="grapple" else 1
	var held := _grapple_keys!=0
	_grapple_keys = _grapple_keys|bit if down else _grapple_keys&~bit
	_hook_held = _grapple_keys!=0
	if held and not _hook_held:
		note_hook_release()
	if _hook_held:
		keyboard_hook = _grapple_keys==2


func release_binding(key: Vector2i):
	var action := bindings.action_for(key)
	match action:
		"grapple","grapple_alt": _grapple(action,false)
		"brake": _brake_held = false
		"dive": _dive_held = false
		"jump": _pressed.erase(KEY_SPACE)
		"sprint": _pressed.erase(KEY_SHIFT)
		"reel_in": _pressed.erase(KEY_Z)
		"reel_out": _pressed.erase(KEY_E)
		"high_cast": _pressed.erase(KEY_T)
		_: command(action,false)


func _unhandled_input(event: InputEvent) -> void:
	if state!=ACTIVE or player.dead or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	var key := ArenaKeys.physical(event)
	var code: Key = key.x
	if KEYS.has(code):
		if not event.is_pressed():
			_pressed.erase(code)
			if code==_tap_direction:
				_tap_direction = KEY_NONE
		elif not _pressed.has(code):
			_pressed[code] = true
			if code==KEY_S:
				_drop_requested = true
			if _quick_armed and not (code==KEY_S and player.hooked):
				_quick_pending = code
				_tap_direction = code
		return
	if not event.is_pressed():
		release_binding(key)
		return
	if _quick_held and quick_hook and -key.x in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_wheel += -2. if -key.x==MOUSE_BUTTON_WHEEL_UP else 2.
		return
	var action := bindings.action_for(key)
	if _quick_held and action in CAST_KEYS:
		if _quick_armed:
			_quick_pending = CAST_KEYS[action]
		return
	match action:
		"brake": _brake_held = true
		"dive": _dive_held = true
		"grapple","grapple_alt": _grapple(action,true)
		"jump":
			if not _jump_held():
				note_jump()
				_jump = true
			_pressed[KEY_SPACE] = true
		"sprint":
			if not _pressed.has(KEY_SHIFT):
				note_dash()
				_dash_requested = true
			_pressed[KEY_SHIFT] = true
		"reel_in","reel_out","high_cast": _pressed[CAST_KEYS[action]] = true
		_: command(action,true)


func _out_of_bounds(point: Vector3) -> bool:
	return not _grove.solo and Grove.out_of_bounds(point)


func _physics_process(dt: float) -> void:
	if not player:
		return
	if state==READY or state==WON:
		var index := winner if state==WON else 0
		actors[index].step(dt,Vector3.ZERO,false,Vector3.ZERO,0.)
		return
	if trial and not _reset and not trial.advance(dt):
		_jump = false
		_dash_requested = false
		_quick_pending = KEY_NONE
		_drop_requested = false
		_wheel = .0
		return
	if _grove.practice and (_reset or _grove.needs_reset(player.position)):
		if trial and not _reset:
			_clear_round(true)
		else:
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
	if trial and trial.remaining.is_empty():
		winner = 0
		release_inputs()
		_podium()
		return
	started = _active
	if _active:
		intro = 0.
		if not peaceful:
			_anticipate()
	if not peaceful:
		_sightlines()
	if not player.dead:
		peak_speed = maxf(peak_speed,player.velocity.length())
		nearest_pad = _nearest(player.position)
		if started and state==ACTIVE and not _grove.practice and _grove.changes_sky:
			_cross_grove()
	_climb(dt)


func finish_blend(duration: float) -> float:
	if state!=SETTLE:
		return 0.
	return smoothstep(VICTORY_HOLD-duration,VICTORY_HOLD,_round_end)


func preview_cast():
	if not aim_help or not quick_hook or not player.hooked or free_look:
		recast_target_anchor = Vector3.INF
		_next_update = .0
		return
	if elapsed<_next_update:
		return
	_next_update = elapsed+.08
	var hero := player as Climber
	var view := Basis(Vector3.UP,_heading())
	var pull := Climber.Pull.WINCH if _low_handoff(hero,KEY_W,view) else Climber.Pull.TRANSFER
	var steer := Vector3.ZERO if _local_move==KEYS[KEY_W] else view*_local_move
	recast_target_anchor = _anchor_search.directed(self,KEY_W,view,pull,steer)
	if recast_target_anchor.is_finite() and _camera.is_position_in_frustum(recast_target_anchor):
		var obstacle := _view_ray(_camera.global_position,recast_target_anchor)
		if obstacle and obstacle.position.distance_to(recast_target_anchor)>.16:
			recast_target_anchor = Vector3.INF


func _heading() -> float:
	if free_look or _aim_on_rope:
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


func _reel_axis() -> float:
	var wind := float(_pressed.has(KEY_E)) - float(_pressed.has(KEY_Z))
	if controller and wind==0.:
		wind = controller.wind
	return wind


func _control(delta: float) -> void:
	var hero := player as Climber
	if _reset:
		recalled = true
		_eliminate(player,null)
		return
	var firing := hero.kit.wants_fire()
	var detached := hero.hooked and (hero.kit.aiming or firing)
	if detached and not _aim_on_rope and not free_look:
		_held_yaw = hero.rotation.y
	_aim_on_rope = detached
	var sprinting: bool = _pressed.has(KEY_SHIFT) or (controller and controller.sprint_held)
	var heading := _heading()
	var view := Basis(Vector3.UP,heading)
	_local_move = _movement()
	var movement := view*_local_move
	var dash := Vector3.ZERO
	if _dash_requested and hero.dash_cooldown<=delta+DASH_BUFFER:
		var wish := view*_dash_move if _dash_move!=Vector3.ZERO else movement
		_queued_dash = view*Vector3.FORWARD if wish==Vector3.ZERO else wish.normalized()
	_dash_move = Vector3.ZERO
	if _queued_dash!=Vector3.ZERO and hero.dash_cooldown<=delta:
		dash = _queued_dash
		_queued_dash = Vector3.ZERO
		dash_direction = dash
		dashed.emit(0)
	hero.run_speed = 14.4 if sprinting and hero.grounded and not hero.hooked and dash==Vector3.ZERO else 12.
	quick_miss = maxf(.0,quick_miss-delta)
	var jumping_off := _jump and hero.hooked
	if jumping_off:
		_jump_from_rope(hero,movement)
	elif _quick_pending!=KEY_NONE:
		_quick_cast(Basis.IDENTITY if intro>.0 else view,movement)
	var holding: bool = quick_hook or _hook_held or (controller and controller.swing)
	_active = _active or movement!=Vector3.ZERO or _jump or holding or _dash_requested or firing
	if _released_hook and holding and not quick_hook and can_grapple:
		hero.let_go(true)
	_released_hook = false
	if holding and not hero.hooked and can_grapple:
		hero.launch_hook(target_anchor)
		grappled.emit(target_anchor)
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
	var wind := _reel_axis()
	reel_input = wind
	if hero.recovering:
		var landed := hero.grounded and hero.position.y>=-hero.floor_snap_length
		var clear := hero.position.y>=.0 and hero.swing_pivot.y-hero.rope_length>=Actor.CHEST_OFFSET.y
		if not quick_hook or landed or clear or wind>.0 or _wheel>.0:
			hero.recovering = false
	if hero.position.y>=_climb_to or hero.rope_length<3.5 or wind!=.0 or _wheel!=.0:
		_climb_to = -INF
	else:
		var inward := hero.velocity.dot(hero.chest().direction_to(hero.swing_pivot))
		wind = -maxf(smoothstep(.0,.16,hero.hang_time),minf(1.,inward/Actor.REEL_SPEED))
	if _drop_requested:
		hero.grip.request_drop()
		_drop_requested = false
	var jump := hero.jump_input(delta,_jump and not jumping_off,_jump_held(),_braking())
	if hero.hooked and hero.hang_time>.0 and not free_look and not detached and _chase and dash==Vector3.ZERO:
		hero.swing_turn = clampf(hero.swing_turn+_chase.look_turn()-_free_turn,-PI,PI)
	else:
		hero.swing_turn = .0
	_free_turn = .0
	var climb := Vector2(_local_move.x,-_local_move.z)
	if jump and absf(climb.x)<=Climber.SurfaceGrip.SHIMMY_INPUT:
		climb.x = _jump_side
	_jump_side = .0
	hero.dive_held = _dive_held or (controller and controller.dive_held)
	var start := hero.chest()
	hero.player_step(delta,movement,climb,jump,dash,wind,_wheel!=.0)
	if trial:
		trial.sweep(start,hero.chest())
	if hero.bends.surface and hero.hooked:
		hero.bends.guide(hero,start)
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
	_shooters[i] = BotWeapons.new()
	_reset_life(i)
	var safe := i
	var best_score := -INF
	for j in _grove.spawn_points.size():
		var p := _grove.spawn_points[j]+Actor.CHEST_OFFSET
		var near := 45.
		var sheltered := .0
		for other in actors:
			if not other.dead:
				near = minf(near,p.distance_to(other.chest()))
				if cover(p,other.chest()):
					sheltered += 4.
		var weight := near+sheltered+(1.25 if j==i else .0)
		if near<3.:
			weight -= 100.
		if weight>best_score:
			best_score = weight
			safe = j
	actors[i].spawn(_grove.spawn_points[safe]+Vector3.UP*.15)
	if _moving:
		actors[i].protection += _step
		_shield[i] = actors[i].protection
	_brains[i] = Brain.new()
	_brains[i].wait = .43
	restored.emit(i)


func _eliminate(victim: Actor, scorer: Actor) -> void:
	if state!=ACTIVE or victim.dead:
		return
	var v := actors.find(victim)
	var w := actors.find(scorer) if scorer else -1
	if _moving and not scorer and not peaceful:
		var fraction := 1.
		var current := victim.position
		var prior := current-victim.velocity*_step
		if current.y<Grove.FALL_LIMIT and prior.y>current.y:
			fraction = clampf(inverse_lerp(prior.y,current.y,Grove.FALL_LIMIT),.0,1.)
		_events.append(Contact.new(actors.size(),v,fraction,.0,Vector3.ZERO,current,"","fall"))
		return
	var ranger := victim as Climber
	var kit := ranger.kit
	var carry := ranger.release_velocity() if ranger.hooked else ranger.velocity
	if scorer:
		if v==0:
			last_speeds = _ram_speeds
		var direction := kit.hit_dir if kit.hit_left>.0 else scorer.chest().direction_to(victim.chest())
		carry += direction*(2.1+4.8*kit.hit_power)+Vector3.UP*1.7
		if w==0:
			kills += 1
	kit.hp = .0
	kit.stop()
	_emit_cues(v)
	ranger.grip.reset()
	ranger.clear_jump()
	ranger.tumble(carry)
	ranger.death_left = Arsenal.RESPAWN
	if v==0:
		release_inputs()
	_award_assists(v,w)
	falls[v] += 1
	chains[v] = 0
	if w!=-1:
		scores[w] += 1
		if _current_life(v,w):
			chains[w] += 1
			best[w] = maxi(best[w],chains[w])
			record = best[0]
	if victim==player:
		last_hit = w
	scored.emit(w,v,victim.chest())
	if w!=-1 and target>0 and scores[w]>=target:
		winner = w
		state = SETTLE
		release_inputs()
		for i in actors.size():
			actors[i].hooked = false
			_kit(i).stop()
			_emit_cues(i)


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
		_kit(i).enabled = false
	var champ := actors[winner]
	champ.rotation.y = PORTRAIT
	champ.reset_physics_interpolation()
	finished.emit()


func _pilot(i: int, dt: float) -> void:
	if peaceful:
		return
	var shooter := _shooters[i]
	shooter.update(self,i,dt)
	_kit(i).aim_dir = shooter.sight
	if shooter.hold(self,i,dt):
		return
	Bots.pilot(self,i,dt)
