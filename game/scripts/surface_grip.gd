extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const GAP := .54
const REACH := 1.8
const PULL_TIME := .6
const RIM_CLEARANCE := .16
const RIM_INSET := .12
const SPRING_WINDOW := .26
const CATCH_WINDOW := .12
const RELEASE_TIME := .32
const SLOW_BUMP := 5.
const DROP_GRACE := .13
const SHIMMY_GRACE := .04
const SHIMMY_INPUT := .04
const LEDGE_TILT := .4
enum Mode { FREE, WALL, LEDGE, MANTLE }

class Support:
	var body: CollisionObject3D
	var point := Vector3.ZERO
	var shape := -1
	var normal := Vector3.ZERO

	func set_hit(collider: CollisionObject3D, index: int, at: Vector3, face: Vector3):
		body = collider
		point = at
		shape = index
		normal = face

	func clear():
		set_hit(null,-1,Vector3.ZERO,Vector3.ZERO)

	func matches(hit: Dictionary) -> bool:
		return hit and hit.collider==body and hit.shape==shape

	func bark() -> TriangleMesh:
		return body.get_meta(&"bark") if body and shape==0 and body.has_meta(&"bark") else null


var hold := Support.new()
var footing := Support.new()
var mode := Mode.FREE
var normal := Vector3.ZERO
var lip := Vector3.ZERO
var top := Vector3.ZERO
var landing := Vector3.ZERO
var motion := Vector2.ZERO
var progress := .0
var blocked := false
var braced := false
var pull_start := Vector3.ZERO
var _cooldown := .0
var _drop_requested := false
var _shimmy_left := .0
var _drop_face := Vector3.ZERO
var _swing_face := Vector3.ZERO
var _contact_time := .0
var _lean := Vector3.ZERO
var _hold_depth := .0
var _running := false
var _age := .0
var _query := PhysicsRayQueryParameters3D.new()


func reset():
	hold.clear()
	footing.clear()
	landing = Vector3.ZERO
	mode = Mode.FREE
	normal = Vector3.ZERO
	lip = Vector3.ZERO
	top = Vector3.ZERO
	motion = Vector2.ZERO
	progress = .0
	blocked = false
	braced = false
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


func _ledge(p: Actor, edge: Vector3, out: Vector3, curved: bool, depth := .66) -> bool:
	var high := edge-out*(depth+RIM_INSET)
	high.y = p.position.y+REACH+1.
	var floor_hit := _ray(p,high,high-Vector3.UP*(REACH+.92))
	if not floor_hit or floor_hit.normal.y<cos(p.floor_max_angle):
		return false
	var stand: Vector3 = floor_hit.position
	var rim := stand+out*depth
	var rim_hit := _ray(p,rim+Vector3.UP*.25,rim-Vector3.UP*.76)
	if not rim_hit or rim_hit.collider!=floor_hit.collider:
		return false
	var point: Vector3 = rim_hit.position+out*RIM_INSET
	var rise := point.y-p.position.y
	if rise<.08 or rise>2.05 or absf(stand.y-point.y)>.65:
		return false
	if curved and mode==Mode.WALL:
		var candidate := _landing_point(p,stand,out)
		if not candidate.is_finite() or not _pull_clearance(p,candidate,point).is_finite():
			return false
	if mode==Mode.LEDGE and point.distance_to(lip)>.31:
		return false
	hold.set_hit(rim_hit.collider,rim_hit.shape,rim_hit.position,rim_hit.normal)
	footing.set_hit(floor_hit.collider,floor_hit.shape,floor_hit.position,floor_hit.normal)
	lip = point
	top = stand
	_hold_depth = depth
	normal = out
	if mode!=Mode.LEDGE:
		braced = curved and mode==Mode.WALL and (stand.y-point.y>.25 or rise<REACH-.25)
		_running = mode==Mode.WALL and motion.y>.7 and p.velocity.y>2. and (curved or rise>=REACH)
		blocked = false
		_age = .0
		mode = Mode.LEDGE
	return true


func _approach(hit: KinematicCollision3D, incoming: Vector3, wish: Vector3, slow: bool, retry: bool, index := 0) -> Vector3:
	var n := hit.get_normal(index)
	if absf(n.y)>.72 or not hit.get_collider(index).has_meta(&"bark"):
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


func _wall_contact(p: Actor, hit: KinematicCollision3D, curved: bool) -> int:
	var count := hit.get_collision_count() if curved else 1
	for i in count:
		var slope := hit.get_normal(i).y
		var floor_hit := slope>=cos(p.floor_max_angle) if curved else slope>.55
		if not floor_hit and slope>=-.55 and hit.get_collider_shape_index(i)==0:
			return i
	return -1


func catch_contact(p: Actor, incoming: Vector3, wish: Vector3, climb: Vector2, dt: float, curved: bool):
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
		var index := _wall_contact(p,hit,curved) if p.grounded else 0
		if index<0:
			continue
		var out := _approach(hit,incoming,wish,slow,i==contacts,index)
		if out==Vector3.ZERO:
			continue
		if p.hooked:
			_swing_face = out
			_contact_time = SPRING_WINDOW
			return
		var inward := -wish.dot(out)
		if inward<-.2:
			continue
		var running := false
		if p.grounded:
			var approach := -incoming.dot(out)
			var forward := climb.y>SHIMMY_INPUT and inward>.6*wish.length()
			var bump := slow and approach>.2 and (forward or climb.length()<=SHIMMY_INPUT)
			running = forward and climb.y>LEDGE_TILT and speed<=p.run_speed+.1
			if not (bump or running):
				continue
			p.grounded = false
			if running:
				motion.y = clampf(approach/p.run_speed,.0,climb.y)
		if not _ledge(p,hit.get_position(index),out,curved):
			if hit.get_collider_shape_index(index)!=0:
				continue
			mode = Mode.WALL
			hold.set_hit(hit.get_collider(index),hit.get_collider_shape_index(index),hit.get_position(index),hit.get_normal(index))
			normal = out
		elif curved and (running or (climb.y>LEDGE_TILT and p._coyote_time>.0)):
			_running = true
			braced = lip.y-p.position.y<REACH-.25
		p.velocity = Vector3.ZERO
		_contact_time = .0
		return


func _face(p: Actor, at: Vector3) -> Dictionary:
	var side := _ray(p,at+normal*.24,at-normal*1.14)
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
		var sideways := braced and absf(motion.x)>absf(motion.y)
		if mode==Mode.WALL and n.y>=cos(p.floor_max_angle):
			footing.set_hit(hit.get_collider(),hit.get_collider_shape_index(),hit.get_position(),n)
			return n
		if mode==Mode.WALL and n.y<-.65 and not sideways:
			return n
		step = hit.get_remainder().slide(n)
	return Vector3.ZERO


func _stand(p: Actor):
	release()
	p.velocity = Vector3.DOWN*4.
	p.slide_body()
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
	if not choice:
		var reach := center+Vector3.UP*(REACH-Actor.CHEST_OFFSET.y)
		var rim_hit := _ray(p,reach,reach-normal*.78+Vector3.UP*.2)
		if rim_hit and rim_hit.shape==0 and rim_hit.normal.y<.0 and rim_hit.normal.dot(normal)>.32:
			return rim_hit
	return choice


func _slide_joint(p: Actor, surface: Vector3, contact: Vector3, rest: Vector3, right: Vector3, dt: float):
	var tangent := surface.cross(contact).normalized()
	if absf(motion.x)>SHIMMY_INPUT:
		var across := tangent.dot(right)
		var lateral := rest.dot(right)
		if absf(across)>.4 and lateral*motion.x>.0:
			p.move_and_collide((tangent*lateral/across).limit_length(2.6*dt))
	elif blocked and motion.y>SHIMMY_INPUT and absf(tangent.y)>.38:
		var slide := tangent*tangent.dot(rest)
		if slide.y>.0:
			p.move_and_collide(slide.limit_length(2.8*dt))


func _climb(p: Actor, dt: float, curved: bool):
	if motion.is_zero_approx():
		return
	var right := Vector3.UP.cross(normal)
	var pace := 1.3 if braced else 2.45
	var step := (right*motion.x*pace+Vector3.UP*motion.y*2.8)*dt
	var center := p.chest()+step
	var side := _face(p,center)
	if not side:
		side = _face(p,center-Vector3.UP*.53)
	if not side:
		side = _face(p,center+Vector3.UP*.48)
	if not side and braced:
		side = _face(p,center+Vector3.UP*.86)
	var corner := curved and side.is_empty()
	if corner:
		side = _around_rim(p,center)
		if not side:
			var low := _face(p,p.position+step+Vector3.UP*RIM_CLEARANCE)
			if low and motion.y>=.0 and _ledge(p,low.position,normal,true):
				return
			if low and motion.y>SHIMMY_INPUT and _ledge(p,low.position,normal,true,.16):
				return
			if braced and absf(motion.x)>absf(motion.y):
				return
			var high := p.position+Vector3.UP*REACH
			if motion.y>=-.1 and _ray(p,high,high-normal*GAP+Vector3.UP*.25):
				blocked = true
				return
			_push_off(p,normal,false)
			return
	if not side or side.shape!=0:
		return
	var out: Vector3 = side.normal.slide(Vector3.UP).normalized()
	normal = normal.lerp(out,1.-exp(-18.*dt)).normalized()
	if motion.y>=(SHIMMY_INPUT if curved else .0) and _ledge(p,side.position,normal,curved):
		return
	hold.set_hit(side.collider,side.shape,side.position,side.normal)
	var surface: Vector3 = side.normal
	if corner:
		var lateral: float = (side.position-center).dot(right)
		step = step.slide(surface)+right*clampf(lateral,-1.8*dt,1.8*dt)*absf(motion.y)
	else:
		step -= normal*step.dot(surface)/maxf(.3,normal.dot(surface))
	var start := p.position
	footing.clear()
	var contact := _travel(p,step)
	if curved and motion.length_squared()>.0025:
		blocked = contact.y<-.65
		if blocked or (braced and contact.y>=cos(p.floor_max_angle)):
			_slide_joint(p,surface,contact,start+step-p.position,right,dt)
	if motion.y<-.1 and contact.y>=cos(p.floor_max_angle):
		_stand(p)
		return
	var gap := normal.dot(p.chest()-side.position)
	if absf(GAP-gap)>.001:
		p.move_and_collide(normal*clampf(GAP-gap,-3.*dt,3.*dt))


func _landing_point(p: Actor, stand: Vector3, out: Vector3, support: Support = null) -> Vector3:
	var stance := p.global_transform
	var hit := KinematicCollision3D.new()
	for distance: float in [.0,.14,.28,-.14]:
		stance.origin = stand+Vector3.UP*GAP-out*distance
		if not p.test_move(stance,Vector3.DOWN*(GAP+.28),hit):
			continue
		if hit.get_normal().y>=cos(p.floor_max_angle):
			if support:
				support.set_hit(hit.get_collider(),hit.get_collider_shape_index(),hit.get_position(),hit.get_normal())
			return stance.origin+hit.get_travel()
	return Vector3.INF


func _pull_clearance(p: Actor, target: Vector3, hand: Vector3, out := Vector3.ZERO) -> Vector3:
	var above := p.global_transform
	var lift := Vector3.UP*(maxf(target.y,hand.y)+RIM_CLEARANCE-p.position.y)
	var lean := Vector3.ZERO
	var hit := KinematicCollision3D.new()
	if p.test_move(above,lift,hit):
		if out.is_zero_approx() or hit.get_collider_shape_index()!=0 or not hit.get_collider().has_meta(&"bark"):
			return Vector3.INF
		lean = out*RIM_CLEARANCE
		if hit.get_normal().dot(out)<.75 or p.test_move(above,lean):
			return Vector3.INF
		above.origin += lean
		if p.test_move(above,lift):
			return Vector3.INF
	above.origin += lift
	if p.test_move(above,(target-above.origin).slide(Vector3.UP)):
		return Vector3.INF
	return lean


func low_step(p: Actor) -> bool:
	return braced and mode!=Mode.WALL and progress==.0 and lip.y-p.position.y<.7


func pull_height() -> float:
	return lip.y-pull_start.y


func _shift_hold(p: Actor, edge: Vector3, out: Vector3, depth: float) -> bool:
	for inset: float in [.0,depth,-depth]:
		if _ledge(p,edge-normal*inset,out,true,_hold_depth):
			return true
	return false


func _follow_lip(p: Actor, distance: float):
	var step := Vector3.UP.cross(normal)*distance
	var edge := p.position+step-normal*(GAP-RIM_INSET)
	edge.y = lip.y
	var mark := edge-normal*RIM_INSET
	var surface := _ray(p,mark+Vector3.UP*.25,mark-Vector3.UP*.25)
	var out := normal
	if surface:
		var slope: Vector3 = surface.normal.slide(Vector3.UP)
		if slope.dot(normal)>.18:
			out = normal.lerp(slope.normalized(),1.-exp(-10.*absf(distance))).normalized()
	if _shift_hold(p,edge,out,.08):
		blocked = false
		var adjust := (p.position+step-lip).dot(normal)-(GAP-RIM_INSET)
		var limit := absf(distance)*.25
		step -= normal*clampf(adjust,-limit,limit)
		step.y = clampf(lip.y-p.position.y-.24,-absf(distance),absf(distance))
		_travel(p,step)


func _hang(p: Actor, dt: float, speed: float, pull: bool, curved: bool):
	if braced and not pull:
		if absf(motion.x)<=SHIMMY_INPUT:
			return
		if low_step(p):
			if _shimmy_left>.0 and absf(motion.x)>absf(motion.y):
				_follow_lip(p,motion.x*speed*dt*.92)
		elif motion.y<SHIMMY_INPUT:
			mode = Mode.WALL
			footing.clear()
		return
	var shimmy := 1.86*speed
	if absf(motion.x)>.01 and (not curved or _shimmy_left>.0):
		blocked = false
		var tangent := Vector3.UP.cross(normal)
		var along := tangent*(tangent.dot(p.position-lip)+motion.x*shimmy*dt)
		var side := _face(p,lip+normal*GAP+along-Vector3.UP*.27)
		if side:
			var out: Vector3 = side.normal.slide(Vector3.UP).normalized()
			out = normal.lerp(out,1.-exp(-18.*dt) if curved else .24).normalized()
			if curved:
				_shift_hold(p,lip+along,out,.06)
			else:
				_ledge(p,side.position,out,curved)
	var rest := lip+normal*GAP-Vector3.UP*REACH
	if not braced and not (curved and _running and rest.y<p.position.y):
		_travel(p,(rest-p.position).limit_length(maxf(6.7,shimmy+.5)*dt))
	if pull:
		var floor_contact := Support.new()
		var candidate := _landing_point(p,top,normal,floor_contact) if curved else top
		if not candidate.is_finite():
			candidate = top
		_lean = _pull_clearance(p,candidate,lip,normal)
		blocked = not _lean.is_finite()
		if blocked:
			return
		if floor_contact.body:
			footing = floor_contact
		landing = candidate
		pull_start = p.position
		mode = Mode.MANTLE
		progress = .0


func _mantle(p: Actor, dt: float, speed: float, curved: bool):
	var duration := PULL_TIME/sqrt(speed)
	progress = minf(1.,progress+dt/duration)
	var rise := .14 if _lean!=Vector3.ZERO else .0
	var start := pull_start+_lean*smoothstep(.0,.14,progress)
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
	var target := start.lerp(landing,reach)
	var peak := maxf(landing.y,lip.y)+RIM_CLEARANCE
	target.y = lerpf(pull_start.y,peak,lift)
	target.y = lerpf(target.y,landing.y+.035,smoothstep(.81,1.,progress))
	_travel(p,target-p.position)
	if progress>=1.:
		var carry := (landing-start).slide(Vector3.UP)*stride/(.55*duration)
		_stand(p)
		if curved and p.grounded and stride>.0:
			_cooldown = .0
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
	if braced and input.y<=LEDGE_TILT and absf(input.x)>maxf(input.y,SHIMMY_INPUT):
		input.y = minf(input.y,.0)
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
		_mantle(p,dt,speed,curved)
	else:
		var count := ceili(speed)
		var stride := dt/count
		for i in count:
			if mode==Mode.WALL:
				_climb(p,stride*speed,curved)
			elif mode==Mode.LEDGE:
				var ready := _age>(.024 if _running or low_step(p) else .18)
				_hang(p,stride,speed,jump or (input.y>LEDGE_TILT and ready),curved)
			else:
				break
	if mode!=Mode.FREE:
		p.rotation.y = lerp_angle(p.rotation.y,atan2(normal.x,normal.z),1.-exp(-16.*dt))
		p.velocity = (p.position-before)/dt
		if curved and mode==Mode.WALL and p.velocity.y>.1:
			blocked = false
	return true
