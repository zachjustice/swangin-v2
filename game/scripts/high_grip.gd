extends RefCounted
## Quick casts follow a bearing in camera space. Recovery chooses an open path up.

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const SwingPath := preload("res://scripts/swing_path.gd")
const SHORTLIST := 3
const FAN := [0.,18.,-18.,38.,-38.]
const AROUND := [0.,30.,-30.,60.,-60.,90.,-90.,120.,-120.,150.,-150.,180.]
const DIRECTIONS := {
	KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT,
	KEY_Q: Vector3(-1,0,-1), KEY_E: Vector3(1,0,-1)
}

var _standing := .0


class Grip:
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
	var high := key==KEY_R
	var nearby := pull==Climber.Pull.WINCH
	var local: Vector3 = DIRECTIONS.get(key,Vector3.FORWARD)
	var bearing := view*local.normalized()
	# A small sideways offset can throw a fast transfer well past a porch.
	# Favor the requested bearing on transfers and explicit side casts.
	var bearing_weight := 54. if p.hooked or local.x!=.0 else 28.
	# Only an explicit assisted directional cast pays for route comparisons.
	# The opening camera polls the same bearings before the player acts.
	var limit := SHORTLIST if not high and duel.aim_help and steering.is_finite() else 1
	# While a turning catch is paying out, the nearby grips may all put
	# the inherited motion into the same wall. Reserve one more hint.
	var interrupted := (limit>1 and p.hooked and p.hang_time<Climber.CAST_INTERVAL
			and p.rope_length>origin.distance_to(p.anchor)+p.safe_margin)
	if interrupted:
		limit += 1
	var grips: Array[Grip] = []
	var inside: Grip
	var closest := INF
	# At speed, lead the flight unless the next swing needs to clear a lip.
	var reach := 12. if nearby else 14.+clampf(p.velocity.dot(bearing)*.3,.0,7.)
	for hint: Vector3 in duel._grove.anchors:
		var span := hint-origin
		var flat := span.slide(Vector3.UP)
		var across := flat.length()
		var alignment := flat.normalized().dot(bearing)
		if span.y<2.5 or (not high and (alignment<.23 or across<2.)):
			continue
		if p.hooked and p.anchor.distance_to(hint)<3.:
			continue
		var elevation := -span.y if nearby else absf(span.y-11.)
		var score := (1.-alignment)*bearing_weight+absf(across-reach)+elevation*.6
		if high:
			score = across*.45-span.y+(1.-alignment)*5.
		# Include one shorter pivot at speed. The leading grips may all
		# leave the line slack until the runner is already at the lip.
		var short := score-absf(across-reach)+absf(across-10.) if limit>1 and reach>14. else INF
		if grips.size()==limit and score>=grips[-1].score and short>=closest:
			continue
		var point: Vector3 = duel.bark_grip(origin,hint)
		if not point.is_finite():
			continue
		# Prefer a usable swing over a closer grip behind a protruding lip.
		if p.test_move(p.global_transform,(point-origin).limit_length(4.)):
			score += 26.
			short += 26.
		var grip := Grip.new(point,score)
		if short<closest:
			closest = short
			inside = grip
		# Insert after ties, retaining the grove's deterministic hint order.
		var i := grips.size()
		while i>0 and score<grips[i-1].score:
			i -= 1
		if i<limit:
			grips.insert(i,grip)
			if grips.size()>limit:
				grips.pop_back()
	var reserve: Array[Grip] = []
	if interrupted and grips.size()>SHORTLIST and grips[-1]!=inside:
		reserve.append(grips.pop_back())
	if inside and not grips.has(inside):
		grips.append(inside)
	for i in range(grips.size()-1,0,-1):
		if grips[i].score>grips[0].score+10.:
			if interrupted:
				reserve.push_front(grips[i])
			grips.remove_at(i)
	if grips.is_empty():
		# At the edges of the grove a useful piece of wood may fall between hints.
		grips = _probe(duel,bearing,[76.,63.,52.] if high else [39.,54.,25.,70.],FAN,mini(limit,SHORTLIST))
	if not grips:
		return Vector3.INF
	if limit==1:
		return grips[0].point
	return _route(duel,grips,bearing,pull,steering,reserve)


# Test a held forward input on the chosen grip. Keep the natural arc
# if steering out of the lateral pull would lead straight into wood.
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


func _route(duel, grips: Array[Grip], bearing: Vector3, pull: Climber.Pull,
		steering: Vector3, reserve: Array[Grip]) -> Vector3:
	var hero: Climber = duel.player
	var original := grips[0]
	var choice: Grip
	var best := INF
	var clear := false
	var minimum := .0
	for attempt in 3:
		var incumbent := choice
		if attempt==1:
			if incumbent and incumbent.follows_bearing():
				break
			# A clear pivot can still swing us far off course. Try up to
			# two grips directly on the bearing, including low wood in gaps.
			grips = _probe(duel,bearing,[25.,39.,12.],[0.],2)
		elif attempt==2:
			# Keep wider hints in reserve until direct probes fail.
			if choice or not reserve:
				break
			grips = reserve
		for grip in grips:
			var climb_to := winch_top(hero,grip.point) if pull==Climber.Pull.WINCH else -INF
			var path := SwingPath.cast(hero,grip.point,pull,climb_to,steering)
			var travel := path.points[-1]-path.points[0]
			grip.progress = travel.dot(bearing)
			grip.across = absf(travel.dot(bearing.cross(Vector3.UP)))
			grip.rose = path.rose
			# Preserve an existing release opportunity. For a replacement,
			# require actual clearance or a walkable landing all the way through.
			if path.normal!=Vector3.ZERO:
				var landing := path.normal.y>=cos(hero.floor_max_angle)
				if grip==original:
					if landing or path.rose:
						return grip.point
					# Avoid a short catch that stops well before the lip.
					minimum = grip.progress-4.
				if not landing or clear:
					continue
			# Preserve clean crossings under small aim changes. Outside a
			# roughly 20-degree cone, compare alternatives that go at least as far.
			if grip==original:
				if grip.follows_bearing():
					return grip.point
				clear = true
				minimum = maxf(.0,grip.progress)
			elif grip.progress<minimum:
				continue
			# A direct probe must preserve the best hint's release cue,
			# forward travel and lateral accuracy.
			if incumbent and (grip.progress<incumbent.progress or grip.across>incumbent.across
					or (incumbent.rose and not grip.rose)):
				continue
			# One metre of lateral drift costs four metres of forward gain.
			var score := grip.score*.4+grip.across-grip.progress*.25
			if score<best:
				best = score
				choice = grip
	return choice.point if choice else original.point


func recover(duel) -> Vector3:
	var p: Actor = duel.player
	var origin := p.chest()
	var best := INF
	var choice := Vector3.INF
	for hint: Vector3 in duel._grove.anchors:
		var span := hint-origin
		if span.y<3. or (p.hooked and hint.distance_to(p.anchor)<2.):
			continue
		var score := span.slide(Vector3.UP).length()+absf(span.y-13.)*.33
		score += maxf(.0,6.-hint.y)*1.5
		if score>=best:
			continue
		var point: Vector3 = duel.bark_grip(origin,hint)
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


# Only on explicit key presses. Sweep a short fan on the requested bearing, or
# all around a stranded runner. Check the full capsule before accepting a hit.
func _probe(duel, bearing: Vector3, pitches: Array, angles: Array, limit := 1) -> Array[Grip]:
	var p: Actor = duel.player
	var origin := p.chest()
	var grips: Array[Grip] = []
	for pitch: float in pitches:
		var lift := bearing.rotated(bearing.cross(Vector3.UP),deg_to_rad(pitch))
		for yaw: float in angles:
			var delta := lift.rotated(Vector3.UP,deg_to_rad(yaw))*Actor.MAX_ROPE
			var hit: Dictionary = duel._ray(origin,origin+delta)
			if not hit or hit.shape!=0 or not hit.collider.has_meta(&"bark"):
				continue
			var point: Vector3 = hit.position
			if point.y<maxf(duel.MIN_GRIP_Y,origin.y+3.) or (p.hooked and p.anchor.distance_to(point)<3.):
				continue
			if not p.test_move(p.global_transform,(point-origin).limit_length(4.)):
				grips.append(Grip.new(point,grips.size()))
				if grips.size()>=limit:
					return grips
	return grips
