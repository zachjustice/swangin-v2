extends RefCounted

const CameraRig := preload("res://scripts/chase_clearance.gd")
const Duel := CameraRig.Duel
const MIN_AUTO_ARM := CameraRig.MIN_AUTO_ARM


static func _manual_return(lens: CameraRig, origin: Vector3, desired: Vector3, future: Vector3, steer: Vector3, dt: float) -> Vector3:
	var view := Basis.from_euler(Vector3(lens.pitch,lens.yaw,lens._bank))
	steer = view*lens._frame_limit(view.transposed()*steer).normalized()
	var turn := lens._arc.angle_to(steer)
	if turn>5.2*dt:
		steer = lens._arc.slerp(steer,5.2*dt/turn)
	var reach := maxf(lens.distance-30.*dt,minf(4.71,desired.length()))
	var arm := steer*reach
	var room := lens._travel(origin,arm)
	var forecast := lens._travel(future,arm) if future!=origin else room
	if room<lens.distance-.65 and lens._overhead<.01:
		var previous := (lens.position-origin).normalized()*reach
		var clear := lens._travel(origin,previous)
		if clear<=room+.3:
			for lift: float in [.22,.52]:
				previous = arm+Vector3.UP*lift
				if not lens._on_line:
					var local := view.transposed()*previous
					if lens._frame_limit(local)!=local:
						break
				clear = lens._travel(origin,previous)
				if clear>room+.3:
					break
		if clear>room+.3:
			arm = previous
			steer = arm.normalized()
			room = clear
			forecast = minf(forecast,lens._travel(future,arm))
	lens._arc = steer
	if steer.dot(desired.normalized())>.999 and minf(forecast,room)>3.45:
		var glide := future==origin and not lens._on_line and lens.session.player.velocity.y< -3.
		if not glide or lens._travel(origin+lens.session.player.velocity*.167,desired)>3.45:
			lens._arc = Vector3.ZERO
	return _place_arm(lens,origin,arm,room,forecast,dt)


static func _descent(lens: CameraRig, origin: Vector3, want: Vector3, velocity: Vector3) -> Vector3:
	var fall := velocity*.296
	fall *= lens._sweep(origin-Vector3.UP*.63,fall)
	if fall.length_squared()<4.:
		return Vector3.ZERO
	var prev := (lens.position-origin).normalized() if lens._arc==Vector3.ZERO else lens._arc
	var best := -INF
	var choice := Vector3.ZERO
	for j: int in [0,-1,1,-2,2,-3,3,-4,4,-5,5,-6,6,-7,7]:
		var direction := want.rotated(Vector3.UP,float(j)*.307)
		var alignment := .74*want.dot(direction)+1.17*prev.dot(direction)
		if alignment+4.7<=best:
			continue
		var span := 4.7
		for r: float in [.72,1.22,1.83,2.51,3.18,3.89,4.65]:
			if lens._sweep(origin+direction*r,fall)<1.:
				span = r
				break
		if j==0 and span>=4.7:
			return Vector3.ZERO
		if span+alignment>best and lens._sweep(origin,direction*minf(4.7,span))>=1.:
			best = span+alignment
			choice = direction
	return choice


static func _low_shot(lens: CameraRig, origin: Vector3, desired: Vector3, future: Vector3,
		dt: float, tilt: float, descent := Vector3.ZERO) -> Vector3:
	var want := desired.normalized()
	var prev := lens._arc
	if prev==Vector3.ZERO:
		prev = want if lens._reset or not lens.hero_visible else (lens.position-origin).normalized()
	var move := (lens.session.player.velocity*.36).limit_length(6.65)
	var ahead := origin
	if future!=origin:
		ahead += move.normalized()*lens._probe(origin,move)
	var shift := lens.session.player.velocity.length()*.119
	var soon := origin.lerp(ahead,minf(1.,shift/maxf(.01,origin.distance_to(ahead))))
	var choice := lens._find_arc(origin,desired,prev,soon,ahead) if descent==Vector3.ZERO else descent
	var steer := lens._follow_arc(origin,prev,choice,want,soon,dt)
	if lens._manual:
		return _manual_return(lens,origin,desired,future,steer,dt)
	var room := lens._clear_arc(origin,prev,choice,steer)
	var step := prev.angle_to(lens._arc)
	var edge := lens._framing_ledge()
	var limit := (5.2 if absf(lens.basis.x.dot(prev))>.35 else 10.)*dt
	if edge:
		limit = 3.4*dt
	if step>limit and not lens._reset:
		var closer := prev.slerp(lens._arc,limit/step)
		var arm := closer*4.81
		var clear := lens._travel(origin,arm)
		if clear>=arm.length() or (lens._on_line and lens.distance<1.45) or (edge and clear>=lens.distance):
			lens._arc = closer
			room = clear
	var adjusted := lens._arc
	if adjusted.dot(want)>.998 and room>3.45:
		lens._arc = Vector3.ZERO
	var eased := lerpf(lens.distance,minf(4.71,desired.length()),1.-exp(-8.3*dt))
	if lens.distance>4.71 and lens._dropping_past_edge():
		eased = minf(eased,move_toward(lens.distance,4.71,30.*dt))
	if room>=4.8 and eased>room:
		var extended := lens._travel(origin,adjusted*eased)
		if extended<MIN_AUTO_ARM and lens._sweep(origin,prev*eased)>=1.:
			lens._arc = prev
			adjusted = prev
			room = eased
		else:
			room = maxf(room,extended) if edge else extended
	var angle := atan2(adjusted.x,adjusted.z)
	var lateral := clampf(wrapf(atan2(desired.x,desired.z)-lens.yaw,-PI,PI),-.42,.42)
	var vertical := clampf(lens.pitch+tilt+asin(clampf(want.y,-1.,1.)),-.17,.26)
	var align := wrapf(angle-lateral-lens.yaw,-PI,PI)
	if lens._deflected:
		align -= clampf(align*.58,-.39,.39)
	lens._offset = Vector2(align,vertical-lens.pitch-asin(clampf(adjusted.y,-1.,1.)))
	lens.distance = minf(room,eased)
	lens.hero_occlusion = 1.-smoothstep(1.14,2.36,lens.distance)
	lens.hero_visible = lens.hero_occlusion<.999
	return origin+adjusted*lens.distance


static func _perch_view(lens: CameraRig, origin: Vector3, target: Vector3, fallback: Vector3) -> Vector3:
	var line := origin-target
	var space := lens.get_world_3d().direct_space_state
	var forward := line.normalized()
	var rear := atan2(line.x,line.z)
	var preferred := fallback.normalized()
	var margin := lens.session.anchor_radius()+.08
	var best := -INF
	var arm := Vector3.ZERO
	for step: int in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6,-6,7,-7]:
		var angle := rear+step*.397
		var dir := Vector3(sin(angle),.0,cos(angle))
		for slope: float in [-.38,.02,-.86,-.21,.25,-1.75]:
			var axis := (dir+Vector3.UP*slope).normalized()
			var aim := axis.dot(preferred)+axis.dot(forward)
			if aim+2.4<best:
				continue
			lens._probe_ray.from = origin
			lens._probe_ray.to = origin+axis*4.88
			var hit := space.intersect_ray(lens._probe_ray)
			var room := origin.distance_to(hit.position)-.32 if hit else 4.88
			if room<1.75:
				continue
			for reach: float in [room,minf(room*.72,3.12),2.05]:
				if reach<1.75 or reach>room:
					continue
				var candidate := axis*reach
				var ray := (line+candidate).normalized()
				var value := aim+_spacing(axis,ray,reach)
				if value<=best:
					continue
				var eye := lens.session._view_ray(origin+candidate,target)
				if eye and eye.position.distance_to(target)>margin:
					continue
				if lens._probe(origin+candidate,-candidate)<reach-.01 or lens._sweep(origin,candidate)<1.:
					continue
				best = value
				arm = candidate
				if best>3.62:
					return arm
				break
	return arm


static func _spacing(axis: Vector3, ray: Vector3, reach: float) -> float:
	var middle := axis+ray
	var plane := Vector2(middle.x,middle.z).length()
	if plane<.04 or axis.dot(ray)<-.39:
		return -INF
	var horizon := Vector3(-middle.z,.0,middle.x)/plane
	var direction := middle.normalized()
	var up := horizon.cross(direction)
	var width := absf(horizon.dot(axis))
	var height := up.dot(axis)
	var ratio := maxf(width*1.25,absf(height)*2.14)/maxf(.01,axis.dot(direction))
	var value := minf(2.4,reach*.55)-absf(ratio-.68)-6.*maxf(.0,ratio-1.)
	var gap := maxf(width*1.52,height)
	value -= 2.94*(1.-smoothstep(.17,.68,gap*reach))
	value -= 1.24*(1.-smoothstep(-.13,.16,height))
	return value


static func _above_lip(lens: CameraRig, origin: Vector3, dt: float) -> Vector3:
	var rise := Vector3.UP*1.72
	if lens._sweep(origin,rise)<1.:
		return Vector3.ZERO
	var view := Basis.from_euler(Vector3(lens.pitch,lens.yaw,lens._bank))
	var reach := move_toward(lens.distance,MIN_AUTO_ARM,dt*30.)
	var side := move_toward(view.x.dot(lens.position-origin),.0,dt*16.)/reach
	for i in range(4,27):
		var arm := view*Vector3(side,.04*i,1.).normalized()*reach
		var focus := origin if lens.session._grove.solo else origin+Vector3.UP*.40
		if lens._sweep(origin+rise,arm-rise)==1. and not lens.session._view_ray(origin+arm,focus):
			lens.distance = reach
			lens.hero_occlusion = 1.-smoothstep(1.14,2.36,lens.distance)
			lens.hero_visible = lens.hero_occlusion<.999
			return arm
	return Vector3.ZERO


static func resolve(lens: CameraRig, origin: Vector3, dest: Vector3, velocity: Vector3, turn: Vector2, dt: float) -> Vector3:
	var arm := dest-origin
	if not lens._manual or lens._arc!=Vector3.ZERO:
		lens._sliding = false
	if lens.session.has_recovery_target() and lens.session.player.grounded and velocity.length_squared()<.32:
		if lens._reset:
			lens._perch_arm = _perch_view(lens,origin,lens.session.recovery_target(),arm)
		if lens._perch_arm!=Vector3.ZERO and lens._sweep(origin,lens._perch_arm)>=1.:
			lens._arc = lens._perch_arm.normalized()
			var direction := atan2(lens._arc.x,lens._arc.z)
			lens._offset = Vector2(wrapf(direction-lens.yaw,-PI,PI),-asin(clampf(lens._arc.y,-1.,1.))-lens.pitch)
			lens.distance = lens._perch_arm.length()
			lens.hero_occlusion = 1.-smoothstep(1.14,2.36,lens.distance)
			lens.hero_visible = lens.hero_occlusion<.999
			return origin+lens._perch_arm
	lens._perch_arm = Vector3.ZERO
	var remaining := lens._travel(origin,arm)
	var future := origin
	var forecast := arm.length()
	var beyond := Vector3.ZERO
	var dropping := lens._manual_drop()
	if velocity.length_squared()>28. or dropping:
		var motion := velocity*(.202 if velocity.y>5. else .167)
		var ahead := motion.limit_length(3.32)
		if motion!=ahead:
			beyond = motion
		future = origin+ahead
		forecast = lens._travel(future,arm)
		if lens.session.player.grounded and ahead.dot(arm)<.0 and forecast<remaining:
			var wall := lens._sweep(origin,ahead)
			if wall<1.:
				future = origin+ahead*wall
				forecast = lens._travel(future,arm)
		elif ahead.y<-.4 and forecast<remaining:
			var step := lens._sweep(origin-Vector3.UP*.73,ahead)
			if step<1.:
				future = origin+ahead*step
				forecast = lens._travel(future,arm)
	if future!=origin and remaining+.65<minf(lens.distance,forecast):
		for nearby: Vector3 in [arm+Vector3.UP*.10,arm-Vector3.UP*.18,
				arm.rotated(Vector3.UP,.05),arm.rotated(Vector3.UP,-.05)]:
			if lens._sweep(origin,nearby)>=1.:
				forecast = lens._travel(future,nearby)
				if nearby.y<=arm.y:
					forecast = minf(forecast,remaining)
				arm = nearby
				remaining = arm.length()
				break
	var edge := lens._framing_ledge()
	if lens._aiming_up():
		turn.y = .0
	elif lens._manual and lens.session._grove.solo and not lens.session.free_look and lens._overhead<.01:
		var room := minf(remaining,forecast)
		if turn!=Vector2.ZERO and lens._arc!=Vector3.ZERO:
			room = minf(forecast,lens.distance+.22)
		if room<MIN_AUTO_ARM and (turn==Vector2.ZERO or lens._on_line):
			lens._manual = false
			lens._deflected = lens._on_line
	if lens._manual:
		var low := arm.y<1.02 and lens.distance<=MIN_AUTO_ARM
		var reach := MIN_AUTO_ARM + (30.*dt if lens._arc!=Vector3.ZERO else .0)
		var blocked := edge and ((turn!=Vector2.ZERO and lens.distance<=reach) or (low and lens._arc==Vector3.ZERO))
		if dropping and (remaining<1.45 or (low and forecast<1.45)) and lens._can_frame_ledge():
			blocked = not lens._dropping_past_edge(arm.length()) and lens._sweep(origin+Vector3.UP*1.02,arm)==1.
		if blocked:
			var lifted := _above_lip(lens,origin,dt)
			if lifted!=Vector3.ZERO:
				if edge:
					lens._arc = lifted.normalized()
				return origin+lifted
	if lens._manual and edge and minf(remaining,forecast)<MIN_AUTO_ARM:
		if turn==Vector2.ZERO and (lens._arc==Vector3.ZERO or lens.hero_visible):
			lens._manual = false
		elif lens._arc==Vector3.ZERO:
			lens._arc = arm.normalized()
			return _low_shot(lens,origin,arm,future,dt,.0)
	if lens._manual:
		if lens._arc!=Vector3.ZERO:
			lens._arc = lens._arc.rotated(Vector3.UP,turn.x)
			lens._arc = lens._arc.rotated(Vector3.RIGHT.rotated(Vector3.UP,lens.yaw),turn.y)
			return _low_shot(lens,origin,arm,future,dt,.0)
		if lens._on_line and future!=origin and forecast>MIN_AUTO_ARM:
			forecast = minf(forecast,maxf(MIN_AUTO_ARM,lens._travel(origin.lerp(future,.34),arm)))
		if dropping and future.y<origin.y-1. and remaining>1.45 and forecast>1.45:
			var room := minf(lens._travel(origin.lerp(future,.34),arm),lens._travel(origin.lerp(future,.67),arm))
			if room<forecast and lens._sweep(origin-Vector3.UP*.73,future-origin)>=1.:
				forecast = room
		if turn!=Vector2.ZERO:
			var lead := (turn*(.13/dt)).limit_length(.45)
			var right := Vector3.RIGHT.rotated(Vector3.UP,lens.yaw)
			for t: float in [.25,.5,.75,1.]:
				var next := arm.rotated(right,lead.y*t).rotated(Vector3.UP,lead.x*t)
				forecast = minf(forecast,lens._travel(origin,next)+t*.5)
		return _place_arm(lens,origin,arm,remaining,forecast,dt,dropping)
	var high := arm
	var room := minf(remaining,forecast)
	var rising := velocity.y>5. and not lens.session.player.grounded
	var level := arm if rising else lens._floor_slide(origin,arm,room)
	arm = lens._under(origin,level,future,room,dt)
	var tilt := .0
	if arm!=high:
		var mid := asin(clampf(level.normalized().y,-1.,1.))
		tilt = .729*(asin(clampf(high.normalized().y,-1.,1.))-mid)
		tilt = minf(tilt,.312-lens.pitch-mid)
		tilt += .84*(mid-asin(clampf(arm.normalized().y,-1.,1.)))
		remaining = lens._travel(origin,arm)
		forecast = lens._travel(future,arm) if future!=origin else arm.length()
		room = minf(remaining,forecast)
	var height := lens.session._grove.spawn_points[lens.session.nearest_pad].y
	var high_line := origin.y>height+1.81 and (velocity.y>2. or lens.session.player.hooked)
	var descent := Vector3.ZERO
	if lens.session._grove.solo and not lens._on_line and not lens.session.player.grounded and velocity.y< -19.:
		descent = _descent(lens,origin,arm.normalized(),velocity)
	var near_fork := lens.session._grove.solo or edge or rising or (not lens.session.player.grounded and (origin.y<height-.24 or high_line))
	var clearance := lerpf(3.65,2.88,lens._overhang)
	if descent!=Vector3.ZERO or lens._arc!=Vector3.ZERO or (near_fork and room<clearance) or (lens._on_line and arm.y>-.7 and
			not lens.session.player.grounded and lens._masks_head(origin,arm)):
		lens._swing_side = .0
		lens._clear_hold = .0
		return _low_shot(lens,origin,arm,future,dt,tilt,descent)
	var low := arm
	arm = lens._slip(origin,arm,future,room,dt)
	var length := maxf(.01,arm.length())
	if low!=arm:
		remaining = lens._travel(origin,arm)
		forecast = lens._travel(future,arm) if future!=origin else length
	if future!=origin and velocity.y< -4.:
		forecast = minf(forecast,lens._travel(origin.lerp(future,.34),arm))
		if beyond!=Vector3.ZERO and lens._dropping_past_edge(length):
			var far_room := lens._travel(origin+beyond,arm)
			if far_room<forecast and lens._sweep(origin-Vector3.UP*.73,beyond)>=1.:
				forecast = far_room
	lens._offset.y += tilt*(1.-.56*absf(lens._swing_side))
	if remaining<2.18:
		lens._swing_side = .0
		lens._clear_hold = .0
		return _low_shot(lens,origin,low,future,dt,tilt)
	return _place_arm(lens,origin,arm,remaining,forecast,dt)


static func _manual_slide(lens: CameraRig, origin: Vector3, arm: Vector3, reach: float, remaining: float, dt: float) -> Vector3:
	var turn := angle_difference(lens.rotation.y,lens.yaw)
	if not lens._sliding and lens.session.player.grounded and remaining>1.45 and absf(turn)>8.*dt:
		return Vector3.ZERO
	var view := Basis.from_euler(Vector3(lens.pitch,lens.yaw,lens._bank))
	var blocked := remaining<reach
	if blocked:
		if lens._dropping_past_edge(arm.length()) or lens._overhead>.01:
			reach = move_toward(lens.distance,1.5,dt*30.)
		elif (lens.session.player as Duel.Climber).grip.mode==Duel.Climber.SurfaceGrip.Mode.LEDGE:
			reach = move_toward(lens.distance,4.31,dt*14.)
		else:
			reach = move_toward(lens.distance,3.2 if lens.session.player.grounded else 3.8,dt*22.)
	var prior := (lens.position-origin).rotated(Vector3.UP,turn).normalized()*reach
	var next := prior
	if not blocked:
		var target := arm.normalized()*reach
		next = prior.move_toward(target,dt*22.)
		if next==target:
			return Vector3.ZERO
	elif not lens._on_line and lens.session._view_ray(origin+prior,origin+Vector3.UP*.25):
		next.y += dt*16.
	var rise := Vector3.UP*1.02
	for nearby: Vector3 in [next,prior,prior+Vector3.UP*.24,prior+view.x*.32,
			prior-view.x*.32,prior-Vector3.UP*.32,prior+Vector3.UP*.52,prior+view.x*.64,prior-view.x*.64]:
		var local := lens._frame_limit(view.transposed()*nearby,true)
		var shift := view*local.normalized()*reach
		if lens._travel(origin,shift)>=shift.length():
			return shift
		var focus := origin if lens.session._grove.solo else origin+Vector3.UP*.65
		if shift.y>.0 and lens._sweep(origin,rise)==1. and lens._sweep(origin+rise,shift-rise)==1. and not lens.session._view_ray(
				origin+shift,focus):
			return shift
	return Vector3.ZERO


static func _place_arm(lens: CameraRig, origin: Vector3,arm: Vector3,remaining: float,forecast: float,dt: float,
		dropping := lens._manual_drop()) -> Vector3:
	var length := maxf(.01,arm.length())
	var allow_close := lens._manual and not lens._framing_ledge() and not (lens._on_line and lens.session._grove.solo)
	var target := maxf(1.5 if allow_close else MIN_AUTO_ARM,forecast)
	if lens.weapon_aim() and forecast<1.45 and lens._manual:
		target = maxf(.2,forecast)
	var speed := 30. if lens._manual or lens._dropping_past_edge(length) else 21.
	if dropping and forecast<1.45:
		speed = 42.
	var eased := (move_toward(lens.distance,target,dt*speed) if target<lens.distance
			else lerpf(lens.distance,target,1.-exp(-8.3*dt)))
	if lens._manual and lens._arc==Vector3.ZERO and not lens._reset and lens.distance>2.36 and (
			lens._sliding or (lens._overhead<.01 and lens.distance-remaining>.8)):
		var slide := _manual_slide(lens,origin,arm,eased,remaining,dt)
		lens._sliding = slide!=Vector3.ZERO
		if lens._sliding:
			arm = slide
			length = slide.length()
			remaining = length
			eased = length
	else:
		lens._sliding = false
	if eased-remaining>.42 and not lens._manual and not lens._reset:
		for nearby: Vector3 in [arm+Vector3.UP*.37,arm.rotated(Vector3.UP,.05),arm.rotated(Vector3.UP,-.05)]:
			if lens._sweep(origin,nearby.normalized()*eased)>=1.:
				arm = nearby.normalized()*length
				remaining = eased
				break
	if dropping and eased>lens.distance:
		if (lens.session.player as Duel.Climber).air_braking:
			eased = minf(eased,maxf(lens.distance,lens._travel(origin+Vector3.UP*.15,arm)))
		if lens.distance<1.45 and lens._sweep(lens.position,origin+arm*(eased/length)-lens.position)<1.:
			eased = lens.distance
	lens.distance = minf(remaining,eased)
	var destination := origin+arm*(lens.distance/length)
	lens.hero_occlusion = 1.-smoothstep(1.14,2.36,lens.distance)
	lens.hero_visible = lens.hero_occlusion<.999
	if lens.distance<1.45 and not dropping:
		var offset := Vector3.UP*.79
		var eye := origin+Vector3.UP*lens._travel(origin,offset)
		var lateral := arm*(minf(lens.distance,.19)/length)
		var close := eye+arm.normalized()*lens._travel(eye,lateral)
		destination = close.lerp(destination,smoothstep(.55,1.45,lens.distance))
	return destination
