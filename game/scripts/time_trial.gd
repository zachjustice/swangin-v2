extends Node3D

signal collected

const Courses := preload("res://scripts/courses.gd")
const RADIUS := 2.2
var countdown := 3.
var elapsed := .0
var remaining: PackedVector3Array
var total: int
var _coins: MultiMesh
var _gold := ShaderMaterial.new()


func _init(arena):
	remaining = Courses.points(arena)
	total = remaining.size()


func _ready():
	if DisplayServer.get_name()=="headless":
		return
	var disc := CylinderMesh.new()
	disc.radial_segments = 32
	disc.top_radius = .82
	disc.bottom_radius = .82
	disc.height = .22
	_gold.shader = preload("res://shaders/coin.gdshader")
	disc.material = _gold
	_coins = MultiMesh.new()
	_coins.transform_format = MultiMesh.TRANSFORM_3D
	_coins.mesh = disc
	_coins.instance_count = total
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = _coins
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	_place()


func _place():
	if not _coins:
		return
	_coins.visible_instance_count = remaining.size()
	for i in remaining.size():
		var point := remaining[i]
		var face := Basis(Vector3.RIGHT,PI*.5).rotated(Vector3.UP,point.z*.12)
		_coins.set_instance_transform(i,Transform3D(face,point))


func advance(dt: float) -> bool:
	if _coins:
		_gold.set_shader_parameter("angle",fmod((elapsed-countdown)*3.2,TAU))
	if countdown>.0:
		countdown = maxf(.0,countdown-dt)
		if countdown<.000001:
			countdown = .0
		return false
	elapsed += dt
	return true


func nearest(at: Vector3) -> Vector3:
	var closest := Vector3.INF
	var distance := INF
	for point in remaining:
		var gap := at.distance_squared_to(point)
		if gap<distance:
			distance = gap
			closest = point
	return closest


func sweep(start: Vector3, end: Vector3):
	var before := remaining.size()
	for i in range(before-1,-1,-1):
		var point := remaining[i]
		var near := start if start==end else Geometry3D.get_closest_point_to_segment(point,start,end)
		if point.distance_squared_to(near)<=RADIUS*RADIUS:
			remaining.remove_at(i)
			if _coins:
				_sparks(point)
			collected.emit()
	if before!=remaining.size():
		_place()


func _sparks(point: Vector3):
	var sparks := CPUParticles3D.new()
	sparks.position = point
	sparks.amount = 22
	sparks.one_shot = true
	sparks.explosiveness = 1.
	sparks.lifetime = .36
	sparks.spread = 180.
	sparks.initial_velocity_min = 2.
	sparks.initial_velocity_max = 6.
	sparks.gravity = Vector3.DOWN*7.
	var fleck := BoxMesh.new()
	fleck.size = Vector3(.07,.16,.07)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(2.,1.45,.23)
	fleck.material = gold
	sparks.mesh = fleck
	sparks.finished.connect(sparks.queue_free)
	add_child(sparks)
	sparks.restart()
