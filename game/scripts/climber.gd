extends "res://scripts/climber_contact.gd"

const Arsenal := preload("res://scripts/arsenal.gd")
const RopeContact := preload("res://scripts/rope_contact.gd")
var kit := Arsenal.new()
var cast_origin := Vector3.INF
var bends := RopeContact.new()

const LANDING_SPEED := 4.
const CAST_TAP := .20
const TRANSFER_PULL := 72.
const TRANSFER_TUG := 1.5
enum Pull { NORMAL, TRANSFER, DIRECT, WINCH }
var warn := 0.
var stagger := 0.
var air_time := 0.
var diving: bool:
	get:
		return (dive_held and velocity.y<.0 and not (hooked or grounded or dead or air_braking)
				and grip.mode==SurfaceGrip.Mode.FREE)
var last_floor := Vector3.ZERO
var strike_point := Vector3.INF
var strike_eta := INF
var _landing_left := .0
var _landing_run := Vector3.ZERO
var _landing_downhill := Vector3.ZERO
var _pull_cooldown := 0.


func spawn(at: Vector3) -> void:
	if player_controlled:
		basis = Basis.IDENTITY
	super(at)
	cast_origin = Vector3.INF
	rope_loaded = false
	bends.clear()
	var armed := kit.enabled
	kit = Arsenal.new()
	kit.enabled = armed
	if armed:
		protection = Arsenal.SHIELD
	_sweep_velocity = Vector3.ZERO
	grip.reset()
	warn = 0.
	_steer = Vector3.ZERO
	steer_after_tap = Vector3.ZERO
	swing_turn = .0
	cast_axis = Vector3.ZERO
	stagger = 0.
	released = false
	good_release = false
	hang_time = 0.
	recovering = false
	_reel_block = .0
	_reel_exit = Vector3.INF
	_descended = false
	air_time = 0.
	_brake_capacity = tuning.brake_capacity
	air_brake_left = _brake_capacity
	dive_held = false
	_air_jump = true
	_exhausted = false
	_impact_normal = Vector3.ZERO
	_impact_wait = .0
	clear_jump()
	_end_stride()
	last_floor = at
	strike_point = Vector3.INF
	strike_eta = INF
	_brake_left = 0.
	_landing_left = .0
	_landing_run = Vector3.ZERO
	_landing_downhill = Vector3.ZERO
	_bark_normal = Vector3.ZERO
	_plant_left = 0.
	_pull_cooldown = 0.
	_pending_pull = 0.


func plan_launch(target_anchor: Vector3, incoming: Vector3, pull := Pull.NORMAL) -> Launch:
	incoming = stride_exit_velocity(incoming)
	if grip.mode!=SurfaceGrip.Mode.FREE:
		incoming = grip.normal*4.+Vector3.UP*3.
	var push_off := grounded or _coyote_time>0.
	var span := target_anchor-chest()
	var cast := _launch(span,incoming)
	if (pull==Pull.WINCH or _pull_cooldown>.0) and not push_off:
		cast.velocity = incoming
		if hooked and _pending_pull>.0 and rope_length>chest().distance_to(swing_pivot)+safe_margin:
			var line := span.normalized()
			var out := maxf(.0,-incoming.dot(line))
			cast.velocity += line*(out*.5)
			cast.rope_length = minf(MAX_ROPE,cast.rope_length+out/60.)
	elif (pull==Pull.TRANSFER or pull==Pull.DIRECT) and not push_off:
		var line := span.normalized()
		var inward := incoming.dot(line)
		var target := cast.velocity.dot(line)
		cast.pending_pull = maxf(.0,target-maxf(.0,inward)-TRANSFER_TUG)
		if pull==Pull.TRANSFER and inward<.0 and incoming.length()>=run_speed*.75:
			var load := line.y*GRAVITY+incoming.slide(line).length_squared()/cast.rope_length
			var radial := TRANSFER_PULL-load
			var out := -inward
			if load>.0:
				out = minf(out,radial*target/load)
			if radial>.0 and out>TRANSFER_TUG+TRANSFER_PULL/60.:
				var give := minf(MIN_ROPE,out*out/(2.*radial))
				cast.rope_length = minf(MAX_ROPE,cast.rope_length+give)
				cast.pending_pull = target+out
		cast.velocity -= line*cast.pending_pull
	if push_off and span.y>2.5:
		var along := span.slide(Vector3.UP)
		var stride := minf(12.5,along.length()*.92)
		var ahead := along.normalized()
		cast.velocity += ahead*clampf(stride-cast.velocity.dot(ahead),.0,5.8)
		cast.velocity.y = maxf(cast.velocity.y,lerpf(10.,12.25,smoothstep(3.,10.,span.y)))
		cast.velocity = cast.velocity.limit_length(SPEED_LIMIT)
		cast.lifted = true
	return cast


func current_anchor() -> Vector3:
	return bends.current_anchor(swing_pivot)


func near_anchor_or_pivot(point: Vector3, radius: float) -> bool:
	return hooked and (swing_pivot.distance_to(point)<radius or current_anchor().distance_to(point)<radius)


func let_go(pull_up := false) -> void:
	if hooked:
		super(pull_up)
		bends.clear()


func launch_hook(target_anchor: Vector3, pull := Pull.NORMAL) -> void:
	if dead:
		return
	bends.clear()
	kit.cancel_reload()
	var switching := pull!=Pull.NORMAL and hooked
	var cast := plan_launch(target_anchor,release_velocity() if switching else velocity,pull)
	if switching:
		let_go()
	if grip.mode!=SurfaceGrip.Mode.FREE:
		grip.release()
	clear_jump()
	_end_stride()
	cast_origin = chest()
	_attach(target_anchor,cast)
	_impact_wait = .0
	_air_jump = true
	_jump_buffer = .0
	cast_axis = Vector3.ZERO
	swing_turn = .0
	_pending_pull = cast.pending_pull
	_pull_cooldown = CAST_INTERVAL
	_brake_left = 0.
	_landing_left = .0
	_landing_run = Vector3.ZERO
	_landing_downhill = Vector3.ZERO
	_plant_left = 0.
	released = false
	good_release = false
	hang_time = .0
	recovering = false
	_reel_block = .0
	_reel_exit = Vector3.INF
	_descended = false


func player_step(dt: float, wish: Vector3, climb: Vector2, jump: bool, dash: Vector3, wind: float, wheeled := false):
	if grip.mode!=SurfaceGrip.Mode.FREE:
		if dash!=Vector3.ZERO and not (jump and grip.jumps_away(climb)):
			grip.release()
		elif grip.traverse(self,climb,jump,dt,tuning.climb_speed,solo):
			_sweep_velocity = Vector3.ZERO
			_steer = wish
			_pull_cooldown = maxf(.0,_pull_cooldown-dt)
			dash_cooldown = maxf(.0,dash_cooldown-dt)
			protection = maxf(.0,protection-dt)
			stagger = maxf(.0,stagger-dt/.30)
			if grounded:
				last_floor = position
				_coyote_time = .11
			return
		elif jump:
			launched.emit(Jump.WALL)
		jump = false
	step(dt,wish,jump,dash,wind,wheeled)
	grip.catch_contact(self,_sweep_velocity,wish,climb,dt,solo)
	if grip.mode!=SurfaceGrip.Mode.FREE:
		_end_stride()
		air_braking = false
		_air_jump = true
		_brake_left = .0
		_bark_normal = Vector3.ZERO
		_plant_left = .0
		_jump_buffer = .0
		_coyote_time = .0
		air_time = .0


func settle(dt: float) -> void:
	var flat := Vector3(velocity.x,.0,velocity.z)
	var brake := (_brake_left>.0 and flat.length_squared()>36. and _over_floor(global_position))
	step(dt,-flat.normalized() if brake else Vector3.ZERO,false,Vector3.ZERO,.0)


func step(dt: float, wish: Vector3, jump: bool, dash: Vector3, wind: float, wheeled := false) -> void:
	_impact_wait = maxf(.0,_impact_wait-dt)
	if _spring_face!=Vector3.ZERO and (_jump_age>=SurfaceGrip.SPRING_WINDOW or grounded
			or jump or dash!=Vector3.ZERO or stagger>.0 or dead):
		_spring_face = Vector3.ZERO
	if cast_axis!=Vector3.ZERO and (swing_turn!=.0 or wind!=.0 or dash!=Vector3.ZERO or air_braking
			or stagger>.0 or dead or (steer_after_tap==Vector3.ZERO and wish.dot(cast_axis)<.99)):
		cast_axis = Vector3.ZERO
	var slack := (hooked and player_controlled and wind==.0 and not wheeled and wish==Vector3.ZERO
			and _take_up==.0
			and _pending_pull==.0 and not air_braking and swing_turn==.0
			and _line_clear(global_position,dt))
	_pull_cooldown = maxf(.0,_pull_cooldown-dt)
	if _pending_pull>.0:
		if hooked and wind==.0 and dash==Vector3.ZERO:
			var gain := minf(_pending_pull,dt*TRANSFER_PULL)
			velocity += chest().direction_to(swing_pivot)*gain
			_pending_pull -= gain
		else:
			_pending_pull = .0
	var airborne := not grounded
	if _landing_left>.0 or _landing_downhill!=Vector3.ZERO:
		if airborne or dead or (hooked and not slack) or jump or _jump_buffer>dt or dash!=Vector3.ZERO or velocity.y>.0:
			_landing_left = .0
		elif _landing_downhill!=Vector3.ZERO:
			if wish==Vector3.ZERO and stagger<=.0 and velocity.length()<=LANDING_SPEED:
				velocity -= _landing_downhill*maxf(.0,velocity.dot(_landing_downhill))
				if hooked:
					velocity = velocity.move_toward(Vector3.ZERO,GRAVITY*dt)
		else:
			var extra := LANDING_TIME if _landing_run!=Vector3.ZERO else .0
			if _landing_left>extra or wish==Vector3.ZERO:
				var carry := smoothstep(.55,.95,wish.dot(_landing_run))
				var dip := .12*smoothstep(.0,LANDING_TIME,_landing_left-extra)
				var cap := lerpf(LANDING_SPEED,run_speed*(1.-dip),carry)
				var flat := velocity.slide(Vector3.UP).limit_length(cap)
				velocity.x = flat.x
				velocity.z = flat.z
				wish = wish.limit_length(cap/run_speed)
			_landing_left = maxf(.0,_landing_left-dt)
		_landing_downhill = Vector3.ZERO
	if _brake_left>0.:
		if dead or jump or dash!=Vector3.ZERO:
			_brake_left = .0
		else:
			var span := minf(dt,_brake_left)
			_brake_left -= span
			velocity = plant_velocity(global_position,velocity,wish,span)
	stagger = maxf(.0,stagger-dt/.30)
	hang_time = hang_time+dt if hooked else 0.
	_steer = wish
	var before := global_position
	var incoming := velocity
	var lifting := (player_controlled and hooked and (wind<.0 or recovering) and not air_braking
			and wish==Vector3.ZERO and dash==Vector3.ZERO and not wheeled)
	if not lifting:
		_reel_exit = Vector3.INF
		_reel_block = .0
	var resume_recovery := recovering and dash!=Vector3.ZERO
	if not hooked or resume_recovery:
		recovering = false
	if _stride_left>.0 and dash!=Vector3.ZERO and dash_cooldown<=dt:
		interrupt_stride()
	super(dt,wish,jump,dash,wind)
	if _stride_left>.0:
		_stride_left -= dt
		if _stride_left<.00001 or grounded or dead or is_on_ceiling():
			_end_stride()
	if resume_recovery and hooked:
		recovering = true
	if get_slide_collision_count()>0:
		cast_axis = Vector3.ZERO
		_spring_face = Vector3.ZERO
		swing_turn = .0
	if dash!=Vector3.ZERO:
		_plant_left = .0
	_tree_contact(dt,incoming)
	if lifting and not _reel_exit.is_finite():
		_free_reel(dt)
	if hooked and velocity.y<-.45:
		_descended = true
	if grounded and not dead:
		_air_jump = true
		air_braking = false
		if airborne and (not hooked or slack):
			if player_controlled:
				var flat := velocity.slide(Vector3.UP)
				var speed := flat.length()
				if air_time>=.16 and dash_cooldown<=DASH_PERIOD-.45:
					if speed>=run_speed*.75 and not hooked:
						_landing_run = _running_landing(flat,wish)
						_landing_left = LANDING_TIME*(2. if _landing_run!=Vector3.ZERO else 1.)
						if solo and _landing_run!=Vector3.ZERO:
							_landing_left = .0
					elif speed<=LANDING_SPEED and wish==Vector3.ZERO and get_floor_normal().y<STEEP_LANDING:
						var stopped := (_jump_buffer<=dt and stagger<=.0 and dash==Vector3.ZERO and velocity.y<=.0
								and incoming.slide(Vector3.UP).length()<=LANDING_SPEED and _stop_at_rim(before,dt))
						if stopped or not hooked:
							_landing_downhill = get_floor_normal().slide(Vector3.UP).normalized()
			elif air_time>.4 and dash==Vector3.ZERO and wish.dot(velocity)<.15:
				velocity = velocity.limit_length(12.3)
		air_time = 0.
		last_floor = position
	else:
		air_time += dt
