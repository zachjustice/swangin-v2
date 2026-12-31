extends "res://scripts/grove.gd"

const PERCHES := [
	Vector3(0, 9, 29), Vector3(0, 8, -30), Vector3(-16, 6, 19), Vector3(-6, -1, 2),
	Vector3(-51, -2, 7), Vector3(-64, -8, 12), Vector3(-38, -15, 12), Vector3(12, -12, -3),
	Vector3(-25, 27, 34), Vector3(-23, 31, -39), Vector3(8, 39, 2.5), Vector3(-6, 41, 5),
	Vector3(-12, 35, 16), Vector3(-36, 26, -3), Vector3(-54, 40, -7), Vector3(-26, 66, 20)
]
const ANCHOR_HINTS := [
	Vector3(0, 19, 13.6), Vector3(0, 19, -12.55), Vector3(0, 19, -36), Vector3(0, 23, 34),
	Vector3(-15, 26, -53), Vector3(-23, 24, -43), Vector3(-37, 34, -29), Vector3(-29, 34, -26),
	Vector3(-9.3, 25, 12), Vector3(-6, 27, 26), Vector3(10, 20.6, 17), Vector3(18, 30, 18),
	Vector3(11, 20, -21), Vector3(20, 26, -30), Vector3(-12, 26, -17), Vector3(-10, 20, -27),
	Vector3(6, 13, -47), Vector3(-4, 34, -63), Vector3(-22, 27, 13), Vector3(-26, 27, 21),
	Vector3(-25, 21, 34), Vector3(-19, 26, 47), Vector3(-10, 22, 60), Vector3(-33, 29, 20),
	Vector3(-42, 32, 23), Vector3(-54, 34, 30), Vector3(-60, 34, 35), Vector3(-9, 48, 21),
	Vector3(-36, 18, -3), Vector3(-47, 29, -6), Vector3(-55, 32, -7), Vector3(-65, 37, -17),
	Vector3(-74, 39, -21), Vector3(-82, 35, -19), Vector3(-67, 43, -5), Vector3(-70, 48, 2),
	Vector3(-43, 49, -7), Vector3(-34, 45, -5), Vector3(-38, 25, -11), Vector3(-33, 28, -18),
	Vector3(-48, 37, -39), Vector3(-55, 32, -40), Vector3(-59, 34, -47), Vector3(-25, 45, -21),
	Vector3(-20, 43, -16), Vector3(-13, 48, 10), Vector3(-5, 49, 10), Vector3(-26, 53, 15),
	Vector3(-6, 35, 5), Vector3(8, 32.6, 1.7), Vector3(15, 39, 4), Vector3(28, 42, 5),
	Vector3(0, 0.72, 34), Vector3(-16, -6, 19), Vector3(0.4, 1.8, 45), Vector3(6, 8, 56),
	Vector3(16, 15, 57), Vector3(11, 2, 26), Vector3(20, 9, 30), Vector3(0.16, 0.4, -33),
	Vector3(-13, -4.6, -18), Vector3(-0.4, -3.4, -45), Vector3(7, -9, -56), Vector3(13, -12, -58),
	Vector3(-7, -10, 2), Vector3(5, -17, -2), Vector3(15, -20, 0), Vector3(25, -25, 6),
	Vector3(-39, -16, 6), Vector3(-51, -10.5, 7), Vector3(-64, -16, 12), Vector3(-77, -17, 20),
	Vector3(-89, -10, 23), Vector3(-82, -5, 15), Vector3(-38, -23, 12), Vector3(-47, -29, 31),
	Vector3(-31, 61, -2), Vector3(-18, 70, 2), Vector3(-29, 65, 32), Vector3(-23, 56, -32),
	Vector3(-11.38, 31, 13.84), Vector3(-21.65, 12, 0)
]
var bark: TriangleMesh
var timber: MeshInstance3D
var rope: MeshInstance3D
var skyline := preload("res://scripts/sunreach_sky.gd").new()


func _ready():
	process_priority = 1
	title = "Sunreach"
	practice = true
	solo = true
	changes_sky = false
	add_child(valley)
	add_child(forest)
	add_child(outposts)
	add_child(ridge)
	add_child(air)
	var tree := (load("res://assets/models/sunreach.glb") as PackedScene).instantiate()
	forest.add_child(tree)
	timber = tree.get_node("Heartwood")
	bark = timber.mesh.generate_triangle_mesh()
	rope_surface = bark
	var body := StaticBody3D.new()
	body.name = "Heartwood"
	body.set_meta(&"bark",bark)
	var solid := CollisionShape3D.new()
	solid.shape = timber.mesh.create_trimesh_shape()
	body.add_child(solid)
	forest.add_child(body)
	for perch: Vector3 in PERCHES:
		var floor_hit := bark.intersect_segment(perch,perch-Vector3.UP*11.)
		assert(floor_hit, "Missing foothold "+str(perch))
		spawn_points.append(floor_hit.position)
	for hint: Vector3 in ANCHOR_HINTS:
		var underside := bark.intersect_segment(hint-Vector3.UP*5.6,hint+Vector3.UP*.25)
		assert(underside, "Missing anchor below hint "+str(hint))
		if underside:
			anchors.append(underside.position)
	_dress(tree)
	add_child(skyline)
	skyline.setup(valley)


func _dress(tree: Node):
	var options := OS.get_cmdline_user_args()
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://shaders/sunreach_bark.gdshader")
	wood.set_shader_parameter(&"plates",preload("res://assets/sunreach/plates.png"))
	wood.set_shader_parameter(&"sprays",preload("res://assets/sunreach/sprays.png"))
	wood.set_shader_parameter(&"sun",skyline.SUN.normalized())
	wood.set_shader_parameter(&"breakers",skyline.BREAKERS)
	wood.set_shader_parameter(&"clay","--clay" in options or "--blockout" in options)
	timber.material_override = wood
	var brush := wood.duplicate() as ShaderMaterial
	brush.set_shader_parameter(&"brush",true)
	for part: MeshInstance3D in [tree.get_node("Branchlets"),tree.get_node("Twigs")]:
		part.material_override = brush
		if part.name=="Twigs":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.foreground.append(brush)
	skyline.wind.append(brush)
	var crown := tree.get_node("Foliage") as MeshInstance3D
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://shaders/sunreach_leaves.gdshader")
	leaves.set_shader_parameter(&"sprays",preload("res://assets/sunreach/sprays.png"))
	leaves.set_shader_parameter(&"sun",skyline.SUN.normalized())
	leaves.set_shader_parameter(&"breakers",skyline.BREAKERS)
	leaves.set_shader_parameter(&"clay","--clay" in options)
	crown.material_override = leaves
	crown.visible = "--bare" not in options and "--blockout" not in options
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := tree.get_node("LeafShadows") as MeshInstance3D
	shade.material_override = leaves
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visible = crown.visible
	forest.groundcover = leaves
	skyline.wind.append(leaves)
	var mass := tree.get_node("LeafVolume") as MeshInstance3D
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color("909490")
	mass.material_override = leaf
	mass.visible = "--blockout" in options and "--bare" not in options
	skyline.wind.append(wood)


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
