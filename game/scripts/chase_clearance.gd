extends Camera3D

const Duel := preload("res://scripts/duel.gd")
const PITCH := .20
const YAW := .13
const MIN_AUTO_ARM := 2.64

var session: Duel
var yaw := YAW
var pitch := PITCH
var distance := 5.15
var hero_visible := true
var hero_occlusion := 0.
var auto_pan := true
var _manual := false
var _overhead := .0
var _overhang := .0
var _bank := 0.
var _fall_room := .0
var _reset := false
var _pulse := .0
var _probe_ray := PhysicsRayQueryParameters3D.new()
var _guard := PhysicsShapeQueryParameters3D.new()
var _eye_guard := PhysicsShapeQueryParameters3D.new()
var _on_line := false
var _swing_side := .0
var _air_turn := .0
var _headroom := .0
var _dip := .0
var _clear_hold := .0
var _offset := Vector2.ZERO
var _arc := Vector3.ZERO
var _recovery_aim_bias := Vector2.ZERO
var _perch_arm := Vector3.ZERO
var _sliding := false
var _deflected := false


func refresh_shelters():
	var shelters: Array[RID] = []
	for hut: StaticBody3D in get_tree().get_nodes_in_group("shelter"):
		shelters.append(hut.get_rid())
	for pole in session._grove.outposts.poles:
		shelters.append(pole.get_rid())
	_guard.exclude = shelters
	_eye_guard.exclude = shelters
	_probe_ray.exclude = shelters


func _clear_detour():
	_sliding = false
	_deflected = false
	_arc = Vector3.ZERO
	_recovery_aim_bias = Vector2.ZERO
	_perch_arm = Vector3.ZERO
	_swing_side = .0
	_dip = .0
	_headroom = .0
	_clear_hold = .0
	_offset = Vector2.ZERO


func _frame_limit(local: Vector3, allow_low := false) -> Vector3:
	var vertical := tan(deg_to_rad((fov-_pulse)*.5))
	var viewport := get_viewport().get_visible_rect().size
	var width := vertical*minf(1.778,viewport.aspect())
	var z := maxf(.1,local.z)
	var lower := .684+.24*smoothstep(.0,.32,_recovery_aim_bias.length())
	var limit := Vector3(width*.778*z,vertical*lower*z,z)
	if _manual and _on_line:
		var side := width*.38*z
		return Vector3(clampf(local.x,-side,side),clampf(local.y,.0,limit.y),z)
	var bottom := vertical*.975*z if allow_low else limit.y
	return Vector3(clampf(local.x,-limit.x,limit.x),clampf(local.y,-limit.y,bottom),z)


func _compose(pose: Basis, arm: Vector3) -> Basis:
	var local := pose.transposed()*arm
	var aimed := _frame_limit(local)
	if local==aimed or arm.length_squared()<.16:
		return pose
	var ray := aimed.normalized().rotated(Vector3.BACK,_bank)
	var side := Vector2(arm.x,arm.z).length()
	var lateral := clampf(ray.x*arm.length(),-side*.999,side*.999)
	var forward := sqrt(maxf(.0,side*side-lateral*lateral))
	var turn := atan2(arm.x,arm.z)-atan2(lateral,forward)
	var tilt := atan2(ray.y,ray.z)-atan2(arm.y,forward)
	return Basis.from_euler(Vector3(clampf(tilt,-1.46,1.46),turn,_bank))


func _travel(origin: Vector3, arm: Vector3) -> float:
	if arm.length_squared()<.00001:
		return 0.
	var length := arm.length()
	var hit := _sweep(origin,arm)
	var edge := _manual and _framing_ledge()
	var rail := 2.84 if session.player.grounded or edge else 1.2
	if hit*length<rail and length>3. and arm.y>.54 and not _manual_drop() and (
			session.player.grounded or basis.z.dot(arm)>.0):
		var rise := Vector3.UP*(1.02 if edge else .775)
		if _sweep(origin,rise)==1. and _sweep(origin+rise,arm-rise)==1. and (
				not session._grove.solo or not session._view_ray(origin+arm,origin)):
			return length
	return maxf(.0,hit*length-(.076 if hit<1. else .0))


func _crosses_timber(origin: Vector3, step: Vector3) -> bool:
	var half := get_camera_projection().get_viewport_half_extents()
	_eye_guard.shape.radius = sqrt(near*near+half.length_squared())
	return _sweep(origin,step,_eye_guard)<1.


func _sweep(origin: Vector3, arm: Vector3, guard := _guard) -> float:
	guard.transform = Transform3D(Basis.IDENTITY,origin)
	guard.motion = arm
	return get_world_3d().direct_space_state.cast_motion(guard)[0]


func _probe(origin: Vector3,arm: Vector3) -> float:
	var length := arm.length()
	if length<.001:
		return 0.
	var state := get_world_3d().direct_space_state
	var axis := Vector3.RIGHT if absf(arm.y)>length*.999 else Vector3.UP
	var left := arm.cross(axis).normalized()*.235
	var top := left.cross(arm).normalized()*.235
	var result := length
	for delta: Vector3 in [Vector3.ZERO,left,-left,top,-top]:
		_probe_ray.from = origin+delta
		_probe_ray.to = _probe_ray.from+arm
		var hit := state.intersect_ray(_probe_ray)
		if hit:
			var margin := .304 if delta==Vector3.ZERO else .13
			result = minf(result,maxf(.0,_probe_ray.from.distance_to(hit.position)-margin))
			if result<1.5:
				break
	return result


func _aside(arm: Vector3, side: float) -> Vector3:
	var range_xz := Vector2(arm.x,arm.z).length()
	var turn := yaw+.865*side
	return Vector3(sin(turn)*range_xz,maxf(arm.y,range_xz*.32),cos(turn)*range_xz)


func _slip(origin: Vector3, arm: Vector3, future: Vector3, room: float, dt: float) -> Vector3:
	var desired := .0
	if room<2.84 and absf(pitch)<.79:
		var best := room+.68
		for side: float in [-1.,1.]:
			var escape := _aside(arm,side)
			var now := _travel(origin,escape)
			var after := _travel(future,escape) if future!=origin else now
			var turn := side
			var hand := side*_swing_side
			var blocked := distance<3.34 or hand>1.
			if _air_turn>.52 and hand>.28 and (minf(now,after)<3.84 or blocked):
				var outside := _aside(arm,side*1.67)
				var extra := _travel(origin,outside)
				var soon := _travel(future,outside) if future!=origin else extra
				if extra>3.62 and (minf(extra,soon)>minf(now,after)+.36 or blocked):
					soon = maxf(soon,extra*.67)
					turn *= 1.67
					now = extra
					after = soon
			if now<2.35:
				continue
			var score := minf(now,after)+1.55*side*_swing_side
			if score>best and after>1.72:
				best = score
				desired = turn
	if desired!=.0:
		_clear_hold = .226
	elif _clear_hold>0.:
		_clear_hold -= dt
		desired = signf(_swing_side)*maxf(1.,absf(_swing_side))
	var speed := 6.62 if absf(desired)>1. else (5.35 if desired!=.0 else 2.74)
	_swing_side = move_toward(_swing_side,desired,speed*dt)
	_offset = Vector2.ZERO
	if _swing_side==.0:
		return arm
	var weight := smoothstep(.0,1.,absf(_swing_side))
	var turn := signf(_swing_side)*maxf(1.,absf(_swing_side))
	var shift := arm.lerp(_aside(arm,turn),weight)
	if shift.length_squared()<2.75*2.75:
		shift = shift.normalized()*minf(2.75,arm.length())
	var correction := wrapf(atan2(shift.x,shift.z)-atan2(arm.x,arm.z),-PI,PI)
	_offset.x = correction*lerpf(.43,.78,_air_turn)
	_offset.y = (-asin(clampf(shift.normalized().y,-1.,1.))-pitch)*weight*.59
	return shift


func _under(origin: Vector3,arm: Vector3,future: Vector3,room: float,dt: float) -> Vector3:
	var can_dip := arm.y>1.96 and pitch<-.118 and pitch>-1.08
	var lower := Vector3(arm.x,.62,arm.z).normalized()*arm.length()
	if can_dip and room<minf(5.22,arm.length()*.91):
		var now := _travel(origin,lower)
		var soon := _travel(future,lower) if future!=origin else now
		if now>3.8 and maxf(now,soon)>room+.54:
			_headroom = .244
	_headroom = maxf(.0,_headroom-dt)
	var active := _headroom>.0 and can_dip
	_dip = move_toward(_dip,1. if active else .0,dt*(6.4 if active else 3.07))
	if _dip<=.0:
		return arm
	return arm.slerp(lower,.738*smoothstep(.0,1.,_dip))


func _floor_slide(origin: Vector3,arm: Vector3,room: float) -> Vector3:
	if pitch<.12 or arm.y>.60:
		return arm
	var view := Vector3(sin(yaw),.0,cos(yaw))
	var skid := arm+view*maxf(.0,3.42-view.dot(arm))
	var at := Vector2(origin.x,origin.z)
	var end := at+Vector2(skid.x,skid.z)
	var lift := .0
	var low := false
	for deck in session._grove.spawn_points:
		var height := origin.y-deck.y
		if room<=2.81 and height>.55 and height<1.81:
			low = low or origin.distance_squared_to(deck)<40.
		if height>.44 and height<.72-arm.y:
			var center := Vector2(deck.x,deck.z)
			var edge := Geometry2D.get_closest_point_to_segment(center,at,end)
			var mask := 1.-smoothstep(5.5,8.1,edge.distance_to(center))
			lift = maxf(lift,(.72-height-arm.y)*mask*smoothstep(.44,1.,height))
	if lift<=.0 and not low:
		return arm
	skid.y = arm.y+lift
	skid = arm.lerp(skid,smoothstep(.0,.46,lift))
	var room_above := _travel(origin,skid)
	if lift<=.0 or room_above<4.55:
		var higher := Vector3(skid.x,.49,skid.z)
		if _travel(origin,higher)>2.81:
			return higher.lerp(skid,smoothstep(2.81,4.55,room_above))
	return skid


func _masks_head(origin: Vector3, arm: Vector3) -> bool:
	_probe_ray.from = origin+arm
	_probe_ray.to = origin+Vector3.UP*.81
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe_ray)
	return hit and hit.collider.has_meta(&"bark")


func _cuts_deck(origin: Vector3, ahead: Vector3, ray: Vector3) -> bool:
	var lift := ahead-origin
	if lift.y<1.4:
		return false
	return _sweep(origin+ray*2.12,lift)<1. or _sweep(origin+ray*4.15,lift)<1.


func _find_arc(origin: Vector3,desired: Vector3,prev: Vector3,soon: Vector3,ahead: Vector3) -> Vector3:
	var want := desired.normalized()
	var best := -INF
	var choice := want
	var direction := atan2(prev.x,prev.z)
	var clearance := 3.3 if _deflected else 3.61
	var wide_swing := false
	var wrapped := false
	var hook := Vector3.ZERO
	if session.player.hooked:
		if session._grove.solo and not _manual:
			var runner := session.player as Duel.Climber
			wide_swing = runner.rope_length+runner.bends.fixed>5.
			wrapped = wide_swing and not _deflected and not runner.bends.points.is_empty()
		hook = session.player.swing_pivot-origin
		hook.y *= .4
		hook = hook.normalized()*(1.-smoothstep(4.65,7.45,session.player.rope_length))*1.6
	var hand := origin.move_toward(session.player.swing_pivot,.81) if wrapped else origin
	var slopes := [.12,-.48,.68] if wrapped else [.12,-.48]
	for j: int in [0,-1,1,-2,2,-3,3,-4,4,5]:
		var look := direction+TAU*.1*j
		var side := Vector3(sin(look),.0,cos(look))
		for h: float in slopes:
			var ray := (side+Vector3.UP*h).normalized()
			var arm := ray*4.82
			var facing := ray.dot(want)
			var aim := 1.05*ray.dot(prev)+.77*facing-ray.dot(hook)
			if _deflected:
				aim = 1.36*ray.dot(prev)+5.6*facing
			elif wide_swing:
				aim += 2.*minf(.0,facing-.35)
			if aim+clearance+.23+2.91*clearance<=best:
				continue
			var space := _probe(origin,arm)
			if space<1.32:
				continue
			var next := _probe(ahead,arm) if ahead!=origin else space
			var mid := _probe(soon,arm) if soon!=ahead else next
			var score := minf(clearance+.23,space)+1.46*minf(clearance,next)+1.45*minf(clearance,mid)
			score += aim
			if wrapped and score>best and session._view_ray(origin+ray*minf(4.7,space),hand):
				score -= 1.75
			if score>best and _cuts_deck(origin,ahead,ray):
				score -= 3.7
			if score>best and h>0. and _masks_head(origin,ray*minf(4.7,space)):
				score -= 1.12
			if score>best:
				best = score
				choice = ray
	var returning := _deflected or (hook.length_squared()<.36 and (prev.dot(want)>.68 or prev.dot(want)<-.5))
	if (returning and _probe(origin,desired)>3.9 and not _masks_head(origin,desired) and
			_probe(ahead,desired)>3.6 and _probe(soon,desired)>3.6 and not _cuts_deck(origin,ahead,want)):
		var delta := wrapf(atan2(want.x,want.z)-direction,-PI,PI)
		var follow := direction+clampf(delta,-.59,.59)
		var toward := Vector3(sin(follow),.0,cos(follow))
		toward.y = clampf(want.y,-.6,.57)
		if absf(delta)<1.:
			toward = want
		if _probe(origin,toward.normalized()*4.)>3.32:
			choice = toward.normalized()
	return choice


func _follow_arc(origin: Vector3,prev: Vector3,choice: Vector3,want: Vector3,
		soon: Vector3,dt: float) -> Vector3:
	var eye := clampf(distance,3.22,4.63)
	var jump := prev.angle_to(choice)
	var rising := session.player.velocity.y>5. and choice.dot(want)<prev.dot(want)
	var turn := (7.7 if rising else 4.83)*dt
	if rising and not _manual and _sweep(origin,prev*eye)>=1.:
		var across := absf(_offset.x)
		if jump>1.4 and across>.25 and across<1.8:
			var lateral := prev.rotated(Vector3.UP,signf(_offset.x)*4.83*dt)
			if session._grove.solo and _on_line and prev.y>-.5 and _probe(soon,lateral*eye)<2.:
				lateral = (prev-Vector3.UP*dt*6.5).normalized()
			if _sweep(origin,lateral*eye)>=1.:
				return lateral
		if _sweep(soon,prev*eye)>=1.:
			turn = 4.83*dt*maxf(.33,Vector2(prev.x,prev.z).length())
	var adjusted := choice
	if jump>turn and prev.length_squared()>.99 and not _reset:
		adjusted = prev.slerp(choice,turn/jump)
		for scale_up: float in [1.75,2.55]:
			var clearance := _probe(origin,adjusted*eye)
			if clearance>2.58:
				break
			if clearance<.25 and _sweep(origin,adjusted*eye)>=1.:
				return adjusted
			adjusted = prev.slerp(choice,minf(1.,turn*scale_up/jump))
	if not _reset and _probe(origin,adjusted*eye)<minf(3.13,eye):
		var rank := -INF
		var tilt := prev.cross(Vector3.UP).normalized()
		if tilt==Vector3.ZERO:
			tilt = Vector3.RIGHT
		for candidate: Vector3 in [
			prev,prev.rotated(Vector3.UP,turn*1.84),prev.rotated(Vector3.UP,-turn*1.84),
			prev.rotated(tilt,-turn*1.97),prev.rotated(tilt,turn*1.97),adjusted
		]:
			var room := _probe(origin,candidate*4.29)
			var close :=  _probe(soon,candidate*4.29) if soon!=origin else room
			var score := minf(4.,room)+minf(3.38,close)*.58+candidate.dot(want)+2.4*candidate.dot(prev)
			if score>rank:
				adjusted = candidate
				rank = score
	if _on_line and not _manual and session._grove.solo and absf(adjusted.y)>.8:
		var level := adjusted.slide(Vector3.UP).normalized()*.6+Vector3.UP*signf(adjusted.y)*.8
		if level.is_normalized() and _probe(origin,level*eye)>3.18:
			adjusted = level
	return adjusted


func _clear_arc(origin: Vector3,prev: Vector3,choice: Vector3,adjusted: Vector3) -> float:
	_arc = adjusted
	var room := _travel(origin,adjusted*4.81)
	var target := minf(distance,4.71)
	if target-room>.50 and prev.dot(adjusted)>.98:
		var half := prev.slerp(adjusted,.5)
		if _sweep(origin,half*target)>=1.:
			_arc = half
			return target
	if target-room>.65:
		var tilt := prev.cross(Vector3.UP).normalized()
		if tilt==Vector3.ZERO:
			tilt = Vector3.RIGHT
		for axis: Vector3 in [Vector3.UP,tilt]:
			for angle: float in [.075,-.075,.127,-.127,.17,-.17]:
				var nearby := prev.rotated(axis,angle)
				var reach := _travel(origin,nearby*4.81)
				if reach>=maxf(3.26,target-.42):
					_arc = nearby
					return reach
	if room>=3.26:
		return room
	var dropping := not _on_line and session.player.velocity.y< -3.
	var caught := _on_line and (session.player as Duel.Climber).hang_time<Duel.Climber.CAST_INTERVAL
	if ((dropping or caught) and room>=MIN_AUTO_ARM and target-room<.65
			and not session.free_look and not weapon_aim()):
		return room
	var value := -INF
	var base := atan2(prev.x,prev.z)
	for turn:float in [.0,.16,-.16,.35,-.35,.73,-.73,1.15,-1.15,1.77,-1.77,2.51,-2.51,3.14]:
		var yawed := Vector3(sin(base+turn),.0,cos(base+turn))
		for slope:float in [adjusted.y,-.48,.0,.46]:
			var side := (yawed+Vector3.UP*slope).normalized()
			var weight := 2.8*prev.dot(side)+choice.dot(side)
			if weight+3.75<=value:
				continue
			var reach := _probe(origin,side*4.16)
			if reach<clampf(room,2.34,3.21) or weight+minf(3.75,reach)<=value:
				continue
			var full := _travel(origin,side*4.81)
			if full<clampf(room,2.34,3.16):
				continue
			var score := weight+minf(3.75,full)
			if score>value:
				value = score
				_arc = side
				room = full
	return room


func _aiming_up() -> bool:
	return _manual and session._grove.solo and session.player.grounded and not _on_line and pitch>.0


func _manual_drop() -> bool:
	if not _manual or _on_line or _arc!=Vector3.ZERO or _overhead>=.01:
		return false
	var runner := session.player as Duel.Climber
	return runner.velocity.y< -8. or (runner.velocity.y<.0 and (runner.air_braking or _fall_room>.9)
			and not runner._over_floor(runner.position))


func _dropping_past_edge(reach := distance) -> bool:
	if _on_line or session.player.velocity.y>= -8.:
		return false
	var deck := session._grove.spawn_points[session.nearest_pad]
	var chest := session.player.chest()
	return chest.y<deck.y and chest.distance_squared_to(deck)<reach*reach


func _can_frame_ledge() -> bool:
	return auto_pan and not session.free_look and not weapon_aim() and (not _manual or pitch<.0)


func _framing_ledge() -> bool:
	if not _can_frame_ledge():
		return false
	return (session.player as Duel.Climber).grip.mode in [
		Duel.Climber.SurfaceGrip.Mode.LEDGE,Duel.Climber.SurfaceGrip.Mode.MANTLE]


func weapon_aim() -> bool:
	var kit := session._kit(0)
	return kit.aiming or kit.wants_fire()
