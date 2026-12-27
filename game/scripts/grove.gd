extends Node3D
## Two porches and four natural footholds. Position data lives with the branching plans.

const Valley := preload("res://scripts/valley.gd")
const Forest := preload("res://scripts/forest.gd")
const Outposts := preload("res://scripts/outposts.gd")
const Ridge := preload("res://scripts/ridge.gd")
const Thermal := preload("res://scripts/thermal.gd")
const STATIONS := Forest.Giant.STATIONS
const TRUNKS := Forest.Giant.TRUNKS
const FALL_LIMIT := 36. - Forest.Giant.ROOT_DROP
const RADIUS := 120.

var spawn_points: Array[Vector3] = []
var anchors: Array[Vector3] = []
var valley := Valley.new()
var forest := Forest.new()
var outposts := Outposts.new()
var ridge := Ridge.new()
var air := Thermal.new()
var phase := 0
var practice := false


static func out_of_bounds(point: Vector3) -> bool:
	# A deep swing has the same lateral clearance as one at deck height.
	return point.y<FALL_LIMIT or point.x*point.x+point.z*point.z>RADIUS*RADIUS


func _ready():
	spawn_points.assign(STATIONS)
	add_child(valley)
	add_child(forest)
	forest.build(anchors,8219)
	forest.follow_sun(valley.sun)
	add_child(outposts)
	outposts.build(STATIONS.slice(0,2))
	# Keep the lookout, treetops and mist below the playable space.
	ridge.position.y = -Forest.Giant.ROOT_DROP
	add_child(ridge)
	ridge.build()
	valley.lighting.connect(ridge.weather.bind(valley.sun))
	valley.lighting.connect(ridge.basin.weather)
	valley.lighting.connect(ridge.tower.weather)
	valley.lighting.connect(outposts.weather)
	valley.set_light(0,true)
	add_child(air)
	air.build()


func reset_sky():
	phase = 0
	valley.set_light(0,true)


func cycle_sky():
	phase = (phase+1)%4
	valley.set_light(phase)
