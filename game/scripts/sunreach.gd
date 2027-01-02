extends "res://scripts/grove.gd"

const PERCHES := [
	"Launch/south", "Sound/north", "Launch/inner", "Bridge/west", "Scoop/shelf",
	"Scoop/bend", "Keel/rest", "Bridge/east", "Cradle/crown", "North/top",
	"Spindle/outer", "Spindle/inner", "Lantern/perch", "West/fork", "West/rim",
	"Beacon/high"
]
const ANCHOR_HINTS := [
	"Window/crossing", "Arch/crossing", "Kite/north", "Lantern/south", "North/upper",
	"North/lower", "Eagle/base", "North/fork", "Window/inner", "Lantern/turn",
	"Window/outer", "Window/tip", "Arch/outer", "Arch/tip", "Kite/inner",
	"Kite/bend", "Kite/low", "North/tip", "Cradle/inner", "Cradle/fork",
	"Cradle/crown", "Cradle/bend", "Cradle/tip", "Tide/inner", "Tide/shelf",
	"Tide/bend", "Tide/tip", "Mast/high", "West/fork", "West/rise",
	"West/rim", "West/bend", "West/outer", "West/tip", "Thunder/inner",
	"Thunder/tip", "Rook/high", "Rook/inner", "North/base", "North/bend",
	"Eagle/rise", "Eagle/outer", "Eagle/tip", "Crest/graze", "Crest/inner",
	"Maiden/inner", "Maiden/outer", "Beacon/rise", "Spindle/inner", "Spindle/outer",
	"Spindle/bend", "Spindle/tip", "Launch/lip", "Launch/inner", "Launch/bend",
	"Launch/rise", "Launch/tip", "Cant/inner", "Cant/outer", "Sound/lip",
	"Sound/inner", "Sound/bend", "Sound/low", "Sound/tip", "Bridge/west",
	"Bridge/bend", "Bridge/outer", "Bridge/tip", "Scoop/base", "Scoop/shelf",
	"Scoop/bend", "Scoop/fork", "Scoop/tip", "Spur/low", "Keel/rest",
	"Keel/bend", "Finial/inner", "Heart/high", "Beacon/tip", "Crest/high",
	"Lantern/perch", "Heart/rim"
]
const OAK_LIMBS := [
	Vector3(89,19,-2), Vector3(76,16,1), Vector3(58,19,-1), Vector3(43,17,1),
	Vector3(26,21,-2), Vector3(24,58,4), Vector3(-14,34,-2), Vector3(-30,47,-4),
	Vector3(-21,10,4), Vector3(-45,12,0), Vector3(-68,14,1)
]
const BOUGHS := preload("res://assets/sunreach/boughs.json")
const SOUTH := "Launch/south"
const NORTH := "Sound/north"
const CAST := "Window/crossing"
const TRANSFER := "Arch/crossing"
const GRAZE := "Crest/graze"
var oak_hooks: Array[Vector3] = []
var bark: TriangleMesh
var timber: MeshInstance3D
var rope: MeshInstance3D
var skyline := preload("res://scripts/sunreach_sky.gd").new()
var footholds: Dictionary[String, Vector3] = {}
var catches: Dictionary[String, Vector3] = {}


func resolve_markers(branches: Dictionary, hints: Array, perches: Array = PERCHES) -> String:
	var knots := {}
	for branch: String in branches:
		for knot: Array in branches[branch]:
			if knot.size()<5:
				continue
			var key := branch+"/"+str(knot[4])
			if knots.has(key):
				return "Duplicate marker "+key
			knots[key] = knot
	var floors: Dictionary[String, Vector3] = {}
	var hooks: Dictionary[String, Vector3] = {}
	for kind: String in ["floor","hint"]:
		var points := floors if kind=="floor" else hooks
		for key: String in (perches if kind=="floor" else hints):
			if points.has(key):
				return "Duplicate "+kind+" "+key
			if not knots.has(key):
				return "Missing "+kind+" "+key
			var point := _project(knots[key],kind)
			if not point.is_finite() or branch_at(branches,point)!=key.get_slice("/",0):
				return "Unreachable "+kind+" "+key
			points[key] = point
	for key in [SOUTH,NORTH]:
		if not floors.has(key):
			return "Missing floor "+key
	for key in [CAST,TRANSFER,GRAZE]:
		if not hooks.has(key):
			return "Missing hint "+key
	footholds = floors
	catches = hooks
	spawn_points.assign([floors[SOUTH],floors[NORTH]])
	for key in floors:
		if key!=SOUTH and key!=NORTH:
			spawn_points.append(floors[key])
	anchors.assign(hooks.values())
	anchors.append_array(oak_hooks)
	return ""


func branch_at(branches: Dictionary, point: Vector3) -> String:
	var nearest := 1.4
	var best := ""
	for branch: String in branches:
		var path: Array = branches[branch]
		for i in range(1,path.size()):
			var a: Array = path[i-1]
			var b: Array = path[i]
			var start := Vector3(a[0],a[1],a[2])
			var span := Vector3(b[0],b[1],b[2])-start
			var t := clampf((point-start).dot(span)/span.length_squared(),0.,1.)
			var distance := point.distance_to(start+span*t)/lerpf(a[3],b[3],t)
			if distance<nearest:
				nearest = distance
				best = branch
			elif distance==nearest and branch!=best:
				best = ""
	return best


func _project(knot: Array, kind: String) -> Vector3:
	var center := Vector3(knot[0],knot[1],knot[2])
	var offsets: Dictionary = knot[5] if knot.size()>5 else {}
	var offset: Array = offsets.get(kind,[0,0,0])
	var origin := center+Vector3(offset[0],offset[1],offset[2])
	var floor_marker := kind=="floor"
	var start := origin if floor_marker else origin-Vector3.UP*5.6
	var end := origin-Vector3.UP*11. if floor_marker else origin+Vector3.UP*.25
	var hit := bark.intersect_segment(start,end)
	if not hit or hit.position.distance_to(center)>float(knot[3])*2.5+.5:
		return Vector3.INF
	if floor_marker and hit.normal.y<.75:
		return Vector3.INF
	return hit.position


func _ready():
	process_priority = 1
	title = "Sunreach"
	practice = true
	solo = true
	changes_sky = false
	add_child(valley)
	add_child(forest)
	add_child(ridge)
	add_child(air)
	var tree := (load("res://assets/models/sunreach.glb") as PackedScene).instantiate()
	forest.add_child(tree)
	timber = tree.get_node("Heartwood")
	bark = _solid(timber,"Heartwood")
	var faces := timber.mesh.get_faces()
	var redwood := _neighbor("Redwood",REDWOOD,faces)
	var oak := _neighbor("LiveOak",LIVE_OAK,faces)
	rope_surface = TriangleMesh.new()
	rope_surface.create_from_faces(faces)
	var problem := resolve_markers(BOUGHS.data,ANCHOR_HINTS)
	if not problem.is_empty():
		push_error(problem)
		return
	_dress([tree,redwood,oak])
	add_child(skyline)
	skyline.setup(valley)


func _neighbor(label: String, at: Vector3, faces: PackedVector3Array) -> Node3D:
	var asset := "res://assets/models/"+label.to_snake_case()+".glb"
	var tree := (load(asset) as PackedScene).instantiate() as Node3D
	tree.name = label
	tree.position = at
	forest.add_child(tree)
	var trunk := tree.get_node("Heartwood") as MeshInstance3D
	var surface := _solid(trunk,label+"Bark")
	faces.append_array(trunk.global_transform*trunk.mesh.get_faces())
	for part in ["Branchlets","Twigs","Foliage","LeafShadows"]:
		tree.get_node(part).set_instance_shader_parameter(&"part_for_camera",false)
	if label=="LiveOak":
		for center in OAK_LIMBS:
			var hit := surface.intersect_segment(center-Vector3.UP*6.,center+Vector3.UP*2.)
			if hit:
				oak_hooks.append(trunk.global_transform*hit.position)
			else:
				push_error("Missing oak anchor at "+str(center))
	return tree


func _solid(part: MeshInstance3D, label: String) -> TriangleMesh:
	var surface := part.mesh.generate_triangle_mesh()
	var body := StaticBody3D.new()
	body.name = label
	body.set_meta(&"bark",surface)
	var solid := CollisionShape3D.new()
	solid.shape = part.mesh.create_trimesh_shape()
	body.add_child(solid)
	forest.add_child(body)
	body.global_transform = part.global_transform
	return surface


func _dress(trees: Array):
	var options := OS.get_cmdline_user_args()
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://shaders/sunreach_bark.gdshader")
	wood.set_shader_parameter(&"plates",preload("res://assets/sunreach/plates.png"))
	wood.set_shader_parameter(&"sprays",preload("res://assets/sunreach/sprays.png"))
	wood.set_shader_parameter(&"sun",skyline.SUN.normalized())
	wood.set_shader_parameter(&"breakers",skyline.BREAKERS)
	wood.set_shader_parameter(&"clay","--clay" in options or "--blockout" in options)
	skyline.wind.append(wood)
	var brush := wood.duplicate() as ShaderMaterial
	brush.set_shader_parameter(&"brush",true)
	forest.foreground.append(brush)
	skyline.wind.append(brush)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://shaders/sunreach_leaves.gdshader")
	leaves.set_shader_parameter(&"sprays",preload("res://assets/sunreach/sprays.png"))
	leaves.set_shader_parameter(&"sun",skyline.SUN.normalized())
	leaves.set_shader_parameter(&"breakers",skyline.BREAKERS)
	leaves.set_shader_parameter(&"clay","--clay" in options)
	forest.groundcover = leaves
	skyline.wind.append(leaves)
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color("909490")
	for tree: Node in trees:
		(tree.get_node("Heartwood") as MeshInstance3D).material_override = wood
		for part: MeshInstance3D in [tree.get_node("Branchlets"),tree.get_node("Twigs")]:
			part.material_override = brush
			if part.name=="Twigs":
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var crown := tree.get_node("Foliage") as MeshInstance3D
		crown.material_override = leaves
		crown.visible = "--bare" not in options and "--blockout" not in options
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := tree.get_node("LeafShadows") as MeshInstance3D
		shade.material_override = leaves
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visible = crown.visible
		var mass := tree.get_node("LeafVolume") as MeshInstance3D
		mass.material_override = leaf
		mass.visible = "--blockout" in options and "--bare" not in options


func reset_sky():
	skyline.light()


func _process(_dt: float):
	if not rope:
		return
	var camera := get_viewport().get_camera_3d()
	var palm := Vector3.ZERO
	var cable := Vector3.ZERO
	var slack := Vector3.ZERO
	if rope.is_visible_in_tree() and camera:
		var view := camera.get_camera_transform().affine_inverse()
		cable = view.basis*rope.global_basis.y
		palm = view*rope.global_position-cable*.5
		slack = view.basis.y*float(rope.get_instance_shader_parameter(&"slack"))
	for surface: ShaderMaterial in [forest.groundcover,forest.foreground[0]]:
		surface.set_shader_parameter(&"palm",palm)
		surface.set_shader_parameter(&"cable",cable)
		surface.set_shader_parameter(&"slack",slack)


func needs_reset(p: Vector3) -> bool:
	return out_of_bounds(p,solo)
