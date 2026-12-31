extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const SwingPath := preload("res://scripts/swing_path.gd")
const SHORTLIST := 3
const FAN := [0.,18.,-18.,38.,-38.]
const AROUND := [0.,30.,-30.,60.,-60.,90.,-90.,120.,-120.,150.,-150.,180.]
const DIRECTIONS := {
	KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT,
	KEY_Z: Vector3(-1,0,-1), KEY_E: Vector3(1,0,-1)
}

var _standing := .0


class CandidateAnchor:
	var point: Vector3
	var score: float
	var progress: float
	var across: float
	var rose: bool

	func _init(at: Vector3, cost: float):
		point = at
		score = cost

	func follows_bearing() -> bool:
		return progress>8. and across<maxf(4.,progress*.35)


func perched(p: Actor, floor_y: float, dt: float) -> bool:
	var below := not p.dead and p.grounded and not p.hooked and p.position.y<floor_y-2.2
	if below and p.velocity.length_squared()<10.24:
		_standing = minf(.32,_standing+dt)
	else:
		_standing = .0
	return _standing>=.25


func directed(duel, key: Key, view: Basis, pull := Climber.Pull.NORMAL, steering := Vector3.INF) -> Vector3:
	if key==KEY_F:
		return recover(duel)
	var p: Climber = duel.player
	var origin := p.chest()
	var high := key==KEY_T
	var nearby := pull==Climber.Pull.WINCH
	var local: Vector3 = DIRECTIONS.get(key,Vector3.FORWARD)
	var bearing := view*local.normalized()
	var bearing_weight := 54. if p.hooked or local.x!=.0 else 28.
	var limit := SHORTLIST if not high and duel.aim_help and steering.is_finite() else 1
	var turn_reach := INF
	if (limit>1 and pull==Climber.Pull.DIRECT and not duel._grove.practice
			and (not p._descended or p.hang_time<Climber.CAST_INTERVAL)):
		turn_reach = p.rope_length+4.
	var interrupted := (limit>1 and p.hooked and p.hang_time<Climber.CAST_INTERVAL
			and p.rope_length>origin.distance_to(p.swing_pivot)+p.safe_margin)
	if interrupted:
		limit += 1
	var candidates: Array[CandidateAnchor] = []
	var inside: CandidateAnchor
	var closest := INF
	var reach := 12. if nearby else 14.+clampf(p.velocity.dot(bearing)*.3,.0,7.)
	for hint: Vector3 in duel._grove.anchors:
		var span := hint-origin
		var flat := span.slide(Vector3.UP)
		var across := flat.length()
		var alignment := flat.normalized().dot(bearing)
		if span.y<2.5 or (not high and (alignment<.23 or across<2.)):
			continue
		if p.near_anchor_or_pivot(hint,3.):
			continue
		var elevation := -span.y if nearby else absf(span.y-11.)
		var score := (1.-alignment)*bearing_weight+absf(across-reach)+elevation*.6
		if duel._grove.solo and p.grounded and not p.hooked and not nearby and not high:
			score -= maxf(.0,.2-absf(flat.normalized().cross(bearing).y))*60.
		if span.length()>turn_reach:
			score += 26.
		if high:
			score = across*.45-span.y+(1.-alignment)*5.
		var short := score-absf(across-reach)+absf(across-10.) if limit>1 and reach>14. else INF
		if candidates.size()==limit and score>=candidates[-1].score and short>=closest:
			continue
		var point: Vector3 = duel.bark_anchor(origin,hint)
		if not point.is_finite():
			continue
		if p.test_move(p.global_transform,(point-origin).limit_length(4.)):
			score += 26.
			short += 26.
		var candidate := CandidateAnchor.new(point,score)
		if short<closest:
			closest = short
			inside = candidate
		var i := candidates.size()
		while i>0 and score<candidates[i-1].score:
			i -= 1
		if i<limit:
			candidates.insert(i,candidate)
			if candidates.size()>limit:
				candidates.pop_back()
	var reserve: Array[CandidateAnchor] = []
	if interrupted and candidates.size()>SHORTLIST and candidates[-1]!=inside:
		reserve.append(candidates.pop_back())
	if inside and not candidates.has(inside):
		candidates.append(inside)
	for i in range(candidates.size()-1,0,-1):
		if candidates[i].score>candidates[0].score+10.:
			if interrupted:
				reserve.push_front(candidates[i])
			candidates.remove_at(i)
	if candidates.is_empty():
		candidates = _probe(duel,bearing,[76.,63.,52.] if high else [39.,54.,25.,70.],FAN,mini(limit,SHORTLIST))
	if not candidates:
		return Vector3.INF
	if limit==1:
		return candidates[0].point
	return _route(duel,candidates,bearing,pull,steering,reserve,turn_reach)


func straight_axis(hero: Climber, point: Vector3, pull: Climber.Pull,
		heading: Vector3, steering: Vector3) -> Vector3:
	var flat := hero.velocity.slide(Vector3.UP)
	if flat.length()<=hero.run_speed*.75 or flat.normalized().dot(heading)<.98:
		return Vector3.ZERO
	if steering!=Vector3.ZERO and steering.dot(heading)<.99:
		return Vector3.ZERO
	var path := SwingPath.cast(hero,point,pull,-INF,steering,heading)
	return heading if path.normal==Vector3.ZERO else Vector3.ZERO


static func winch_top(hero: Climber, point: Vector3) -> float:
	return minf(point.y-3.5,hero.position.y+1.65)


func _route(duel, candidates: Array[CandidateAnchor], bearing: Vector3, pull: Climber.Pull,
		steering: Vector3, reserve: Array[CandidateAnchor], turn_reach: float) -> Vector3:
	var hero: Climber = duel.player
	var original := candidates[0]
	if hero.chest().distance_to(original.point)>turn_reach:
		turn_reach = INF
	var choice: CandidateAnchor
	var best := INF
	var clear := false
	var minimum := .0
	for attempt in 3:
		var incumbent := choice
		if attempt==1:
			if incumbent and incumbent.follows_bearing():
				break
			candidates = _probe(duel,bearing,[25.,39.,12.],[0.],2)
		elif attempt==2:
			if choice or not reserve:
				break
			candidates = reserve
		for candidate in candidates:
			if attempt==1 and hero.chest().distance_to(candidate.point)>turn_reach:
				continue
			var climb_to := winch_top(hero,candidate.point) if pull==Climber.Pull.WINCH else -INF
			var path := SwingPath.cast(hero,candidate.point,pull,climb_to,steering)
			var travel := path.points[-1]-path.points[0]
			candidate.progress = travel.dot(bearing)
			candidate.across = absf(travel.dot(bearing.cross(Vector3.UP)))
			candidate.rose = path.rose
			if path.normal!=Vector3.ZERO:
				var landing := path.normal.y>=cos(hero.floor_max_angle)
				if candidate==original:
					if landing or path.rose:
						return candidate.point
					minimum = candidate.progress-4.
				if not landing or clear:
					continue
			if candidate==original:
				if candidate.follows_bearing():
					return candidate.point
				clear = true
				minimum = maxf(.0,candidate.progress)
			elif candidate.progress<minimum:
				continue
			if incumbent and (candidate.progress<incumbent.progress or candidate.across>incumbent.across
					or (incumbent.rose and not candidate.rose)):
				continue
			var score := candidate.score*.4+candidate.across-candidate.progress*.25
			if score<best:
				best = score
				choice = candidate
	return choice.point if choice else original.point


func recover(duel) -> Vector3:
	var p: Climber = duel.player
	var origin := p.chest()
	var best := INF
	var choice := Vector3.INF
	for hint: Vector3 in duel._grove.anchors:
		var span := hint-origin
		if span.y<3. or p.near_anchor_or_pivot(hint,2.):
			continue
		var score := span.slide(Vector3.UP).length()+absf(span.y-13.)*.33
		score += maxf(.0,6.-hint.y)*1.5
		if score>=best:
			continue
		var point: Vector3 = duel.bark_anchor(origin,hint)
		if not point.is_finite():
			continue
		if p.test_move(p.global_transform,(point-origin).limit_length(6.)):
			score += 30.
		if score<best:
			best = score
			choice = point
	if best>28.:
		var inward := -origin.slide(Vector3.UP).normalized()
		var upper := _probe(duel,inward if inward!=Vector3.ZERO else Vector3.FORWARD,
				[71.,57.,82.,44.],AROUND)
		if upper:
			return upper[0].point
	return choice


func _probe(duel, bearing: Vector3, pitches: Array, angles: Array, limit := 1) -> Array[CandidateAnchor]:
	var p: Climber = duel.player
	var origin := p.chest()
	var candidates: Array[CandidateAnchor] = []
	for pitch: float in pitches:
		var lift := bearing.rotated(bearing.cross(Vector3.UP),deg_to_rad(pitch))
		for yaw: float in angles:
			var delta := lift.rotated(Vector3.UP,deg_to_rad(yaw))*Actor.MAX_ROPE
			var hit: Dictionary = duel._ray(origin,origin+delta)
			if not hit or hit.shape!=0 or not hit.collider.has_meta(&"bark"):
				continue
			var point: Vector3 = hit.position
			if point.y<maxf(duel.MIN_ANCHOR_Y,origin.y+3.) or p.near_anchor_or_pivot(point,3.):
				continue
			if not p.test_move(p.global_transform,(point-origin).limit_length(4.)):
				candidates.append(CandidateAnchor.new(point,candidates.size()))
				if candidates.size()>=limit:
					return candidates
	return candidates
