extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const WIDTH := .025
const MAX_BENDS := 64
var points := PackedVector3Array()
var fixed := .0
var surface: TriangleMesh
var swing_pivot: Vector3
var length: float
var take_up: float


func clear():
	points.clear()
	fixed = .0


func inherit_path(other):
	points = other.points.duplicate()
	fixed = other.fixed


func current_anchor(pivot: Vector3) -> Vector3:
	return points[0] if points.size() else pivot


static func _hit(wood: TriangleMesh, from: Vector3, to: Vector3) -> Dictionary:
	var span := to-from
	if span.length_squared()<=4.*WIDTH*WIDTH:
		return {}
	return wood.intersect_segment(from,to-span.normalized()*WIDTH)


static func _edge(wood: TriangleMesh, swing_pivot: Vector3, free: Vector3, blocked: Vector3, hit: Dictionary) -> Vector3:
	for i in 8:
		var middle := (free+blocked)*.5
		var contact := _hit(wood,middle,swing_pivot)
		if contact:
			hit = contact
			blocked = middle
		else:
			free = middle
	var contact := Geometry3D.get_closest_point_to_segment(hit.position,swing_pivot,free)
	var offset: Vector3 = hit.normal*WIDTH*1.6
	var pivot: Vector3 = hit.position+offset
	for i in 6:
		if not _hit(wood,pivot,swing_pivot):
			if offset.dot(free-blocked)<.0 and _hit(wood,free,pivot):
				var other: Vector3 = hit.position-offset
				if not _hit(wood,free,other) and not _hit(wood,other,swing_pivot):
					return other
			return pivot
		pivot = pivot.lerp(contact,.5)
	return contact


func _shift(point: Vector3, delta: float):
	fixed = maxf(.0,fixed+delta)
	swing_pivot = point
	length = clampf(length-delta,.12,Actor.MAX_ROPE-fixed)
	if take_up>.0:
		take_up = maxf(.0,take_up-delta)


func _unwind(from: Vector3):
	while points.size() and not _hit(surface,from,points[-1]):
		var next := points[-1]
		points.resize(points.size()-1)
		_shift(next,-swing_pivot.distance_to(next))


func guide(actor: Actor, previous: Vector3):
	advance(previous,actor.chest(),actor.swing_pivot,actor.rope_length,actor._take_up)
	actor.swing_pivot = swing_pivot
	actor.rope_length = length
	actor._take_up = take_up


func advance(previous: Vector3, chest: Vector3, end: Vector3, span: float, slack_length: float):
	swing_pivot = end
	length = span
	take_up = slack_length
	_unwind(chest)
	for i in 5:
		var hit := _hit(surface,chest,swing_pivot)
		if not hit or points.size()>=MAX_BENDS:
			break
		var pivot := _edge(surface,swing_pivot,previous,chest,hit)
		_unwind(pivot)
		var paid := swing_pivot.distance_to(pivot)
		if paid<WIDTH or paid+fixed>Actor.MAX_ROPE-.15:
			break
		points.append(swing_pivot)
		_shift(pivot,paid)
	if points.size():
		length = minf(length,Actor.MAX_ROPE-fixed)


func to_hand(actor: Actor, hand: Vector3) -> PackedVector3Array:
	var chain := points.duplicate()
	chain.append(actor.swing_pivot)
	if surface:
		for i in 3:
			var contact := _hit(surface,hand,chain[-1])
			if not contact:
				break
			var pivot := _edge(surface,chain[-1],actor.chest(),hand,contact)
			if chain[-1].distance_to(pivot)<WIDTH:
				break
			chain.append(pivot)
	return chain


func slack(hand: Vector3, line: Vector3, sag: float, intervals: int) -> float:
	if not surface:
		return sag
	var low := .0
	var high := sag
	for attempt in 5:
		if sag<.005:
			break
		var previous := hand
		var clear_path := true
		for j in range(1,intervals+1):
			var t := float(j)/intervals
			var point := hand+line*t-Vector3.UP*sag*sin(PI*t)
			var hit := surface.intersect_segment(previous,point)
			if hit and hit.position.distance_to(hand+line)>WIDTH:
				clear_path = false
				break
			previous = point
		if clear_path:
			if attempt==0:
				return sag
			low = sag
		else:
			high = sag
		sag = (low+high)*.5
	return low*.96
