extends Node3D

const Valley := preload("res://scripts/valley.gd")
const Forest := preload("res://scripts/forest.gd")
const Outposts := preload("res://scripts/outposts.gd")
const Ridge := preload("res://scripts/ridge.gd")
const Thermal := preload("res://scripts/thermal.gd")
const STATIONS := Forest.Giant.STATIONS + Forest.Stand.PERCHES
const TRUNKS := Forest.Stand.TRUNKS
const FALL_LIMIT := 36. - Forest.Giant.ROOT_DROP
const RADIUS := 120.

var spawn_points: Array[Vector3] = []
var anchors: Array[Vector3] = []
var rope_surface: TriangleMesh
var valley := Valley.new()
var forest := Forest.new()
var outposts := Outposts.new()
var ridge := Ridge.new()
var air := Thermal.new()
var phase := 0
var practice := false
var solo := false
var title := "Three Oaks"
var changes_sky := true


static func out_of_bounds(point: Vector3, free_roam := false) -> bool:
	if free_roam:
		return point.y< -61. or Vector2(point.x+21.,point.z).length_squared()>158.*158.
	return point.y<FALL_LIMIT or point.x*point.x+point.z*point.z>RADIUS*RADIUS


func needs_reset(_point: Vector3) -> bool:
	return false


func start_count() -> int:
	return mini(Forest.Giant.STATIONS.size(),spawn_points.size())


func _ready():
	spawn_points.assign(STATIONS)
	add_child(valley)
	add_child(forest)
	forest.build(anchors,8219)
	forest.follow_sun(valley.sun)
	add_child(outposts)
	outposts.build(STATIONS.slice(0,2))
	ridge.position.y = -Forest.Giant.ROOT_DROP
	add_child(ridge)
	ridge.build()
	valley.lighting.connect(ridge.weather.bind(valley.sun))
	valley.lighting.connect(ridge.basin.weather)
	valley.lighting.connect(ridge.tower.weather)
	valley.lighting.connect(outposts.weather)
	valley.set_light(0,true)
	add_child(air)
	air.build(1.8)


func reset_sky():
	phase = 0
	valley.set_light(0,true)


func cycle_sky():
	phase = (phase+1)%4
	valley.set_light(phase)
