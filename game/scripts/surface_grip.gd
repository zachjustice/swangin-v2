extends RefCounted
## Player contact with the oaks and the porch rims. Every motion sweeps the
## same upright capsule used in free flight, including the pull over the lip.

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
# Stick input is already past the radial dead zone. Ignore just the
# residue too small to start a step after smoothing.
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


# An edge press can start and finish between two physics steps. A held
# direction carried into the catch still gets a moment to settle.
func request_drop():
	_drop_requested = mode==Mode.LEDGE


func _push_off(p: Actor, out: Vector3, jump: bool):
	var side := Vector3.UP.cross(out)
	var carry := clampf(p.velocity.dot(side),-p.run_speed*.5,p.run_speed*.5)
	p.velocity = side*carry+out*(8. if jump else 1.8)+Vector3.UP*(Actor.JUMP_SPEED if jump else -1.)
	release()
	if not jump:
		_drop_face = out


# Down and jump need not land on the same tick. Preserve the air jump
# just as if both buttons had arrived while still on the rim.
func jump_after_drop(p: Actor) -> bool:
	if _drop_face==Vector3.ZERO or _cooldown<RELEASE_TIME-DROP_GRACE:
		return false
	_push_off(p,_drop_face,true)
	return true


func spring_normal(p: Actor) -> Vector3:
	if _contact_time<=.0:
		return Vector3.ZERO
	# A rising swing can already be over the lip by the time jump is
	# pressed. Only push away on the way up if the wall is still there.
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


# Look for a place to stand inside the edge and a handhold near its face.
# The thin skirt and braces share a collider, but only the rim has a deck above.
func _ledge(p: Actor, edge: Vector3, out: Vector3) -> bool:
	var high := edge-out*.78
	# A round limb can crest well above the contact at its outer edge.
	high.y = p.position.y+REACH+1.
	var floor_hit := _ray(p,high,high-Vector3.UP*(REACH+.92))
	if not floor_hit or floor_hit.normal.y<cos(p.floor_max_angle):
		return false
	var stand: Vector3 = floor_hit.position
	var rim := stand+out*.66
	var hold := _ray(p,rim+Vector3.UP*.25,rim-Vector3.UP*.76)
	if not hold or hold.collider!=floor_hit.collider:
		return false
	var point: Vector3 = hold.position+out*.12
	var rise := point.y-p.position.y
	if rise<.08 or rise>2.05 or absf(stand.y-point.y)>.65:
		return false
	if mode==Mode.LEDGE and point.distance_to(lip)>.31:
		return false
	lip = point
	top = stand
	normal = out
	if mode!=Mode.LEDGE:
		# Keep climbing in stride only if the hang is still above us.
		# On a curved limb the feet may need to settle below the hold.
		_running = mode==Mode.WALL and motion.y>.7 and p.velocity.y>2. and rise>=REACH
		_age = .0
		mode = Mode.LEDGE
	return true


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
	# Let a dash resolve its strike before a brush with bark kills its speed.
	if p.dash_cooldown>Actor.DASH_PERIOD-.45:
		return
	var contacts := p.get_slide_collision_count()
	# A rope can absorb the impact just before release. The next sweep
	# then runs parallel to the wood, so check that it is still within reach.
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
		var n := hit.get_normal()
		if absf(n.y)>.72 or not hit.get_collider().has_meta(&"bark"):
			continue
		var out := n.slide(Vector3.UP).normalized()
		var inward := -wish.dot(out)
		# A slow slide around a curved trunk can be parallel to the face
		# we hit even as the next face turns away underneath us.
		var approach := -incoming.dot(_swing_face if i==contacts and slow else out)
		# An easy brush can catch even near the apex or almost sideways.
		# Keep fast glances moving unless the player turns into the wood.
		var along := absf(incoming.dot(Vector3.UP.cross(out)))
		if approach<-.2 or (not slow and along>2. and approach<along*.42 and inward<.2):
			continue
		if p.hooked:
			_swing_face = out
			_contact_time = SPRING_WINDOW
			return
		if inward<-.2:
			continue
		if p.grounded:
			# Keep walking across seams and past the foot of a trunk. A
			# forward run into an upright face can flow straight up it.
			if absf(n.y)>.55 or hit.get_collider_shape_index()!=0:
				continue
			# A wall stops a run, then held sideways or backward input
			# keeps pressing at bump speed. Allow a gentle forward tilt.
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
		# Stop below an overhang or on real footing. A steeper seam
		# between trunk and limb still lets the boots slide around it.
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


func _climb(p: Actor, dt: float):
	if motion.is_zero_approx():
		return
	var right := Vector3.UP.cross(normal)
	var step := (right*motion.x*2.45+Vector3.UP*motion.y*2.8)*dt
	var center := p.chest()+step
	var side := _face(p,center)
	if not side:
		side = _face(p,center-Vector3.UP*.53)
	if not side:
		side = _face(p,center+Vector3.UP*.48)
	if not side or side.shape!=0:
		return
	var out: Vector3 = side.normal.slide(Vector3.UP).normalized()
	normal = normal.lerp(out,1.-exp(-18.*dt)).normalized()
	if motion.y>=.0 and _ledge(p,side.position,normal):
		return
	# Follow the slope without turning inward pressure into an upward slide.
	# On a leaning trunk the ends of the capsule touch before its midpoint.
	var surface: Vector3 = side.normal
	step -= normal*step.dot(surface)/maxf(.3,normal.dot(surface))
	var contact := _travel(p,step)
	if motion.y<-.1 and contact.y>=cos(p.floor_max_angle):
		_stand(p)
		return
	var gap := normal.dot(p.chest()-side.position)
	if absf(GAP-gap)>.001:
		p.move_and_collide(normal*clampf(GAP-gap,-3.*dt,3.*dt))


func _hang(p: Actor, dt: float, speed: float, pull: bool):
	var shimmy := 1.86*speed
	if absf(motion.x)>.01:
		blocked = false
		# Advance from the body, so hands cannot slide past a blocked capsule.
		var tangent := Vector3.UP.cross(normal)
		var along := tangent*(tangent.dot(p.position-lip)+motion.x*shimmy*dt)
		var side := _face(p,lip+normal*GAP+along-Vector3.UP*.27)
		if side:
			var out: Vector3 = side.normal.slide(Vector3.UP).normalized()
			_ledge(p,side.position,normal.lerp(out,.24).normalized())
	var rest := lip+normal*GAP-Vector3.UP*REACH
	# Let the feet settle below a fresh hold at a natural pace, even when
	# the player has increased lateral travel to its maximum.
	_travel(p,(rest-p.position).limit_length(maxf(6.7,shimmy+.5)*dt))
	if pull:
		var above := p.global_transform
		var lift := maxf(top.y,lip.y)+.16-p.position.y
		var hit := KinematicCollision3D.new()
		_lean = Vector3.ZERO
		if p.test_move(above,Vector3.UP*lift,hit):
			# A rounded rim can bulge just past the resting capsule. Lean
			# clear of living bark (Heartwood shape zero). The deck and
			# trusses share its collider. A roof or rail must still block.
			blocked = true
			if hit.get_collider_shape_index()!=0 or not hit.get_collider().has_meta(&"bark"):
				return
			if hit.get_normal().dot(normal)<.75:
				return
			_lean = normal*RIM_CLEARANCE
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
		# Keep the upward velocity at the start and the forward velocity
		# at the end. Ease to a stop if the player lets go on the way up.
		if rise==.0:
			var up := minf(1.,progress/.62)
			lift += .78*up*(1.-up)*(1.-up)
		stride = smoothstep(.2,.9,motion.y)
		var across := maxf(.0,(progress-.45)/.55)
		reach -= stride*across*across*(1.-across)
	var target := start.lerp(top,reach)
	var peak := maxf(top.y,lip.y)+.16
	target.y = lerpf(_start.y,peak,lift)
	target.y = lerpf(target.y,top.y+.035,smoothstep(.81,1.,progress))
	_travel(p,target-p.position)
	if progress>=1.:
		var carry := (top-start).slide(Vector3.UP)*stride/(.55*duration)
		_stand(p)
		if p.grounded and carry.length_squared()>1.:
			# A thin branch may end immediately behind the lip.
			var step := p.position+carry.normalized()*.9
			var floor_hit := _ray(p,step+Vector3.UP*.2,step-Vector3.UP*.36)
			if floor_hit and floor_hit.normal.y>=cos(p.floor_max_angle):
				p.velocity = carry.limit_length(p.run_speed)


# The hint and the jump remember lateral input for two ticks after
# release, regardless of shimmy speed. Up still pulls over a clear lip.
func jumps_away(input: Vector2) -> bool:
	var moving := absf(input.x)>SHIMMY_INPUT or _shimmy_left>.0
	return mode==Mode.WALL or input.y<-.35 or (mode==Mode.LEDGE
			and (_drop_requested or blocked or (moving and input.y<=LEDGE_TILT)))


# Return false for a jump or drop so normal flight takes over this tick.
func traverse(p: Actor, input: Vector2, jump: bool, dt: float, speed: float) -> bool:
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
		# Keep the hand and knee transfers readable at high climbing speeds.
		_mantle(p,dt,speed)
	else:
		# Follow the changing surface in small sweeps so a high speed setting
		# cannot skip a rim or round a corner before the next handhold test.
		var count := ceili(speed)
		var stride := dt/count
		for i in count:
			if mode==Mode.WALL:
				_climb(p,stride*speed)
			elif mode==Mode.LEDGE:
				var ready := _age>(.024 if _running else .18)
				_hang(p,stride,speed,jump or (input.y>LEDGE_TILT and ready))
			else:
				break
	if mode!=Mode.FREE:
		p.rotation.y = lerp_angle(p.rotation.y,atan2(normal.x,normal.z),1.-exp(-16.*dt))
		p.velocity = (p.position-before)/dt
	return true
