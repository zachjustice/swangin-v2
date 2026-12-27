extends Node3D
## The lookout oaks and the taller canopy share bark, foliage and light.

const Giant = preload("res://scripts/forest_giant.gd")
const Oak = preload("res://scripts/forest_tree.gd")
const Contact = preload("res://scripts/forest_ao.gd")
const Plants = preload("res://scripts/forest_plants.gd")
const CLUSTER := preload("res://assets/forest/cluster.png")
const LEAVES := preload("res://shaders/forest_leaves.gdshader")
var groundcover: ShaderMaterial
var _lit_materials: Array[ShaderMaterial] = []
var _sun: DirectionalLight3D
var _incident := Vector3.ZERO
var _tint := Color.TRANSPARENT


func follow_sun(sun: DirectionalLight3D):
	_sun = sun
	_update_light()


# When the shoulder camera reaches the climber's eyes the opening should
# follow the reticle instead of parting leaves for a body out of view.
func clear_aim(close: float):
	var cone := Vector4(.162,.171,7.2,1.).lerp(Vector4(.0,.05,9.5,.36),close)
	for surface in _lit_materials:
		if surface.shader==LEAVES:
			surface.set_shader_parameter("sightline",cone)


func _process(_delta: float):
	if _sun:
		_update_light()


func _update_light():
	var dir := _sun.global_basis.z
	var tint := _sun.light_color.srgb_to_linear() * (_sun.light_energy * .5)
	if _incident.is_equal_approx(dir) and _tint.is_equal_approx(tint):
		return
	_incident = dir
	_tint = tint
	for surface in _lit_materials:
		if surface.shader==LEAVES:
			continue
		surface.set_shader_parameter("incident", dir)
		surface.set_shader_parameter("solar_color", Vector3(tint.r, tint.g, tint.b))


func build(anchors: Array[Vector3], seed_value: int) -> Plants:
	var materials := {
		"plants": Plants.new(),
		"contact": Contact.new(),
		"bark": material(preload("res://shaders/forest_bark.gdshader"), {
			"shade_map": CLUSTER,
			"grain": preload("res://assets/forest/bark.png"),
			"cushion": preload("res://assets/forest/moss.png")
		}),
		"timber": material(preload("res://shaders/forest_timber.gdshader"), {
			"shade_map": CLUSTER,
			"timber": preload("res://assets/forest/timber.png")
		}),
		"cluster": material(LEAVES, {"spray": CLUSTER}),
		"oak": material(LEAVES, {"spray": preload("res://assets/forest/oak.png")}),
	}
	groundcover = materials.plants.material
	_lit_materials.assign(
		[
			materials.bark,
			materials.timber,
			materials.cluster,
			materials.oak,
			materials.plants.material
		]
	)
	for i in Giant.STEMS.size():
		if i < Giant.Site.FORK:
			materials.contact.select(i)
		var tree := Oak.new()
		tree.name = "Oak%02d" % i
		tree.build(i, seed_value + i * 4357, materials, anchors)
		add_child(tree)
	materials.timber.set_shader_parameter("root_mask", materials.contact.finish())
	return materials.plants


static func material(shader: Shader, textures: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	for key in textures:
		result.set_shader_parameter(key, textures[key])
	return result
