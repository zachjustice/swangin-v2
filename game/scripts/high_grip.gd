extends RefCounted
## Quick casts follow a bearing in camera space. Recovery chooses an open path up.

const Actor := preload("res://scripts/actor.gd")
const DIRECTIONS := {
	KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT,
	KEY_Q: Vector3(-1,0,-1), KEY_E: Vector3(1,0,-1)
}

var _standing := .0


func perched(p: Actor, floor_y: float, dt: float) -> bool:
	var below := not p.dead and p.grounded and not p.hooked and p.position.y<floor_y-2.2
	if below and p.velocity.length_squared()<10.24:
		_standing = minf(.32,_standing+dt)
	else:
		_standing = .0
	return _standing>=.25


func directed(duel, key: Key, view: Basis, nearby := false) -> Vector3:
	if key==KEY_F:
		return recover(duel)
	var p: Actor = duel.player
	var origin := p.chest()
	var high := key==KEY_R
	var local: Vector3 = DIRECTIONS.get(key,Vector3.FORWARD)
	var bearing := view*local.normalized()
	# A small sideways offset can throw a fast transfer well past a porch.
	# Favor the requested bearing on transfers and explicit side casts.
	var bearing_weight := 54. if p.hooked or local.x!=.0 else 28.
	var best := INF
	var choice := Vector3.INF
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
		if score>=best:
			continue
		var point: Vector3 = duel.bark_grip(origin,hint)
		if not point.is_finite():
			continue
		# Prefer a usable swing over a closer grip behind a protruding lip.
		if p.test_move(p.global_transform,(point-origin).limit_length(4.)):
			score += 26.
		if score<best:
			best = score
			choice = point
	if choice.is_finite():
		return choice
	# At the edges of the grove a useful piece of wood may fall between hints.
	return _probe(duel,bearing,[76.,63.,52.] if high else [39.,54.,25.,70.])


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
				[71.,57.,82.,44.],true)
		if upper.is_finite():
			return upper
	return choice


# Only on explicit key presses. Sweep a short fan on the requested bearing, or
# all around a stranded runner. Check the full capsule before accepting a hit.
func _probe(duel, bearing: Vector3, pitches: Array, around := false) -> Vector3:
	var p: Actor = duel.player
	var origin := p.chest()
	var angles := [0.,30.,-30.,60.,-60.,90.,-90.,120.,-120.,150.,-150.,180.] if around else [0.,18.,-18.,38.,-38.]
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
				return point
	return Vector3.INF
