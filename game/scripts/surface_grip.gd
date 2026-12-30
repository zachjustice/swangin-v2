extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const GAP := .54
const REACH := 1.8
const PULL_TIME := .6
const RIM_CLEARANCE := .16
const SPRING_WINDOW := .26
const CATCH_WINDOW := .12
const RELEASE_TIME := .32
const SLOW_BUMP := 5.
const DROP_GRACE := .13
const SHIMMY_GRACE := .04
const SHIMMY_INPUT := .04
const LEDGE_TILT := .4
enum Mode { FREE, WALL, LEDGE, MANTLE }

var mode := Mode.FREE
var normal := Vector3.ZERO
var lip := Vector3.ZERO
var top := Vector3.ZERO
var motion := Vector2.ZERO
var progress := .0
var blocked := false
var _cooldown := .0
var _drop_requested := false
var _shimmy_left := .0
var _drop_face := Vector3.ZERO
var _swing_face := Vector3.ZERO
var _contact_time := .0
var _start := Vector3.ZERO
var _lean := Vector3.ZERO
var _running := false
var _age := .0
var _query := PhysicsRayQueryParameters3D.new()


func reset():
	mode = Mode.FREE
	normal = Vector3.ZERO
	lip = Vector3.ZERO
	top = Vector3.ZERO
	motion = Vector2.ZERO
	progress = .0
	blocked = false
	_age = .0
	_cooldown = .0
	_shimmy_left = .0
	_drop_requested = false
	_drop_face = Vector3.ZERO
	_contact_time = .0
	_running = false


func release():
	reset()
	_cooldown = RELEASE_TIME


func request_drop():
	_drop_requested = mode==Mode.LEDGE


func _push_off(p: Actor, out: Vector3, jump: bool):
	var side := Vector3.UP.cross(out)
	var carry := clampf(p.velocity.dot(side),-p.run_speed*.5,p.run_speed*.5)
	p.velocity = side*carry+out*(8. if jump else 1.8)+Vector3.UP*(Actor.JUMP_SPEED if jump else -1.)
	release()
	if not jump:
		_drop_face = out


func jump_after_drop(p: Actor) -> bool:
	if _drop_face==Vector3.ZERO or _cooldown<RELEASE_TIME-DROP_GRACE:
		return false
	_push_off(p,_drop_face,true)
	return true


func spring_normal(p: Actor) -> Vector3:
	if _contact_time<=.0:
		return Vector3.ZERO
	if p.velocity.y>2. and not p.test_move(p.global_transform,-_swing_face*.2):
		return Vector3.ZERO
	return _swing_face


func _ray(p: Actor, from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	_query.collision_mask = p.collision_mask
	var hit := p.get_world_3d().direct_space_state.intersect_ray(_query)
	if hit and hit.collider.has_meta(&"bark"):
		return hit
	return {}


func _ledge(p: Actor, edge: Vector3, out: Vector3) -> bool:
	var size := p.body_scale
	var high := edge-out*.78*size
	high.y = p.position.y+(REACH+1.)*size
	var floor_hit := _ray(p,high,high-Vector3.UP*(REACH+.92)*size)
	if not floor_hit or floor_hit.normal.y<cos(p.floor_max_angle):
		return false
	var stand: Vector3 = floor_hit.position
	var rim := stand+out*.66*size
	var hold := _ray(p,rim+Vector3.UP*.25*size,rim-Vector3.UP*.76*size)
	if not hold or hold.collider!=floor_hit.collider:
		return false
	var point: Vector3 = hold.position+out*.12*size
	var rise := point.y-p.position.y
	if rise<.08*size or rise>2.05*size or absf(stand.y-point.y)>.65*size:
		return false
	if mode==Mode.LEDGE and point.distance_to(lip)>.31:
		return false
	lip = point
	top = stand
	normal = out
	if mode!=Mode.LEDGE:
		_running = mode==Mode.WALL and motion.y>.7 and p.velocity.y>2. and rise>=REACH*size
		blocked = false
		_age = .0
		mode = Mode.LEDGE
	return true


func _approach(hit: KinematicCollision3D, incoming: Vector3, wish: Vector3, slow: bool, retry: bool) -> Vector3:
	var n := hit.get_normal()
	if absf(n.y)>.72 or not hit.get_collider().has_meta(&"bark"):
		return Vector3.ZERO
	var out := n.slide(Vector3.UP).normalized()
	var approach := -incoming.dot(_swing_face if retry and slow else out)
	var along := absf(incoming.dot(Vector3.UP.cross(out)))
	if approach<-.2 or (not slow and along>2. and approach<along*.42 and -wish.dot(out)<.2):
		return Vector3.ZERO
	return out


func can_catch_at(p: Actor, hit: KinematicCollision3D, incoming: Vector3, wish: Vector3, after: float) -> bool:
	if _cooldown>after or p.dash_cooldown-after>Actor.DASH_PERIOD-.45 or hit.get_collider_shape_index()!=0:
		return false
	var slow := incoming.length()<=SLOW_BUMP
	if incoming.y>2. and not slow:
		return false
	var out := _approach(hit,incoming,wish,slow,false)
	return out!=Vector3.ZERO and -wish.dot(out)>=-.2


func catch_contact(p: Actor, incoming: Vector3, wish: Vector3, climb: Vector2, dt: float):
	_cooldown = maxf(.0,_cooldown-dt)
	if p.hooked or p.grounded or p.dead or p.dash_cooldown==Actor.DASH_PERIOD:
		_drop_face = Vector3.ZERO
	_contact_time = maxf(.0,_contact_time-dt)
	var speed := incoming.length()
	var slow := speed<=SLOW_BUMP
	if (_cooldown>.0 or p.dead or (p.grounded and (p.hooked or not p.is_on_wall()))
			or (incoming.y>2. and not p.hooked and not slow)):
		_contact_time = .0
		return
	if p.dash_cooldown>Actor.DASH_PERIOD-.45:
		return
	var contacts := p.get_slide_collision_count()
	var retry := not p.grounded and not p.hooked and _contact_time>SPRING_WINDOW-CATCH_WINDOW
	for i in contacts+int(retry):
		var hit: KinematicCollision3D
		if i==contacts:
			_contact_time = .0
			hit = KinematicCollision3D.new()
			if not p.test_move(p.global_transform,-_swing_face*.15,hit):
				return
		else:
			hit = p.get_slide_collision(i)
		var out := _approach(hit,incoming,wish,slow,i==contacts)
		if out==Vector3.ZERO:
			continue
		if p.hooked:
			_swing_face = out
			_contact_time = SPRING_WINDOW
			return
		var inward := -wish.dot(out)
		if inward<-.2:
			continue
		if p.grounded:
			if absf(hit.get_normal().y)>.55 or hit.get_collider_shape_index()!=0:
				continue
			var approach := -incoming.dot(out)
			var forward := climb.y>SHIMMY_INPUT and inward>.6*wish.length()
			var bump := slow and approach>.2 and (forward or climb.length()<=SHIMMY_INPUT)
			var running := forward and climb.y>LEDGE_TILT and speed<=p.run_speed+.1
			if not (bump or running):
				continue
			p.grounded = false
			if running:
				motion.y = clampf(approach/p.run_speed,.0,climb.y)
		if not _ledge(p,hit.get_position(),out):
			if hit.get_collider_shape_index()!=0:
				continue
			mode = Mode.WALL
			normal = out
		p.velocity = Vector3.ZERO
		_contact_time = .0
		return


func _face(p: Actor, at: Vector3) -> Dictionary:
	var side := _ray(p,at+normal*.24*p.body_scale,at-normal*1.14*p.body_scale)
	if not side or absf(side.normal.y)>.82 or side.normal.dot(normal)<.38:
		return {}
	return side


func _travel(p: Actor, step: Vector3) -> Vector3:
	for i in 3:
		if step.length_squared()<.0000001:
			break
		var hit := p.move_and_collide(step)
		if not hit:
			break
		var n := hit.get_normal()
		if mode==Mode.WALL and (n.y<-.65 or n.y>=cos(p.floor_max_angle)):
			return n
		step = hit.get_remainder().slide(n)
	return Vector3.ZERO


func _stand(p: Actor):
	release()
	p.velocity = Vector3.DOWN*4.
	p.move_and_slide()
	p.grounded = p.is_on_floor()
	p.velocity = Vector3.ZERO


func _around_rim(p: Actor, center: Vector3) -> Dictionary:
	var best := INF
	var choice := {}
	for height: float in [.0,-.32,.38]:
		var origin := center+Vector3.UP*height
		for angle: float in [.49,-.49,.84,-.84,1.2,-1.2]:
			var ray := normal.rotated(Vector3.UP,angle)
			var side := _ray(p,origin,origin-ray*1.04)
			if not side or side.shape!=0 or absf(side.normal.y)>.82 or side.normal.dot(normal)<-.12:
				continue
			var distance := center.distance_to(side.position)
			var cost := distance+.13*(1.-normal.dot(side.normal))
			if distance<.96 and cost<best:
				choice = side
				best = cost
	return choice


func _climb(p: Actor, dt: float, curved: bool):
	if motion.is_zero_approx():
		return
	var right := Vector3.UP.cross(normal)
	var step := (right*motion.x*2.45+Vector3.UP*motion.y*2.8)*dt
	var center := p.chest()+step
	var side := _face(p,center)
	if not side:
		side = _face(p,center-Vector3.UP*.53*p.body_scale)
	if not side:
		side = _face(p,center+Vector3.UP*.48*p.body_scale)
	var corner := curved and side.is_empty()
	if corner:
		side = _around_rim(p,center)
		if not side:
			_push_off(p,normal,false)
			return
	if not side or side.shape!=0:
		return
	var out: Vector3 = side.normal.slide(Vector3.UP).normalized()
	normal = normal.lerp(out,1.-exp(-18.*dt)).normalized()
	if motion.y>=.0 and _ledge(p,side.position,normal):
		return
	var surface: Vector3 = side.normal
	if corner:
		var lateral: float = (side.position-center).dot(right)
		step = step.slide(surface)+right*clampf(lateral,-1.8*dt,1.8*dt)*absf(motion.y)
	else:
		step -= normal*step.dot(surface)/maxf(.3,normal.dot(surface))
	var start := p.position
	var contact := _travel(p,step)
	if curved and motion.length_squared()>.0025:
		blocked = contact.y<-.65
		if blocked and absf(motion.x)>SHIMMY_INPUT:
			var tangent := surface.cross(contact).normalized()
			var across := tangent.dot(right)
			var rest := (start+step-p.position).dot(right)
			if absf(across)>.4 and rest*motion.x>.0:
				p.move_and_collide((tangent*rest/across).limit_length(2.6*dt))
	if motion.y<-.1 and contact.y>=cos(p.floor_max_angle):
		_stand(p)
		return
	var gap := normal.dot(p.chest()-side.position)
	var correction := GAP*p.body_scale-gap
	if absf(correction)>.001:
		p.move_and_collide(normal*clampf(correction,-3.*dt,3.*dt))


func _hang(p: Actor, dt: float, speed: float, pull: bool):
	var shimmy := 1.86*speed
	if absf(motion.x)>.01:
		blocked = false
		var tangent := Vector3.UP.cross(normal)
		var along := tangent*(tangent.dot(p.position-lip)+motion.x*shimmy*dt)
		var side := _face(p,lip+along+(normal*GAP-Vector3.UP*.27)*p.body_scale)
		if side:
			var out: Vector3 = side.normal.slide(Vector3.UP).normalized()
			_ledge(p,side.position,normal.lerp(out,.24).normalized())
	var rest := lip+(normal*GAP-Vector3.UP*REACH)*p.body_scale
	_travel(p,(rest-p.position).limit_length(maxf(6.7,shimmy+.5)*dt))
	if pull:
		var above := p.global_transform
		var lift := maxf(top.y,lip.y)+.16*p.body_scale-p.position.y
		var hit := KinematicCollision3D.new()
		_lean = Vector3.ZERO
		if p.test_move(above,Vector3.UP*lift,hit):
			blocked = true
			if hit.get_collider_shape_index()!=0 or not hit.get_collider().has_meta(&"bark"):
				return
			if hit.get_normal().dot(normal)<.75:
				return
			_lean = normal*RIM_CLEARANCE*p.body_scale
			if p.test_move(above,_lean):
				return
			above.origin += _lean
			if p.test_move(above,Vector3.UP*lift):
				return
		above.origin.y += lift
		if p.test_move(above,(top-above.origin).slide(Vector3.UP)):
			blocked = true
			return
		blocked = false
		_start = p.position
		mode = Mode.MANTLE
		progress = .0


func _mantle(p: Actor, dt: float, speed: float):
	var duration := PULL_TIME/sqrt(speed)
	progress = minf(1.,progress+dt/duration)
	var rise := .14 if _lean!=Vector3.ZERO else .0
	var start := _start+_lean*smoothstep(.0,.14,progress)
	var reach := smoothstep(.45,1.,progress)
	var lift := smoothstep(rise,.62,progress)
	var stride := .0
	if _running:
		if rise==.0:
			var up := minf(1.,progress/.62)
			lift += .78*up*(1.-up)*(1.-up)
		stride = smoothstep(.2,.9,motion.y)
		var across := maxf(.0,(progress-.45)/.55)
		reach -= stride*across*across*(1.-across)
	var target := start.lerp(top,reach)
	var peak := maxf(top.y,lip.y)+.16*p.body_scale
	target.y = lerpf(_start.y,peak,lift)
	target.y = lerpf(target.y,top.y+.035,smoothstep(.81,1.,progress))
	_travel(p,target-p.position)
	if progress>=1.:
		var carry := (top-start).slide(Vector3.UP)*stride/(.55*duration)
		_stand(p)
		if p.grounded and carry.length_squared()>1.:
			var step := p.position+carry.normalized()*.9
			var floor_hit := _ray(p,step+Vector3.UP*.2,step-Vector3.UP*.36)
			if floor_hit and floor_hit.normal.y>=cos(p.floor_max_angle):
				p.velocity = carry.limit_length(p.run_speed)


func jumps_away(input: Vector2) -> bool:
	var moving := absf(input.x)>SHIMMY_INPUT or _shimmy_left>.0
	return mode==Mode.WALL or input.y<-.35 or (mode==Mode.LEDGE
			and (_drop_requested or blocked or (moving and input.y<=LEDGE_TILT)))


func traverse(p: Actor, input: Vector2, jump: bool, dt: float, speed: float, curved := false) -> bool:
	_age += dt
	if mode==Mode.FREE:
		return false
	var drop := mode==Mode.LEDGE and (_drop_requested or (input.y< -LEDGE_TILT and _age>DROP_GRACE))
	_drop_requested = false
	if drop or (jump and jumps_away(input)):
		_push_off(p,normal,jump)
		return false
	if mode==Mode.LEDGE:
		if blocked or input.y<=LEDGE_TILT:
			_running = false
		if absf(input.x)>SHIMMY_INPUT:
			_shimmy_left = SHIMMY_GRACE
		else:
			input.x = .0
			_shimmy_left = maxf(.0,_shimmy_left-dt)
	var before := p.position
	motion = motion.lerp(input,1.-exp(-18.*dt))
	if motion.length_squared()<.0001:
		motion = Vector2.ZERO
	if mode==Mode.MANTLE:
		_mantle(p,dt,speed)
	else:
		var count := ceili(speed)
		var stride := dt/count
		for i in count:
			if mode==Mode.WALL:
				_climb(p,stride*speed,curved)
			elif mode==Mode.LEDGE:
				var ready := _age>(.024 if _running else .18)
				_hang(p,stride,speed,jump or (input.y>LEDGE_TILT and ready))
			else:
				break
	if mode!=Mode.FREE:
		p.rotation.y = lerp_angle(p.rotation.y,atan2(normal.x,normal.z),1.-exp(-16.*dt))
		p.velocity = (p.position-before)/dt
	return true
