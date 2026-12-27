extends "res://scripts/actor.gd"
## Adds landing brakes and animation cues to the shared capsule controller.

enum Jump { GROUND, AIR, ROPE, WALL }
signal launched(kind: int)
signal struck(point: Vector3, normal: Vector3, speed: float)

const BRAKE_WINDOW := .26
const BRAKE_ACCELERATION := 64.
const REACH_TO_FLOOR := 1.1
const LANDING_TIME := .15
const LANDING_SPEED := 4.
const STEEP_LANDING := .85 # About 32 degrees above horizontal.
const CAST_INTERVAL := .36
const CAST_TAP := .20
const TRANSFER_PULL := 72.
const TRANSFER_TUG := 1.5
# A quarter turn takes at least a quarter second, even on a mouse flick.
const SWING_TURN_RATE := TAU
const AIR_TURN_GAIN := 1.25
const AIR_REVERSE_GAIN := 1.5
const DIVE_ACCEL := 25.
const BRAKE_HOLD := .18
const RIM_TURN := .47
const SPRING_SPEED := 4.5
const SPRING_AHEAD := 2.5/60. # About one capsule radius at running speed.
const FlightSettings := preload("res://scripts/flight_settings.gd")
const Landing := preload("res://scripts/forest_landing.gd")
const SurfaceGrip := preload("res://scripts/surface_grip.gd")
enum Pull { NORMAL, TRANSFER, DIRECT, WINCH }

var warn := 0.
var player_controlled := false
var tuning := FlightSettings.new()
var grip := SurfaceGrip.new()
var _steer := Vector3.ZERO
var steer_after_tap := Vector3.ZERO
var swing_turn := .0
var cast_axis := Vector3.ZERO
var stagger := 0.
var released := false
var good_release := false
var hang_time := 0.
var air_time := 0.
var _brake_capacity := tuning.brake_capacity
var air_brake_left := _brake_capacity
var air_braking := false
var dive_held := false
var diving: bool:
	get:
		return (dive_held and velocity.y<.0 and not (hooked or grounded or dead or air_braking)
				and grip.mode==SurfaceGrip.Mode.FREE)
var _jump_age := -1.
var _jump_cut := INF
var _spring_face := Vector3.ZERO
var _air_jump := true
var _sweep_velocity := Vector3.ZERO
var _impact_normal := Vector3.ZERO
var _impact_wait := .0
var _exhausted := false
var last_floor := Vector3.ZERO
## The rig picks a limb using the attacker’s chest plus the predicted gap in metres.
var strike_point := Vector3.INF
var strike_eta := INF
var _descended := false
var _brake_left := 0.
var _landing_left := .0
var _landing_run := Vector3.ZERO
var _landing_downhill := Vector3.ZERO
var _bark_normal := Vector3.ZERO
var _plant_left := 0.
# A held rescue can settle back onto the truss after the initial lift.
var recovering := false
var _reel_mark := Vector3.ZERO
var _reel_exit := Vector3.INF
var _reel_block := .0
var _pull_cooldown := 0.
var _pending_pull := 0.


func spawn(at: Vector3) -> void:
	if player_controlled:
		# Reusing the previous yaw can change the capsule scale. Reset
		# before Actor sets facing and interpolation, leaving bots alone.
		basis = Basis.IDENTITY
	super(at)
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


func clear_jump():
	air_braking = false
	_jump_age = -1.
	_jump_cut = INF
	_spring_face = Vector3.ZERO


func sync_brake_capacity():
	# Keep the gauge at the same fraction when adjusting a live round.
	if _brake_capacity!=tuning.brake_capacity:
		air_brake_left = air_brake_left/_brake_capacity*tuning.brake_capacity
		_brake_capacity = tuning.brake_capacity


func _recharge(dt: float):
	air_brake_left = minf(_brake_capacity,air_brake_left+dt*tuning.brake_recharge)


# Spend one air jump on the press. A spent press still reaches Actor’s
# landing buffer, so a jump just before touchdown fires on the next step.
func jump_input(dt: float, pressed: bool, held: bool, brake := false) -> bool:
	if hooked:
		clear_jump()
		_brake(dt,brake)
		return false
	var gripping := grip.mode!=SurfaceGrip.Mode.FREE
	var jump := pressed
	if pressed:
		clear_jump()
		_jump_age = .0
		if grip.jump_after_drop(self):
			jump = false
			launched.emit(Jump.WALL)
		elif not gripping and not grounded and _coyote_time<=dt and _plant_left<=dt and _air_jump:
			# A quick second press still lifts. Never trim a faster launch.
			var rise := clampf(velocity.y+3.,JUMP_SPEED,JUMP_SPEED+GRAVITY*BRAKE_HOLD)
			velocity.y = maxf(velocity.y,rise)
			_air_jump = false
			jump = false
			launched.emit(Jump.AIR)
	if not held:
		# Releasing early trims only the extra rise of a rope jump.
		if _jump_cut!=INF:
			velocity.y = minf(velocity.y,_jump_cut)
		clear_jump()
	elif _jump_age>=.0:
		_jump_age += dt
		if _jump_age>=BRAKE_HOLD:
			_jump_cut = INF
	_brake(dt,brake or _jump_age>=BRAKE_HOLD)
	return jump


func _jump_from_ground() -> void:
	super()
	if player_controlled:
		launched.emit(Jump.GROUND)


func _brake(dt: float, requested: bool):
	if not requested:
		_exhausted = false
	air_braking = requested and not grounded and grip.mode==SurfaceGrip.Mode.FREE and not _exhausted and air_brake_left>.0
	if air_braking:
		air_brake_left = maxf(.0,air_brake_left-dt)
		# Don't pulse on and off as single ticks of charge come back.
		_exhausted = air_brake_left<.00001
		if _exhausted:
			air_brake_left = .0
	else:
		_recharge(dt)


func jump_from_rope(wish := Vector3.ZERO):
	# Leave the horizontal arc intact in open air. A recent impact gives
	# enough separation to clear the lip and steer back onto the branch.
	var out := grip.spring_normal(self)
	let_go()
	clear_jump()
	grip.reset()
	_jump_buffer = .0
	_coyote_time = .0
	steer_after_tap = Vector3.ZERO
	_jump_age = .0
	_jump_cut = maxf(velocity.y,JUMP_SPEED)
	velocity.y = maxf(velocity.y,JUMP_SPEED+GRAVITY*BRAKE_HOLD)
	# Allow immediate steering. Counter a held input into the bark just
	# enough to let the capsule rise past the edge before it comes back.
	var push := lerpf(SPRING_SPEED,8.,maxf(.0,-wish.dot(out)))
	velocity += out*maxf(.0,push-velocity.dot(out))
	# Guard a second encounter within a torso height of takeoff.
	# A jump still on the wall uses the ordinary collision response.
	if out!=Vector3.ZERO and get_slide_collision_count()==0 and test_move(global_transform,CHEST_OFFSET):
		_spring_face = out
	launched.emit(Jump.ROPE)


static func turn_step(remaining: float, dt: float) -> float:
	return clampf(remaining,-SWING_TURN_RATE*dt,SWING_TURN_RATE*dt)


func _air_velocity(v: Vector3, wish: Vector3, dt: float) -> Vector3:
	var turn := turn_step(swing_turn,dt)
	swing_turn -= turn
	return flight_velocity(v,wish,dt,hooked,air_braking,turn,cast_axis)


# Both the capsule and the path display use this step before constraining the rope.
func flight_velocity(v: Vector3, wish: Vector3, dt: float, attached: bool, braking: bool,
		turn := .0, axis := Vector3.ZERO, ahead := .0, at := Vector3.INF) -> Vector3:
	# Rotate existing horizontal momentum before the rope sweep. Looking
	# around adds neither speed nor lift and cannot start a stationary swing.
	if attached and turn!=.0:
		v = v.rotated(Vector3.UP,turn)
	elif attached and not braking and axis!=Vector3.ZERO and wish.dot(axis)>.99:
		# Holding forward on a fast, straight assisted cast can resist
		# sideways drift with a quarter of normal rope steering force.
		var flat := v.slide(Vector3.UP)
		if flat.dot(axis)>run_speed*.5:
			var limit := 5.*dt/flat.length()
			v = v.rotated(Vector3.UP,clampf(flat.signed_angle_to(axis,Vector3.UP),-limit,limit))
	if not player_controlled or (attached and not braking):
		return super._air_velocity(v,wish,dt)
	var flat := v.slide(Vector3.UP)
	var target := wish*run_speed*tuning.air_speed
	if braking:
		# Drag acts on excess speed, so the player can still run through the air.
		var excess := maxf(.0,flat.length()-target.length())
		flat = flat.limit_length(target.length()+excess*exp(-tuning.brake_drag*dt))
		# Let gravity carry a jump over its apex. Cushion a fast fall without
		# ever lifting the player or cancelling the downward glide.
		var sink := -tuning.brake_fall
		if v.y<sink:
			v.y = lerpf(v.y,sink,1.-exp(-8.*dt))
		else:
			v.y = maxf(sink,v.y-GRAVITY*dt)
	else:
		# Tuck as the arc turns down. Keep the launch, steering and speed cap,
		# and use the same acceleration in the live step and the flight path.
		if dive_held and not attached:
			v.y -= DIVE_ACCEL*smoothstep(.0,7.,-v.y)*dt
		v.y -= GRAVITY*dt
	if wish!=Vector3.ZERO:
		if wish.length_squared()>.99:
			target += wish*maxf(.0,flat.dot(wish)-target.length())
		if braking or _jump_age>=.0:
			# Preserve the jump-off, held jump and controlled glide.
			flat = flat.move_toward(target,tuning.air_accel*dt)
		else:
			flat = _steer_air(flat,wish,target,dt,at,v.y)
	v = Vector3(flat.x,v.y,flat.z).limit_length(SPEED_LIMIT)
	if (not attached and _spring_face!=Vector3.ZERO and v.y>.0
			and wish.dot(_spring_face)<.0 and _jump_age+ahead<SurfaceGrip.SPRING_WINDOW):
		return _round_lip(v,at)
	return v


# Turn momentum in the horizontal plane. Steer at a bounded lateral
# acceleration, so a fast pass needs more room than a slow one.
func _steer_air(flat: Vector3, wish: Vector3, target: Vector3, dt: float, at: Vector3, vertical: float) -> Vector3:
	var speed := flat.length()
	var strength := minf(1.,wish.length())
	var pressure := strength*(2.-strength)
	var step := tuning.air_accel*dt
	var fast := smoothstep(run_speed*.65,run_speed,speed)
	var heading := wish.normalized()
	var opposed := smoothstep(.0,.7,-flat.normalized().dot(heading))
	# Pulling halfway back engages normal braking. The extra pressure
	# matters most when arresting a fast pass.
	# Inside planting range the strike and landing brakes own the stop.
	var boost := opposed*strength*fast
	if boost>.0 and _over_floor(at if at.is_finite() else global_position):
		boost = .0
	var brake_step := step*minf(1.,strength*2.)*lerpf(1.,AIR_REVERSE_GAIN,boost)
	var brake := flat.move_toward(target,brake_step)
	if fast==.0 or opposed>=1.:
		return brake
	# Aim corrections use lateral acceleration. A bigger cut scales
	# with the remaining angle, capped at a quarter-turn in 200 ms.
	var error := flat.signed_angle_to(wish,Vector3.UP)
	var turn := maxf(step*AIR_TURN_GAIN/speed,absf(error)*step/(run_speed*.75))
	var rate := minf(turn,SWING_TURN_RATE*AIR_TURN_GAIN*dt)*pressure
	var angle := clampf(error,-rate,rate)
	# Half stick can settle at walking speed. Neutral coasts and a full
	# correction keeps any surplus from the preceding swing or dash.
	var change := step*pressure if speed<target.length() else step*AIR_TURN_GAIN*2.*strength*(1.-strength)
	var pace := move_toward(speed,target.length(),change)
	var corrected := flat.rotated(Vector3.UP,angle).normalized()*pace
	# Approaching a landing at running speed, turning a small drift
	# into forward motion can overshoot the lip. Cancel that drift on
	# a rise or fall, easing in around a quarter of running speed.
	var arc := smoothstep(.9,1.1,absf(vertical)/(run_speed*.25))
	var forward := flat.dot(heading)
	var cruising := smoothstep(run_speed*.95,run_speed,forward)
	var drift := flat.cross(heading).length()
	var trim := 1.-smoothstep(run_speed*.5,run_speed*.65,drift)
	# Trim only the sideways component. The stick still controls
	# pace through the same response as a free turn.
	var along := heading*maxf(target.length(),forward)
	var aligned := flat.move_toward(along,brake_step).limit_length(pace)
	corrected = corrected.lerp(aligned,arc*cruising*trim)
	return brake.lerp(corrected,fast*(1.-opposed))


# Steer around a glancing return to the same face. Use the simulated feet
# in the forecast so the capsule and the trace see the same obstruction.
func _round_lip(v: Vector3, at: Vector3) -> Vector3:
	var from := global_transform
	if at.is_finite():
		from.origin = at
	var hit := KinematicCollision3D.new()
	if not test_move(from,v*SPRING_AHEAD,hit,safe_margin) or not hit.get_collider().has_meta(&"bark"):
		return v
	var n := hit.get_normal()
	var approach := -v.dot(n)
	# Only graze within about 25 degrees of the surface. Turning a steep
	# impact sideways here would take too much height out of the jump.
	if n.dot(_spring_face)<.65 or approach<=.0 or approach>=.42*v.length():
		return v
	# Approach vertical bark over an eighth of a second so the hands
	# stay in reach. Blend into a slide over the first three degrees.
	var gap := -hit.get_travel().dot(n)-safe_margin
	var along := v.slide(n)-n*clampf(gap*8.,.0,approach)
	var slope := smoothstep(.0,.05,absf(n.y))
	var separate := .08
	if n.y<.0:
		# Keep a quarter of the approach on a light brush. A firmer
		# strike needs a small rebound to clear the underside.
		separate = approach*lerpf(-.25,.04,smoothstep(2.9,3.1,approach))
	else:
		# Ease around the upper slope without converting pressure into lift.
		n.y *= .7
		n = n.normalized()
	var slide := (v.slide(n)+n*separate).normalized()*v.length()
	slide = along.lerp(slide,slope)
	slide.y = minf(slide.y,v.y)
	return slide


func plan_launch(point: Vector3, incoming: Vector3, pull := Pull.NORMAL) -> Launch:
	if grip.mode!=SurfaceGrip.Mode.FREE:
		incoming = grip.normal*4.+Vector3.UP*3.
	var push_off := grounded or _coyote_time>0.
	var span := point-chest()
	var cast := _launch(span,incoming)
	# Switches are immediate. The winch supplies its own pull, and tapping
	# through several grips in succession cannot stack launch impulses.
	if (pull==Pull.WINCH or _pull_cooldown>.0) and not push_off:
		cast.velocity = incoming
		if hooked and _pending_pull>.0 and rope_length>chest().distance_to(anchor)+safe_margin:
			# A new line during payout inherits no pull. Split any
			# outward catch across its first two steps without adding speed.
			var line := span.normalized()
			var out := maxf(.0,-incoming.dot(line))
			cast.velocity += line*(out*.5)
			cast.rope_length = minf(MAX_ROPE,cast.rope_length+out/60.)
	elif (pull==Pull.TRANSFER or pull==Pull.DIRECT) and not push_off:
		var line := span.normalized()
		var inward := incoming.dot(line)
		var target := cast.velocity.dot(line)
		# An explicit side cast needs the immediate tug to reach a ledge.
		cast.pending_pull = maxf(.0,target-maxf(.0,inward)-TRANSFER_TUG)
		if pull==Pull.TRANSFER and inward<.0 and incoming.length()>=run_speed*.75:
			# When turning away from the new grip, spread the catch across the
			# sweeps. Gravity and curvature consume the inward launch speed,
			# so allow only as much time as that impulse can pay for.
			var load := line.y*GRAVITY+incoming.slide(line).length_squared()/cast.rope_length
			var radial := TRANSFER_PULL-load
			var out := -inward
			if load>.0:
				out = minf(out,radial*target/load)
			# Keep the ordinary tug for a catch within a single step.
			if radial>.0 and out>TRANSFER_TUG+TRANSFER_PULL/60.:
				var give := minf(MIN_ROPE,out*out/(2.*radial))
				cast.rope_length = minf(MAX_ROPE,cast.rope_length+give)
				cast.pending_pull = target+out
		cast.velocity -= line*cast.pending_pull
	# Push off from a foothold, tapering the stride for steep or short casts.
	# A midair handoff keeps the incoming flight instead of adding another jump.
	if push_off and span.y>2.5:
		var along := span.slide(Vector3.UP)
		var stride := minf(12.5,along.length()*.92)
		var ahead := along.normalized()
		cast.velocity += ahead*clampf(stride-cast.velocity.dot(ahead),.0,5.8)
		cast.velocity.y = maxf(cast.velocity.y,lerpf(10.,12.25,smoothstep(3.,10.,span.y)))
		cast.velocity = cast.velocity.limit_length(SPEED_LIMIT)
		cast.lifted = true
	return cast


func launch_hook(point: Vector3, pull := Pull.NORMAL) -> void:
	if dead:
		return
	# Plan a handoff while the old line and its remaining pull are visible.
	var switching := pull!=Pull.NORMAL and hooked
	var cast := plan_launch(point,release_velocity() if switching else velocity,pull)
	if switching:
		let_go()
	if grip.mode!=SurfaceGrip.Mode.FREE:
		grip.release()
	clear_jump()
	_attach(point,cast)
	# The first tug can strike the boards even from a stationary hold.
	_impact_wait = .0
	# A real catch, including a handoff, restores one air jump. A missed
	# cast or an old button held through a release cannot refill it.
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
		# Push off before applying a simultaneous dash. A pull-up still yields to the dash.
		if dash!=Vector3.ZERO and not (jump and grip.jumps_away(climb)):
			grip.release()
		elif grip.traverse(self,climb,jump,dt,tuning.climb_speed):
			# A cast from this hold carries the player's current steering input.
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
	grip.catch_contact(self,_sweep_velocity,wish,climb,dt)
	if grip.mode!=SurfaceGrip.Mode.FREE:
		air_braking = false
		_air_jump = true
		_brake_left = .0
		_bark_normal = Vector3.ZERO
		_plant_left = .0
		_jump_buffer = .0
		_coyote_time = .0
		air_time = .0


static func rising(descended: bool, hang: float, v: Vector3) -> bool:
	# Wait for descent so the launch kick cannot trigger the release cue.
	return descended and hang>CAST_INTERVAL and v.length()>=10. and v.y>3.


func in_window() -> bool:
	return hooked and rising(_descended,hang_time,velocity)


func release_velocity() -> Vector3:
	if in_window() and chest().distance_to(anchor)>=rope_length-.12:
		# An early release can still clear a rounded lip. A short tuck pulls
		# along the taut line, preserving all tangential and sideways speed.
		var line := chest().direction_to(anchor)
		if line.y>.5 and velocity.y<7.25:
			var tug := minf(4.8,(7.25-velocity.y)/line.y)
			return (velocity+line*tug).limit_length(SPEED_LIMIT)
	return velocity


func let_go(pull_up := false) -> void:
	if not hooked:
		return
	released = true
	cast_axis = Vector3.ZERO
	swing_turn = .0
	_pending_pull = .0
	good_release = in_window() or velocity.y>-3.
	if pull_up:
		velocity = release_velocity()
	hooked = false
	_reel_exit = Vector3.INF


func _over_floor(at: Vector3) -> bool:
	return grounded or _floor_below(at)


func _floor_below(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(
			at+Vector3.UP*.08,at-Vector3.UP*REACH_TO_FLOOR,collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y>=cos(floor_max_angle)


# Keep an ordinary running jump moving if there is room for a full
# stride and a stop ahead. Fast catches and narrow rims still plant.
func _running_landing(flat: Vector3, wish: Vector3) -> Vector3:
	var forward := flat.normalized()
	var pace := 1.-smoothstep(run_speed,run_speed*1.4,flat.length())
	if pace<=.0 or forward.dot(wish)<.65 or get_floor_normal().y<STEEP_LANDING:
		return Vector3.ZERO
	var start := global_position+Vector3.UP*.4
	# Steering can turn off a narrow limb during the landing stride.
	var target := wish.normalized()
	for direction: Vector3 in [forward,target]:
		var stride := direction*run_speed*LANDING_TIME*2.
		if not _floor_below(start+stride*.5) or not _floor_below(start+stride):
			return Vector3.ZERO
	return target*pace


## After a hit over walkable ground, briefly allow braking by steering back.
func confirm_hit() -> void:
	_brake_left = BRAKE_WINDOW if not hooked and _over_floor(global_position) else 0.


func plant_velocity(at: Vector3, v: Vector3, wish: Vector3, span: float) -> Vector3:
	var flat := Vector3(v.x,0,v.z)
	var speed := flat.length()
	if speed<3.:
		return v
	var forward := flat/speed
	var pull := smoothstep(.46,.88,-wish.dot(forward))
	if pull>0. and _over_floor(at):
		# Brake along the path. The capsule still handles steering, friction and gravity.
		v -= forward*minf(speed-3.,BRAKE_ACCELERATION*pull*span)
	return v


func settle(dt: float) -> void:
	# After a win, brake only within reach of a deck. Airborne winners keep their momentum.
	var flat := Vector3(velocity.x,.0,velocity.z)
	var brake := (_brake_left>.0 and flat.length_squared()>36. and _over_floor(global_position))
	step(dt,-flat.normalized() if brake else Vector3.ZERO,false,Vector3.ZERO,.0)


# HUD warnings use mean velocity over the next third of a second at steady input.
func drift() -> Vector3:
	if grounded or grip.mode!=SurfaceGrip.Mode.FREE:
		return velocity
	return flight_velocity(velocity,_steer,.175,hooked,air_braking,.0,cast_axis)


# A sideways approach carries some of the impact around the trunk. A climber
# steering into bark can also plant once in the air and jump back out.
func _tree_contact(dt: float, incoming: Vector3):
	if grounded or dead:
		_bark_normal = Vector3.ZERO
		_plant_left = .0
		return
	_plant_left = maxf(.0,_plant_left-dt)
	# Leave rising jumps and dashes on their existing trajectory.
	if not hooked and velocity.y>0.:
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var normal := hit.get_normal()
		# Heartwood shape zero excludes the deck and truss.
		if absf(normal.y)>.55 or hit.get_collider_shape_index()!=0 or not hit.get_collider().has_meta(&"bark"):
			continue
		var out := normal.slide(Vector3.UP).normalized()
		var approach := -incoming.dot(out)
		var side := out.cross(Vector3.UP)
		var across := velocity.dot(side)
		if approach>2. and absf(across)>3. and velocity.length_squared()<incoming.length_squared():
			var carry := side*signf(across)*minf(approach*.25,3.)
			if not hooked or carry.dot(chest()-anchor)<=.0:
				velocity = (velocity+carry).limit_length(minf(SPEED_LIMIT,incoming.length()))
		if not hooked and _bark_normal==Vector3.ZERO and _steer.dot(out)<-.15:
			_bark_normal = out
			velocity.y = maxf(velocity.y,-2.8)
			# Fast passes leave the tree sooner than a head-on plant.
			_plant_left = minf(.24,2.4/maxf(1.,velocity.length()))
		break
	if _plant_left>0. and _jump_buffer>0. and not hooked:
		# A buffered wall jump takes priority over grabbing the same contact.
		grip.release()
		velocity = velocity.slide(_bark_normal)+_bark_normal*8.
		velocity.y = JUMP_SPEED
		velocity = velocity.limit_length(SPEED_LIMIT)
		_plant_left = .0
		_jump_buffer = .0
		if player_controlled:
			launched.emit(Jump.WALL)


# Score the approach along the strongest contact normal. A capsule can
# touch several triangles on a single step, then keep sliding along them.
func _sweep() -> void:
	# Include this tick's jump, steering and rope forces before sliding strips
	# the component into the wall. Both impact and grip need that speed.
	var incoming := velocity
	_sweep_velocity = incoming
	var previous := get_real_velocity()
	var start := global_position
	super()
	if (player_controlled and get_slide_collision_count()>0
			and (_reel_exit.is_finite() or is_on_ceiling() or (hooked and incoming.y>.0 and is_on_floor()))):
		_finish_slide(start,incoming*get_physics_process_delta_time())
		if is_on_ceiling() and position.y< -Landing.RIM_DEPTH:
			_slide_from_crook(incoming)
	if not player_controlled or incoming.length_squared()<16.:
		return
	var speed := 4.
	var face := Vector3.ZERO
	var point := Vector3.ZERO
	var floor_y := cos(floor_max_angle)
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		for j in hit.get_collision_count():
			var n := hit.get_normal(j)
			var approach := -incoming.dot(n)
			if approach>speed and (not grounded or n.y<floor_y):
				speed = approach
				face = n
				point = hit.get_position(j)
	if face!=Vector3.ZERO:
		# A taut reel can drive into alternating faces while the capsule
		# slides along both. Only actual travel can hit another face hard.
		var new_hit := face.dot(_impact_normal)<.5 and -previous.dot(face)>8.
		var landing := face.y>=floor_y and _impact_normal.y<floor_y
		if _impact_wait<=.0 or new_hit or landing or dash_cooldown==DASH_PERIOD:
			struck.emit(point,face,speed)
			_impact_normal = face
		_impact_wait = .12


# Wedged between a sloping limb and the porch, repeated contacts can
# cancel even a sideways stride. Keep that stride and redirect a blocked
# launch downhill. The next capsule sweep still checks the whole path.
func _slide_from_crook(incoming: Vector3):
	var launch := (not hooked and incoming.y>JUMP_SPEED*.85) or dash_cooldown==DASH_PERIOD
	if not launch and (not grounded or _steer==Vector3.ZERO):
		return
	var shelf := KinematicCollision3D.new()
	if not test_move(global_transform,Vector3.DOWN*.4,shelf):
		return
	var tree := shelf.get_collider()
	if shelf.get_collider_shape_index()!=0 or not tree.has_meta(&"bark") or tree.get_shape_owners().size()<2:
		return
	var n := shelf.get_normal()
	if n.y<.55 or n.y>.98:
		return
	var out := n.slide(Vector3.UP).normalized()
	var push := JUMP_SPEED if launch else .0
	velocity = incoming.slide(Vector3.UP)
	velocity += out*maxf(.0,push-velocity.dot(out))
	velocity = velocity.limit_length(incoming.length())


# On a deck lip or a bark seam the slide can spend every attempt
# correcting a fraction of a millimetre. Sweep only the unused travel
# along or away from the wood with half the contact margin.
func _finish_slide(start: Vector3, motion: Vector3):
	var hit := get_slide_collision(0)
	var n := hit.get_normal()
	var travel := global_position-start
	var remaining := motion.length()-travel.length()
	if remaining<=safe_margin or not hit.get_collider().has_meta(&"bark"):
		return
	if n.y<-.65 and hit.get_collider_shape_index()==1:
		var flat := motion.slide(Vector3.UP)
		var moved := travel.slide(Vector3.UP)
		if moved.length_squared()<flat.length_squared()*.16:
			var step := flat-moved+Vector3.DOWN*.005
			move_and_collide(step.limit_length(remaining),false,safe_margin*.5)
	elif (hooked and (_reel_exit.is_finite() or n.y>=cos(floor_max_angle))
			and n.dot(motion)>.0 and travel.length()<safe_margin):
		move_and_collide((motion-travel).limit_length(remaining),false,safe_margin*.5)


# Follow the clear lane to the lip and round it at normal reel speed.
# The forecast uses the same turn while the player keeps reeling.
func rim_velocity(at: Vector3) -> Vector3:
	var gap := (_reel_exit-at).slide(Vector3.UP)
	var turn := smoothstep(.0,RIM_TURN,gap.length())
	return Vector3.UP.lerp(gap.normalized(),turn).normalized()*REEL_SPEED


# A taut line on a sloping shelf can pin the capsule against both the
# boards and a brace. Only a deliberate stride or dash can yield line.
func _on_porch_shelf() -> bool:
	if not player_controlled or not grounded or position.y>= -Landing.RIM_DEPTH or air_braking:
		return false
	if _steer==Vector3.ZERO and (recovering or dash_cooldown<=DASH_PERIOD-.45):
		return false
	var roof := KinematicCollision3D.new()
	if not test_move(global_transform,Vector3.UP*.4,roof):
		return false
	return (roof.get_collider_shape_index()==1 and roof.get_normal().y<.0
			and roof.get_collider().has_meta(&"bark"))


func _constrain_rope(dt: float) -> void:
	if not _reel_exit.is_finite():
		if _on_porch_shelf():
			# Keep the side step and angle it a little downhill. A fresh
			# dash still enters the sweep at full speed and can hit wood.
			if _steer!=Vector3.ZERO and dash_cooldown!=DASH_PERIOD:
				var down := get_floor_normal().slide(Vector3.UP).normalized()
				var stride := _steer.slide(down)+down*maxf(.25*_steer.length(),_steer.dot(down))
				velocity = velocity.move_toward(stride*run_speed,54.*dt)
			_sweep()
			# Keep existing slack. Yield only what the capsule cleared.
			rope_length = clampf(chest().distance_to(anchor),rope_length,MAX_ROPE)
			return
		super(dt)
		return
	velocity = rim_velocity(global_position)
	var start := global_position
	_sweep()
	# Pay out only the length the capsule actually managed to travel.
	rope_length = clampf(chest().distance_to(anchor),MIN_ROPE,MAX_ROPE)
	if velocity.y>REEL_SPEED*.99 or start.distance_to(global_position)<safe_margin:
		_reel_exit = Vector3.INF


# A taut reel can trap the capsule between a brace and the underside of
# the boards. Watch displacement so chatter at a seam counts as blocked.
func _free_reel(dt: float) -> void:
	if get_slide_collision_count()==0 or global_position.y>= -Landing.RIM_DEPTH:
		_reel_block = .0
		return
	if _reel_block==.0:
		_reel_mark = global_position
	_reel_block += dt
	# Allow ordinary glances through. A longer slide can be a tight
	# orbit under a flat ceiling even when the capsule still has speed.
	if _reel_block<.16 or (_reel_block<.42 and _reel_mark.distance_to(global_position)>.28):
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		# Only the two porch trees have a second solid shape.
		if not hit.get_collider().has_meta(&"bark") or hit.get_collider().get_shape_owners().size()<2:
			continue
		var center: Vector3 = hit.get_collider().global_position
		var offset := global_position-center
		if offset.y< -6.0:
			return
		# A crook can pin a held cast with the capsule center outside
		# the porch. Check the actual contact before ruling it out.
		var reach := Landing.REAR+.8
		if absf(offset.z)>reach:
			if not recovering or offset.z*center.z<=.0 or absf(hit.get_position().z-center.z)>reach:
				continue
		# At the outer edge the capsule can already be clear above
		# the crook, with no room for a horizontal step.
		var width := Landing.WIDTH+.8
		if absf(offset.x)>width:
			if (recovering and grounded and absf(hit.get_position().x-center.x)<=width
					and not test_move(global_transform,Vector3.UP*3.,null,safe_margin,true)):
				_reel_block = .0
				_reel_exit = global_position
				return
			continue
		var best := INF
		for dir: Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT]:
			var extent := Landing.WIDTH if dir.x!=.0 else (Landing.REAR if dir.z*center.z>.0 else Landing.FRONT)
			# Leave room for the capsule radius and the turn upward.
			var distance := maxf(.23,extent+.78-dir.dot(offset))
			# A wide sidestep during the upward turn can carry the climber
			# past the foothold and back beneath the boards.
			var nudge := .2 if distance<RIM_TURN else .35
			for skew: float in [.0,nudge,-nudge]:
				var step := dir*distance+dir.cross(Vector3.UP)*skew
				if step.length()>=best:
					break
				var end := global_transform
				end.origin += step
				if (not test_move(global_transform,step,null,safe_margin*.5)
						and not test_move(end,Vector3.UP*3.,null,safe_margin,true)):
					_reel_block = .0
					_reel_exit = end.origin
					best = step.length()
					break
		return


# Even a full tick at top speed must leave the line slack.
func _line_clear(at: Vector3, dt: float) -> bool:
	return rope_length>(at+CHEST_OFFSET).distance_to(anchor)+SPEED_LIMIT*dt


# A sweep can touch several faces of a rounded edge. The first normal can
# be a wall even when a neighbouring triangle supports the capsule.
func _supported(hit: KinematicCollision3D, tree: Object = null) -> bool:
	var walk := cos(floor_max_angle)
	for i in hit.get_collision_count():
		if hit.get_normal(i).y<walk:
			continue
		if not tree or (hit.get_collider(i)==tree and hit.get_collider_shape_index(i)==0
				and hit.get_normal(i).y<STEEP_LANDING):
			return true
	return false


# The capsule can slide off a rounded lip in the same tick it lands.
# Arrest only the extra travel past a real, still walkable contact.
func _stop_at_rim(before: Vector3, dt: float) -> bool:
	if get_slide_collision_count()==0:
		return false
	var hit := get_slide_collision(0)
	var tree := hit.get_collider()
	if hit.get_travel().y>=.0 or not tree.has_meta(&"bark") or not _supported(hit,tree):
		return false
	var probe := KinematicCollision3D.new()
	var down := Vector3.DOWN*floor_snap_length
	if test_move(global_transform,down,probe,safe_margin,false,6) and _supported(probe):
		return false
	var at := global_transform
	at.origin = before+hit.get_travel()
	if hooked and not _line_clear(at.origin,dt):
		return false
	var back := at.origin-global_position
	if (back.length_squared()<=hit.get_remainder().length_squared()
			and test_move(at,down,probe,safe_margin,false,6) and _supported(probe,tree)
			and not test_move(global_transform,back)):
		return not move_and_collide(back)
	return false


func step(dt: float, wish: Vector3, jump: bool, dash: Vector3, wind: float, wheeled := false) -> void:
	_impact_wait = maxf(.0,_impact_wait-dt)
	if _spring_face!=Vector3.ZERO and (_jump_age>=SurfaceGrip.SPRING_WINDOW or grounded
			or jump or dash!=Vector3.ZERO or stagger>.0 or dead):
		_spring_face = Vector3.ZERO
	if cast_axis!=Vector3.ZERO and (swing_turn!=.0 or wind!=.0 or dash!=Vector3.ZERO or air_braking
			or stagger>.0 or dead or (steer_after_tap==Vector3.ZERO and wish.dot(cast_axis)<.99)):
		cast_axis = Vector3.ZERO
	# Only a passive line can leave a landing to the neutral brake.
	var slack := (hooked and player_controlled and wind==.0 and not wheeled and wish==Vector3.ZERO
			and _take_up==.0
			and _pending_pull==.0 and not air_braking and swing_turn==.0
			and _line_clear(global_position,dt))
	_pull_cooldown = maxf(.0,_pull_cooldown-dt)
	if _pending_pull>.0:
		if hooked and wind==.0 and dash==Vector3.ZERO:
			var gain := minf(_pending_pull,dt*TRANSFER_PULL)
			velocity += chest().direction_to(anchor)*gain
			_pending_pull -= gain
		else:
			_pending_pull = .0
	var airborne := not grounded
	if _landing_left>.0 or _landing_downhill!=Vector3.ZERO:
		if airborne or dead or (hooked and not slack) or jump or _jump_buffer>dt or dash!=Vector3.ZERO or velocity.y>.0:
			_landing_left = .0
		elif _landing_downhill!=Vector3.ZERO:
			# Only brake the downhill drift if still neutral on the next
			# step. A fresh direction takes effect at full strength.
			if wish==Vector3.ZERO and stagger<=.0 and velocity.length()<=LANDING_SPEED:
				velocity -= _landing_downhill*maxf(.0,velocity.dot(_landing_downhill))
				# Hooked motion skips the usual ground friction. Apply at
				# most one tick of gravity to the residual sideways drift.
				if hooked:
					velocity = velocity.move_toward(Vector3.ZERO,GRAVITY*dt)
		else:
			# Compress briefly under a continuing stride. Allow one more
			# stride to plant if the player releases the controls.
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
		# Return to neutral before looking for a fresh opening.
		_reel_exit = Vector3.INF
		_reel_block = .0
	# Let the line yield on a porch shelf during the dash sweep.
	var resume_recovery := recovering and dash!=Vector3.ZERO
	if not hooked or resume_recovery:
		recovering = false
	super(dt,wish,jump,dash,wind)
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
				# Preserve the speed of a strike on this sweep. Ignore small steps
				# and let a live dash finish before applying any landing brake.
				var flat := velocity.slide(Vector3.UP)
				var speed := flat.length()
				if air_time>=.16 and dash_cooldown<=DASH_PERIOD-.45:
					if speed>=run_speed*.75 and not hooked:
						_landing_run = _running_landing(flat,wish)
						_landing_left = LANDING_TIME*(2. if _landing_run!=Vector3.ZERO else 1.)
					elif speed<=LANDING_SPEED and wish==Vector3.ZERO and get_floor_normal().y<STEEP_LANDING:
						# Only brake a slack line after losing support in the slide.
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
