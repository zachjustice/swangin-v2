extends "res://scripts/climber_flight.gd"

const BRAKE_WINDOW := .26
const BRAKE_ACCELERATION := 64.
const LANDING_TIME := .15
const STEEP_LANDING := .85
const RIM_TURN := .47
const Landing := preload("res://scripts/forest_landing.gd")
signal struck(point: Vector3, normal: Vector3, speed: float)
var _sweep_velocity := Vector3.ZERO
var _impact_normal := Vector3.ZERO
var _impact_wait := .0
var _brake_left := 0.
var _bark_normal := Vector3.ZERO
var recovering := false
var solo := false
var _reel_mark := Vector3.ZERO
var _reel_block := .0


func _running_landing(flat: Vector3, wish: Vector3) -> Vector3:
	var forward := flat.normalized()
	var pace := 1. if solo else 1.-smoothstep(run_speed,run_speed*1.4,flat.length())
	if pace<=.0 or forward.dot(wish)<.65 or get_floor_normal().y<STEEP_LANDING:
		return Vector3.ZERO
	var start := global_position+Vector3.UP*.4
	var target := wish.normalized()
	for direction: Vector3 in [forward,target]:
		var stride := direction*run_speed*LANDING_TIME*2.
		if solo:
			stride = stride.slide(get_floor_normal())
		if not _floor_below(start+stride*.5) or not _floor_below(start+stride):
			return Vector3.ZERO
	return target*pace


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
		v -= forward*minf(speed-3.,BRAKE_ACCELERATION*pull*span)
	return v


func _tree_contact(dt: float, incoming: Vector3):
	if grounded or dead:
		_bark_normal = Vector3.ZERO
		_plant_left = .0
		return
	_plant_left = maxf(.0,_plant_left-dt)
	if not hooked and velocity.y>0.:
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var normal := hit.get_normal()
		if absf(normal.y)>.55 or hit.get_collider_shape_index()!=0 or not hit.get_collider().has_meta(&"bark"):
			continue
		var out := normal.slide(Vector3.UP).normalized()
		var approach := -incoming.dot(out)
		var side := out.cross(Vector3.UP)
		var across := velocity.dot(side)
		if approach>2. and absf(across)>3. and velocity.length_squared()<incoming.length_squared():
			var carry := side*signf(across)*minf(approach*.25,3.)
			if not hooked or carry.dot(chest()-swing_pivot)<=.0:
				velocity = (velocity+carry).limit_length(minf(SPEED_LIMIT,incoming.length()))
		if not hooked and _bark_normal==Vector3.ZERO and _steer.dot(out)<-.15:
			_end_stride()
			_bark_normal = out
			velocity.y = maxf(velocity.y,-2.8)
			_plant_left = minf(.24,2.4/maxf(1.,velocity.length()))
		break
	if _plant_left>0. and _jump_buffer>0. and not hooked:
		grip.release()
		velocity = velocity.slide(_bark_normal)+_bark_normal*8.
		velocity.y = JUMP_SPEED
		velocity = velocity.limit_length(SPEED_LIMIT)
		_plant_left = .0
		_jump_buffer = .0
		if player_controlled:
			launched.emit(Jump.WALL)


func _sweep() -> void:
	var incoming := velocity
	_sweep_velocity = incoming
	var previous := get_real_velocity()
	var start := global_position
	var snap := floor_snap_length
	if solo and grounded and not hooked and incoming.y<=.0:
		var pace := minf(run_speed,incoming.slide(Vector3.UP).length())
		floor_snap_length = maxf(snap,pace*get_physics_process_delta_time()*tan(floor_max_angle))
	super()
	floor_snap_length = snap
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
		var new_hit := face.dot(_impact_normal)<.5 and -previous.dot(face)>8.
		var landing := face.y>=floor_y and _impact_normal.y<floor_y
		if _impact_wait<=.0 or new_hit or landing or dash_cooldown==DASH_PERIOD:
			struck.emit(point,face,speed)
			_impact_normal = face
		_impact_wait = .12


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


func rim_velocity(at: Vector3) -> Vector3:
	var gap := (_reel_exit-at).slide(Vector3.UP)
	var turn := smoothstep(.0,RIM_TURN,gap.length())
	return Vector3.UP.lerp(gap.normalized(),turn).normalized()*REEL_SPEED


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
			if _steer!=Vector3.ZERO and dash_cooldown!=DASH_PERIOD:
				var down := get_floor_normal().slide(Vector3.UP).normalized()
				var stride := _steer.slide(down)+down*maxf(.25*_steer.length(),_steer.dot(down))
				velocity = velocity.move_toward(stride*run_speed,54.*dt)
			_sweep()
			rope_length = clampf(chest().distance_to(swing_pivot),rope_length,MAX_ROPE)
			return
		super(dt)
		return
	velocity = rim_velocity(global_position)
	var start := global_position
	_sweep()
	rope_length = clampf(chest().distance_to(swing_pivot),MIN_ROPE,MAX_ROPE)
	if velocity.y>REEL_SPEED*.99 or start.distance_to(global_position)<safe_margin:
		_reel_exit = Vector3.INF


func _free_reel(dt: float) -> void:
	if get_slide_collision_count()==0 or global_position.y>= -Landing.RIM_DEPTH:
		_reel_block = .0
		return
	if _reel_block==.0:
		_reel_mark = global_position
	_reel_block += dt
	if _reel_block<.16 or (_reel_block<.42 and _reel_mark.distance_to(global_position)>.28):
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if not hit.get_collider().has_meta(&"bark") or hit.get_collider().get_shape_owners().size()<2:
			continue
		var center: Vector3 = hit.get_collider().global_position
		var offset := global_position-center
		if offset.y< -6.0:
			return
		var reach := Landing.REAR+.8
		if absf(offset.z)>reach:
			if not recovering or offset.z*center.z<=.0 or absf(hit.get_position().z-center.z)>reach:
				continue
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
			var distance := maxf(.23,extent+.78-dir.dot(offset))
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


func _line_clear(at: Vector3, dt: float) -> bool:
	return rope_length>(at+CHEST_OFFSET).distance_to(swing_pivot)+SPEED_LIMIT*dt


func _supported(hit: KinematicCollision3D, tree: Object = null) -> bool:
	var walk := cos(floor_max_angle)
	for i in hit.get_collision_count():
		if hit.get_normal(i).y<walk:
			continue
		if not tree or (hit.get_collider(i)==tree and hit.get_collider_shape_index(i)==0
				and hit.get_normal(i).y<STEEP_LANDING):
			return true
	return false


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
