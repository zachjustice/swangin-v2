extends Node3D

const Valley := preload("res://scripts/valley.gd")
const Forest := preload("res://scripts/forest.gd")
const Ridge := preload("res://scripts/ridge.gd")
const Thermal := preload("res://scripts/thermal.gd")
const STATIONS := Forest.Giant.STATIONS + Forest.Stand.PERCHES
const TRUNKS := Forest.Stand.TRUNKS
const FALL_LIMIT := 36. - Forest.Giant.ROOT_DROP
const RADIUS := 120.
const LIVE_OAK := Vector3(-218,0,25)
const REDWOOD := Vector3(85,0,-126)

var spawn_points: Array[Vector3] = []
var anchors: Array[Vector3] = []
var rope_surface: TriangleMesh
var valley := Valley.new()
var forest := Forest.new()
var ridge := Ridge.new()
var air := Thermal.new()
var phase := 0
var practice := false
var solo := false
var title: String
var changes_sky := true


static func out_of_bounds(point: Vector3, free_roam := false) -> bool:
	if free_roam:
		var flat := Vector3(point.x,0,point.z)
		return point.y< -61. or (flat.distance_squared_to(Vector3(-21,0,0))>158.*158.
				and flat.distance_squared_to(REDWOOD)>96.*96.
				and flat.distance_squared_to(LIVE_OAK)>137.*137.)
	return point.y<FALL_LIMIT or point.x*point.x+point.z*point.z>RADIUS*RADIUS


func needs_reset(_point: Vector3) -> bool:
	return false


func start_count() -> int:
	return mini(Forest.Giant.STATIONS.size(),spawn_points.size())


func reset_sky():
	phase = 0
	valley.set_light(0,true)


func cycle_sky():
	phase = (phase+1)%4
	valley.set_light(phase)
