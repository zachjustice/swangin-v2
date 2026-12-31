extends "res://scripts/grove.gd"

const VioletTree := preload("res://scripts/violet_tree.gd")
const Dawn := preload("res://scripts/violet_dawn.gd")
const Distance := preload("res://scripts/violet_distance.gd")
const Garden := preload("res://scripts/violet_garden.gd")
const Drift := preload("res://scripts/violet_drift.gd")
const STEMS := [
	Vector4(-23,48,34,5.42), Vector4(24,51,-36,5.15),
	Vector4(-34,55,-9,6.35), Vector4(34,46,10,5.98),
	Vector4(-42,51,-54,5.82), Vector4(43,54,54,5.58),
	Vector4(-20,46,-77,4.9), Vector4(19,49,79,5.25),
	Vector4(-64,53,25,6.6), Vector4(68,47,-23,6.17)
]
const PERCHES := [
	[0,Vector3(0,4,27),3.25], [1,Vector3(0,3,-28),3.12],
	[2,Vector3(-8,1,-1),2.96], [3,Vector3(14,4.5,.5),2.86],
	[0,Vector3(-22,6,15),2.68], [1,Vector3(22,7,-18),2.63],
	[4,Vector3(-22,3,-33),2.58], [5,Vector3(24,2,30),2.54],
	[6,Vector3(-5,6,-54),3.04], [7,Vector3(4,7,54),2.9],
	[8,Vector3(-45,1,7),2.75], [9,Vector3(47,3,-8),2.55],
	[8,Vector3(-43,8,34),2.37], [9,Vector3(46,6,-34),2.3]
]
const ANCHOR_HINTS := [
	[3,Vector3(0,15.8,11.5)], [2,Vector3(0,16.6,-15.5)],
	[4,Vector3(0,18,-42)], [5,Vector3(0,19,42)],
	[0,Vector3(-14,18,12)], [1,Vector3(13,18,-13)],
	[5,Vector3(15,16,20)], [4,Vector3(-16,15,-21)],
	[3,Vector3(32,19,-10)], [2,Vector3(-32,18,11)],
	[8,Vector3(-26,21,33)], [9,Vector3(33,21,-33)],
	[6,Vector3(-21,17,-49)], [7,Vector3(19,19,46)],
	[8,Vector3(-44,15,18)], [9,Vector3(52,15,-18)],
	[0,Vector3(1,-16,18)], [1,Vector3(4,-21,-23)],
	[2,Vector3(-16,-11,-9)], [3,Vector3(19,-12,8)],
	[4,Vector3(-19,-19,-39)], [5,Vector3(14,-20,38)],
	[8,Vector3(-34,-9,23)], [9,Vector3(33,-12,-29)]
]


func _ready():
	title = "Violet Reach"
	changes_sky = false
	add_child(valley)
	add_child(forest)
	add_child(outposts)
	add_child(ridge)
	add_child(air)
	var garden := Garden.new()
	forest.groundcover = garden.material
	var bark := Forest.material(preload("res://shaders/violet_bark.gdshader"), {
		"rind": preload("res://assets/forest/reach/bark_brown_02_diff_2k.jpg"),
		"furrows": preload("res://assets/forest/reach/bark_brown_02_nor_gl_2k.jpg"),
		"finish": preload("res://assets/forest/reach/bark_brown_02_arm_2k.jpg"),
		"grain": preload("res://assets/forest/bark.png"),
		"moss": preload("res://assets/forest/moss.png"),
		"shade_map": preload("res://assets/forest/cluster.png")
	})
	forest.foreground.assign([garden.wood,garden.leaflets,bark])
	var trees: Array[VioletTree] = []
	for i in STEMS.size():
		var tree := VioletTree.new()
		tree.grow(i,STEMS[i],garden,anchors)
		trees.append(tree)
	for p in PERCHES:
		spawn_points.append(trees[p[0]].bough(p[1],p[2]))
	for hint in ANCHOR_HINTS:
		trees[hint[0]].bough(hint[1])
	for tree in trees:
		tree.finish(forest,bark)
	garden.plant(forest)
	garden.floor_cover.plant(forest)
	garden.vines.add_mesh(forest,"Lianas",garden.wood,106.,false)
	Dawn.build(valley)
	Distance.new().build(ridge,garden.crowns)
	Drift.build(air)


func reset_sky():
	Dawn.light_rangers(valley)
	valley.lighting.emit(valley.environment.fog_light_color,valley.environment.fog_light_energy,Vector3.ZERO)
