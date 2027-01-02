extends RefCounted

const Climber := preload("res://scripts/climber.gd")
const Sunreach := preload("res://scripts/sunreach.gd")
const REVEAL := .28
const INSET := .25
var reveal_left := .0
var heading := .0
var _places: Dictionary[Vector3i, Vector3] = {}


func _remember(inside: Vector3):
	var cell := Vector3i(inside.floor())
	_places.erase(cell)
	_places[cell] = inside


func follow(hero: Climber, arena: Sunreach, was_grounded: bool):
	var travel := hero.velocity.slide(Vector3.UP)
	var speed := travel.length()
	var steep_fall := hero.velocity.y < -speed
	if speed>1. and (hero.grounded or hero.rope_loaded or was_grounded or not steep_fall):
		heading = atan2(-travel.x,-travel.z)
	if hero.hooked and hero.rope_loaded and hero.cast_origin.is_finite():
		var anchor := hero.current_anchor()
		var line := hero.cast_origin.direction_to(anchor)
		var hit := arena.rope_surface.intersect_segment(anchor-line*.3,anchor+line*.3)
		if hit:
			_remember(hit.position-hit.normal*INSET)
		hero.cast_origin = Vector3.INF
	if hero.grounded:
		_floor(hero,arena)
	elif hero.grip.mode!=Climber.SurfaceGrip.Mode.FREE and hero.grip.hold.body:
		var contact := hero.grip.footing if hero.grip.footing.body else hero.grip.hold
		_remember(contact.point-contact.normal*INSET)


func _floor(hero: Climber, arena: Sunreach):
	for i in hero.get_slide_collision_count():
		var hit := hero.get_slide_collision(i)
		for j in hit.get_collision_count():
			if hit.get_normal(j).y>=cos(hero.floor_max_angle):
				_remember(hit.get_position(j)-hit.get_normal(j)*INSET)
				return
	var floor_hit := arena.rope_surface.intersect_segment(hero.chest(),hero.position-Vector3.UP*.5)
	if floor_hit and floor_hit.normal.y>=cos(hero.floor_max_angle):
		_remember(floor_hit.position-floor_hit.normal*INSET)


func restore(hero: Climber, arena: Sunreach):
	hero.spawn(_footing(hero,arena))
	hero.rotation.y = heading
	hero.grounded = true
	hero.protection = .0
	hero.reset_physics_interpolation()
	reveal_left = REVEAL


func _footing(hero: Climber, arena: Sunreach) -> Vector3:
	var places := _places.values()
	for i in range(places.size()-1,-1,-1):
		var point := _nearby(hero,arena,places[i])
		if point.is_finite():
			return point
	return arena.spawn_points[0]


func _nearby(hero: Climber, arena: Sunreach, inside: Vector3) -> Vector3:
	var wood := arena.rope_surface
	var owner := arena.branch_at(arena.BOUGHS.data,inside)
	for radius: float in [.0,.65,1.3,2.,2.7]:
		for i in (1 if radius==.0 else 12):
			var offset := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12.)*radius
			for rise: float in [.0,.8,-.8,1.6]:
				var origin := inside+offset+Vector3.UP*rise
				if origin!=inside and wood.intersect_segment(inside,origin):
					continue
				var hit := wood.intersect_segment(origin,inside+offset+Vector3.UP*8.)
				if not hit or absf(hit.normal.y)<.9:
					continue
				var point: Vector3 = hit.position
				if arena.needs_reset(point) or not _clear(hero,wood,point):
					continue
				if arena.branch_at(arena.BOUGHS.data,point)==owner:
					return point
	return Vector3.INF


func _clear(hero: Climber, wood: TriangleMesh, point: Vector3) -> bool:
	var pose := Transform3D(Basis.IDENTITY,point+Vector3.UP*.1)
	if hero.test_move(pose,Vector3.UP*.45,null,hero.safe_margin,true):
		return false
	for i in 8:
		var side := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)*.72
		var foot := point+side
		var hit := wood.intersect_segment(foot+Vector3.UP*.42,foot-Vector3.UP*.42)
		if not hit or hit.normal.y<.72:
			return false
		var chest := point+hero.CHEST_OFFSET
		if wood.intersect_segment(chest,chest+side*1.5):
			return false
	return true
