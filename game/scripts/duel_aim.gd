extends "res://scripts/match.gd"

signal grappled(at: Vector3)
signal dashed(index: int)
signal warning(index: int)
signal approaching(index: int)

const Grove := preload("res://scripts/grove.gd")
const Climber := preload("res://scripts/climber.gd")
const ArenaKeys := preload("res://scripts/arena_keys.gd")
const READY := 0
const ACTIVE := 1
const MIN_GRIP_Y := Grove.FALL_LIMIT + Actor.MAX_ROPE + Actor.CHEST_OFFSET.y + 1.

var state := READY
var scores: Array[int] = [0,0,0,0]
var difficulty := 1
var aim_help := true
var elapsed := 0.
var lock_index := -1
var intro := 0.
var nearest_pad := 0
var aiming_grip := -1
var recentering := false
var low_grip := .0
var grip_blocked := false
var _guided := Vector3.INF
var _high := preload("res://scripts/high_grip.gd").new()
var incoming := -1
var clear_view: Array[bool] = [true,true,true,true]
var quick_hook := false
var quick_key := KEY_NONE
var quick_miss := .0
var _local_move := Vector3.ZERO
var _quick_pending := KEY_NONE
var _tap_direction := KEY_NONE
var _climb_to := -INF
var _brains : Array[Brain] = []
var _grove: Grove


class Brain:
	var wait := .0
	var target := -1
	var goal := Vector3.ZERO
	var pad := -1
	var flying := false
	var charge := 0.
	var period := .75
	var elapsed := .0
	var hops := 0
	var interception := false
	var next_cast := .0
	var last_attack := -5.
	var dive := Vector3.INF
	var rush_until := .0
	var approach := .0
	var next_cue := .0
	var crossing := false


func _view_ray(eye: Vector3, to: Vector3) -> Dictionary:
	var hit := _ray(eye,to)
	var site := _grove.outposts
	if hit and hit.collider==site.faded_post and site.pole_fade>.5:
		var query := PhysicsRayQueryParameters3D.create(eye,to,1,[site.faded_post.get_rid()])
		return get_world_3d().direct_space_state.intersect_ray(query)
	if not hit or hit.collider!=site.cutaway:
		return hit
	var plane := _grove.outposts.sight
	if plane.distance_to(hit.position)<.125:
		return hit
	var start := plane.distance_to(eye)-.125
	var end := plane.distance_to(to)-.125
	if end>=.0 or start<=.0:
		return hit
	return _ray(eye.lerp(to,start/(start-end)),to)


func _sightlines():
	var eye := _camera.global_position
	for i in range(1,actors.size()):
		var foe := actors[i]
		clear_view[i] = not foe.dead and (_view_ray(eye,foe.chest()).is_empty() or
				_view_ray(eye,foe.position+Vector3.UP*1.74).is_empty())


func _fall_offset(p: Actor,t: float) -> float:
	var rise := p.velocity.y*t
	if p.grounded:
		return maxf(.0,rise)
	return rise-(p as Climber).gravity_drop(t)


func threat(index: int) -> float:
	var rival := actors[index] as Climber
	if player.dead or rival.dead or state!=ACTIVE:
		return .0
	var brain := _brains[index]
	if _time<brain.rush_until and rival.velocity.dot(player.position-rival.position)>.0:
		return 1.
	return maxf(brain.approach,rival.warn if brain.target==0 else .0)


func dive_focus(index: int) -> Vector3:
	if state==ACTIVE and not actors[index].dead:
		var point := _brains[index].dive
		if point.is_finite():
			return point+Actor.CHEST_OFFSET
	return Vector3.INF


func _crossing(i: int, a: Climber, brain: Brain) -> float:
	if player.dead or a.dead or state!=ACTIVE or (brain.target==0 and a.warn>.0):
		return .0
	if _time<brain.rush_until or _time<_next_contact.get(Vector2i(0,i),.0):
		return .0
	var line := player.chest()-a.chest()
	if line.length_squared()>20.*20. or maxf(a.protection,player.protection)>.0:
		return .0
	var delay := brain.charge
	var attack := a.drift()
	var hero := (player as Climber).drift()
	if delay>.0:
		if delay>.24 or not a.grounded:
			return .0
		line += hero*delay
		var direction := (brain.goal-a.position)*Vector3(1,0,1)
		attack = direction.normalized()*(a.run_speed*2.)
		attack.y = 3.8-.5*Actor.GRAVITY*.28
	elif a.velocity.length_squared()<7.8*7.8 or a.velocity.length()+3.<player.velocity.length():
		return .0
	if attack.length_squared()<LETHAL_SPEED*LETHAL_SPEED or attack.dot(line)<=.0:
		return .0
	var closing := attack-hero
	var eta := line.dot(closing)/maxf(.01,closing.length_squared())
	var when := eta+delay
	if eta<.0 or when<.155 or when>.448 or attack.length()<hero.length()-.5:
		return .0
	var gap := line-closing*eta
	gap.y = move_toward(gap.y,.0,.86)
	if gap.length_squared()>1.55*1.55 or _ray(a.chest(),player.chest()):
		return .0
	return lerpf(.34,.08,smoothstep(.265,.45,when))


func _anticipate():
	incoming = -1
	var danger := INF
	for i in actors.size():
		var a := actors[i] as Climber
		var brain := _brains[i]
		var forecast := _crossing(i,a,brain) if i>0 else .0
		brain.approach = forecast if brain.crossing else .0
		brain.crossing = forecast>.0
		if brain.approach>.0 and _time>=brain.next_cue:
			brain.next_cue = _time+.92
			approaching.emit(i)
		a.strike_eta = INF
		a.strike_point = Vector3.INF
		var speed := a.velocity.length()
		if a.dead or speed<LETHAL_SPEED:
			continue
		for j in actors.size():
			var b := actors[j]
			if j==i or b.dead:
				continue
			var lead := speed-b.velocity.length()
			if lead<=TIE_SPEED and (j!=0 or speed<15. or lead< -7.):
				continue
			var line := b.chest()-a.chest()
			var closing := a.velocity-b.velocity
			var eta := line.dot(closing)/maxf(.01,closing.length_squared())
			if eta<.0 or eta>.31 or eta>=a.strike_eta or maxf(a.protection,b.protection)>eta:
				continue
			var gap := line-closing*eta
			gap.y = line.y+_fall_offset(b,eta)-_fall_offset(a,eta)
			var miss := Vector3(gap.x,move_toward(gap.y,.0,.86),gap.z)
			if miss.length_squared()>3.42 or _ray(a.chest(),b.chest()):
				continue
			if j==0:
				brain.approach = 1.
			if lead<=TIE_SPEED:
				continue
			a.strike_eta = eta
			gap += closing.normalized()*maxf(.0,.79-gap.dot(closing.normalized()))
			a.strike_point = a.chest()+gap
			if j==0 and eta<danger:
				danger = eta
				incoming = i


func best_opponent() -> int:
	var best := INF
	var selected := -1
	var front := -_camera.basis.z
	for i in range(1,actors.size()):
		var other := actors[i]
		if other.dead:
			continue
		var towards := other.chest()-player.chest()
		if not clear_view[i]:
			continue
		var score := towards.length()-10.*front.dot(towards.normalized())
		if other.protection>.26:
			score += 8.
		if score<best:
			selected = i
			best = score
	return selected


func _climb(dt: float):
	var p := player as Climber
	var floor_y := .0 if _grove.practice else maxf(.0,_grove.spawn_points[nearest_pad].y)
	var below := _high.perched(p,floor_y,dt)
	if not below or not aim_help or p.velocity.length_squared()>.16:
		grip_blocked = false
	if p.dead or p.grip.mode!=Climber.SurfaceGrip.Mode.FREE or (p.grounded and not below) or state!=ACTIVE:
		low_grip = .0
		cancel_grip()
		return
	low_grip = maxf(.0,low_grip-dt)
	if below or (not p.hooked and p.position.y< -6.):
		low_grip = 1.15
	elif p.hooked:
		if p.anchor.y>floor_y+2.:
			low_grip = .0
		elif p.rope_length<4.2 and p.position.y<floor_y-.96:
			if p.anchor.y<floor_y-.34 or (p.hang_time>.21 and p.velocity.y<3.):
				low_grip = 1.15
	if low_grip==.0 or lock_index>0 or not aim_help:
		cancel_grip()


func bark_grip(origin: Vector3, hint: Vector3) -> Vector3:
	var delta := hint-origin
	if delta.length()>Actor.MAX_ROPE+.8 or delta.is_zero_approx():
		return Vector3.INF
	var hit := _ray(origin,hint+delta.normalized()*.12)
	if not hit or hit.shape!=0 or not hit.collider.has_meta(&"bark"):
		return Vector3.INF
	var point: Vector3 = hit.position
	var reach := point.distance_to(origin)
	if point.y<MIN_GRIP_Y or point.distance_to(hint)>.8 or reach>Actor.MAX_ROPE or reach<Actor.MIN_ROPE:
		return Vector3.INF
	return point


func cancel_grip():
	_guided = Vector3.INF


func finding_grip() -> bool:
	return _guided.is_finite() and aim_help


func grip_ready() -> bool:
	return finding_grip() and can_grapple and aim_point.distance_to(_guided)<.81


func grip_available() -> bool:
	return (state==ACTIVE and intro<=.0 and can_grapple and not player.dead
		and (not player.hooked or player.anchor.distance_to(aim_point)>.8))


func grip_radius() -> float:
	return .08


func grip_goal() -> Vector3:
	return _guided


func recenter_goal() -> Vector3:
	cancel_grip()
	if aim_help and low_grip>.0:
		_guided = _high.recover(self)
		grip_blocked = player.grounded and not finding_grip()
		if finding_grip():
			return grip_goal()
	if _grove.practice:
		return Vector3(0.,16.,-60. if player.position.z>=.0 else 60.)
	var fork := _grove.spawn_points[2]
	if (player.position-fork).slide(Vector3.UP).length()<6.:
		return _grove.spawn_points[1 if _camera.basis.z.z>0. else 0]
	return fork


func _visible_grip(point: Vector3) -> bool:
	if not _camera.is_position_in_frustum(point):
		return false
	var hit := _view_ray(_camera.global_position,point)
	return not hit or hit.position.distance_to(point)<.16


func _update_aim() -> void:
	var previous := aiming_grip
	aiming_grip = -1
	can_grapple = false
	if recentering:
		recentering = false
		return
	if player.dead or state!=ACTIVE:
		return
	var chest := player.chest()
	if finding_grip():
		var point := bark_grip(chest,_guided)
		aim_point = _guided
		if point.is_finite() and _visible_grip(point):
			aim_point = point
			can_grapple = true
		return
	var eye := _camera.global_transform
	var forward := -eye.basis.z
	var end := eye.origin+forward*(Actor.MAX_ROPE+15.)
	var ray := _view_ray(eye.origin,end)
	_free_grip(ray,end)
	if aim_point.y<MIN_GRIP_Y:
		can_grapple = false
	if not aim_help:
		return
	if intro>.0:
		var opening: Vector3 = _high.directed(self,KEY_W,Basis.IDENTITY)
		if opening.is_finite():
			aim_point = opening
			can_grapple = true
		return
	var precise := can_grapple and (aim_point.y>chest.y+3. or forward.y<-.16)
	var best := INF
	for i in _grove.anchors.size():
		var hint := _grove.anchors[i]
		var local := eye.basis.transposed()*(hint-eye.origin)
		if local.z> -1. or hint.y<chest.y+2.5:
			continue
		var miss := Vector2(local.x,local.y)/-local.z
		var sticky := .055 if i==previous else .0
		if precise and miss.length()>.06+sticky:
			continue
		if absf(miss.x)>.34+sticky or miss.y<-.15-sticky or miss.y>.58+sticky:
			continue
		var across := (hint-chest).slide(Vector3.UP).length()
		var score := Vector2(miss.x,miss.y*.52).length()+absf(across-14.)*.014-sticky
		if not precise:
			score += maxf(.0,8.-(hint.y-chest.y))*.031
		if score>=best:
			continue
		var point := bark_grip(chest,hint)
		if not point.is_finite() or not _visible_grip(point):
			continue
		aiming_grip = i
		aim_point = point
		can_grapple = true
		best = score


func _low_handoff(hero: Climber, key: Key, view: Basis) -> bool:
	if not aim_help or key!=quick_key or not hero.hooked or hero.grounded:
		return false
	if hero.hang_time<Climber.CAST_INTERVAL or hero.in_window() or not _high.DIRECTIONS.has(key):
		return false
	var lane: Vector3 = view*_high.DIRECTIONS[key].normalized()
	var speed := hero.velocity.dot(lane)
	return speed>7. and hero.test_move(hero.global_transform,lane*minf(20.,speed*1.25)-Vector3.UP)


func _quick_cast(view: Basis, movement: Vector3) -> void:
	_pressed.erase(KEY_Q)
	_pressed.erase(KEY_E)
	var key := _quick_pending
	_quick_pending = KEY_NONE
	var hero := player as Climber
	var nearby := _low_handoff(hero,key,view)
	var pull := Climber.Pull.NORMAL
	if nearby:
		pull = Climber.Pull.WINCH
	elif hero.hooked:
		pull = Climber.Pull.TRANSFER if key==KEY_W else Climber.Pull.DIRECT
	if _tap_direction==key and _local_move==KEYS[key]:
		movement = Vector3.ZERO
	var point := _high.directed(self,key,view,pull,movement)
	if not point.is_finite():
		_tap_direction = KEY_NONE
		quick_miss = .85
		return
	cancel_grip()
	quick_key = key
	quick_miss = .0
	quick_hook = true
	_climb_to = minf(point.y-3.5,.5) if key==KEY_F else -INF
	if nearby:
		_climb_to = _high.winch_top(hero,point)
	aim_point = point
	can_grapple = true
	var axis := Vector3.ZERO
	if aim_help and key==KEY_W and pull==Climber.Pull.NORMAL:
		axis = _high.straight_axis(hero,point,pull,view*Vector3.FORWARD,movement)
	hero.launch_hook(point,pull)
	hero.recovering = key==KEY_F and hero.position.y<=.5
	hero.cast_axis = axis
	grappled.emit(point)


func _dash_towards(direction: Vector3, free := false) -> Vector3:
	var best := (.29 if free else .78) if lock_index>0 else .93
	var aim := direction
	for i in range(1,actors.size()):
		if lock_index>0 and i!=lock_index:
			continue
		var other := actors[i]
		var line := other.chest()-player.chest()
		if (other.dead or other.protection>.33 or not clear_view[i] or
				line.length()>15. or absf(line.y)>5. or _ray(player.chest(),other.chest())):
			continue
		var match_dir := direction.dot(line.normalized())
		if match_dir>best:
			best = match_dir
			if lock_index>0:
				aim = direction.slerp(_intercept(line,other),.96 if free else .84)
			else:
				var lead := line + other.velocity.limit_length(15.)*minf(.28,line.length()*.031)
				lead.y = clampf(lead.y,.0,lead.length()*.31)
				aim = direction.slerp(lead.normalized(),.65)
	return aim


func _intercept(line: Vector3, other: Actor) -> Vector3:
	var forward := line.normalized()
	var speed := 2.*player.run_speed-other.velocity.dot(forward)
	var eta := clampf(line.length()/maxf(15.,speed),.04,.55)
	var lead := line+other.velocity.limit_length(19.)*eta
	if other.grounded:
		lead.y += .5*Actor.GRAVITY*eta*eta
	var carry := (player as Climber).stride_exit_velocity(player.velocity)
	lead -= (carry*eta).limit_length(line.length()*.72)
	var span := maxf(.1,Vector2(lead.x,lead.z).length())
	var dive := not player.grounded and line.y<-.9
	lead.y = clampf(lead.y,-.52*span if dive else .0,.51*span)
	if dive and player.velocity.y<.0:
		lead.y = minf(lead.y,-.05*span)
	if lead.dot(line)<=.0:
		return forward
	return forward.slerp(lead.normalized(),minf(1.,.58/maxf(.001,forward.angle_to(lead))))


func _nearest(at: Vector3) -> int:
	var best := INF
	var result := 0
	for i in _grove.spawn_points.size():
		var gap := (at-_grove.spawn_points[i])*Vector3(1,.125,1)
		if gap.length_squared()<best:
			best = gap.length_squared()
			result = i
	return result


func _cast_towards(runner: Climber, brain: Brain, dest: Vector3, rescue: bool) -> bool:
	var origin := runner.chest()
	var pivot := origin.lerp(dest,.32 if rescue else .58)
	var best := INF
	var selected := Vector3.INF
	for hint in _grove.anchors:
		var rise := hint.y-origin.y
		if rise<2. or hint.distance_to(origin)>Actor.MAX_ROPE:
			continue
		var flat := (hint-pivot).slide(Vector3.UP).length()
		var low := maxf(.0,dest.y+7.-hint.y)
		var grade := flat+low*1.6+absf(rise-13.)*.27
		if grade>=best:
			continue
		var grip := bark_grip(origin,hint)
		if not grip.is_finite():
			continue
		best = grade
		selected = grip
	brain.next_cast = _time+.24
	if not selected.is_finite():
		return false
	runner.launch_hook(selected)
	return true


func _clear_to_dash(bot: Climber, heading: Vector3) -> bool:
	for other in actors:
		if other==bot or other.dead or maxf(other.protection,bot.protection)>.14:
			continue
		var toward := other.chest()-bot.chest()
		if toward.length_squared()>4.8*4.8 or heading.dot(toward)<.0:
			continue
		var closing := heading*(bot.run_speed*2.)-other.velocity
		var soon := Geometry3D.get_closest_point_to_segment(toward,Vector3.ZERO,closing*.14)
		var miss := toward-soon
		miss.y = move_toward(miss.y,.0,1.19)
		if miss.length_squared()<1.45*1.45:
			return false
	return true
