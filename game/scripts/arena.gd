extends Node3D

## Cloud Circuit uses Blender models. Build the backdrop and sky switch here to update
## their palettes together.
const LAUNCH := preload("res://assets/models/launch.glb")
const ANCHOR := preload("res://assets/models/anchor.glb")
const BALLOON := preload("res://assets/models/balloon.glb")
const DECK := preload("res://shaders/arena_deck.gdshader")
const SKY := preload("res://shaders/arena_sky.gdshader")
const CLOUD := preload("res://shaders/arena_cloud.gdshader")
const ORB := preload("res://shaders/arena_orb.gdshader")

const ANCHORS := [
	Vector3(12, 6.5, 6),
	Vector3(-12, 6.5, 6),
	Vector3(9, 9, -6),
	Vector3(-9, 9, -6),
	Vector3(0, 16, 14),
	Vector3(0, 16, -14),
	Vector3(16, 18, 0),
	Vector3(-16, 18, 0),
]
const ANCHOR_WIDTHS := [4.6, 4.6, 5.0, 5.0, 4.0, 4.0, 4.0, 4.0]
const PALETTES := [
	{
		"zenith": Color("078fea"),
		"horizon": Color("ffedc2"),
		"nadir": Color("1dafe8"),
		"sun": Color("ffedbd"),
		"shade": Color("77b8de"),
		"cotton": Color("fffefa"),
		"ambient": Color("d4e0ff"),
		"key": Color("fff8e4"),
		"night": 0.0,
		"core": Color("8a39f8"),
		"swirl": Color("ff4baf"),
	},
	{
		"zenith": Color("7652be"),
		"horizon": Color("ffbc77"),
		"nadir": Color("fa78a2"),
		"sun": Color("ffdc8e"),
		"shade": Color("c47bb0"),
		"cotton": Color("fff1bd"),
		"ambient": Color("e2ceff"),
		"key": Color("ffd2a0"),
		"night": 0.22,
		"core": Color("257aff"),
		"swirl": Color("21efd0"),
	},
	{
		"zenith": Color("151553"),
		"horizon": Color("aa84dd"),
		"nadir": Color("313489"),
		"sun": Color("c4e5ff"),
		"shade": Color("454886"),
		"cotton": Color("98afff"),
		"ambient": Color("aab2ff"),
		"key": Color("c7d9ff"),
		"night": 1.0,
		"core": Color("f73573"),
		"swirl": Color("ffc224"),
	},
	{
		"zenith": Color("086a9c"),
		"horizon": Color("a5ffe1"),
		"nadir": Color("3995be"),
		"sun": Color("fffaca"),
		"shade": Color("63babd"),
		"cotton": Color("e9ffef"),
		"ambient": Color("b8edff"),
		"key": Color("fff9c4"),
		"night": 0.32,
		"core": Color("ff345f"),
		"swirl": Color("ffa674"),
	},
]

var spawn_points: Array[Vector3] = [
	Vector3(0, 0, 18),
	Vector3(0, 0, -18),
	Vector3(18, 0, 0),
	Vector3(-18, 0, 0),
	Vector3(14, 0, -14),
	Vector3(-14, 0, 14),
	Vector3(-14, 0, -14),
	Vector3(14, 0, 14),
]

var _sky := ShaderMaterial.new()
var _cloud := ShaderMaterial.new()
var _orb := ShaderMaterial.new()
var _light := DirectionalLight3D.new()
var _environment := Environment.new()
var _clouds := MultiMeshInstance3D.new()
var _balloons := Node3D.new()
var _orbit := Node3D.new()
var _ring := Node3D.new()
var _phase := 0
var _palette: Dictionary = PALETTES[0].duplicate()
var _transition: Tween
var _materials := {}
var _time := 0.0


func _ready() -> void:
	_sky.shader = SKY
	_cloud.shader = CLOUD
	_orb.shader = ORB
	_set_lighting()
	_build_course()
	_build_orb()
	_build_clouds()
	_build_balloons()
	_apply_palette(1.0, PALETTES[0])


func cycle_sky() -> void:
	_phase = (_phase + 1) % PALETTES.size()
	if _transition:
		_transition.kill()
	_transition = create_tween()
	var initial := _palette.duplicate()
	_transition.tween_method(_apply_palette.bind(initial), 0.0, 1.0, 1.65).set_trans(
		Tween.TRANS_SINE
	)


func _apply_palette(progress: float, initial: Dictionary) -> void:
	for key in initial:
		_palette[key] = lerp(initial[key], PALETTES[_phase][key], progress)
	for key in ["zenith", "horizon", "nadir", "sun", "night"]:
		_sky.set_shader_parameter(key, _palette[key])
	_cloud.set_shader_parameter("shade", _palette.shade)
	_cloud.set_shader_parameter("cotton", _palette.cotton)
	_cloud.set_shader_parameter("mist", _palette.horizon)
	_orb.set_shader_parameter("core", _palette.core)
	_orb.set_shader_parameter("swirl", _palette.swirl)
	_orb.set_shader_parameter("surge", (1.0 - progress) ** 6)
	_light.light_color = _palette.key
	_environment.ambient_light_color = _palette.ambient
	_environment.fog_light_color = _palette.horizon


func _set_lighting() -> void:
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = Sky.new()
	_environment.sky.sky_material = _sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_energy = 0.73
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_depth_begin = 24.0
	_environment.fog_depth_end = 212.0
	_environment.fog_depth_curve = 1.4
	_environment.fog_density = 0.72
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_light.rotation_degrees = Vector3(-45, -37, 0)
	_light.light_energy = .98
	_light.shadow_enabled = true
	_light.directional_shadow_max_distance = 64
	_light.shadow_normal_bias = 1.1
	add_child(_light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-21, 143, 0)
	fill.light_energy = 0.36
	fill.light_color = Color("ffe0ba")
	add_child(fill)


func _build_course() -> void:
	for i in spawn_points.size():
		var point := spawn_points[i]
		var width := 12.0 if i < 4 else 10.0
		var box := BoxShape3D.new()
		box.size = Vector3(width, 5.5, width)
		var pad := _static_body(point + Vector3.DOWN * 2.75, box)
		var model := LAUNCH.instantiate() as Node3D
		model.position.y = 2.75
		model.scale = Vector3(width / 12.0, 1.0, width / 12.0)
		model.rotation.y = snappedf(atan2(point.x, point.z), PI / 2.0)
		pad.add_child(model)
		if i >= 4:
			_swap(model, "Gold", Color("ff5778"))
		_swap(model, "Deck", Color("58b7ed") if i >= 4 else Color("23c9c9"))
	for i in ANCHORS.size():
		var width: float = ANCHOR_WIDTHS[i]
		var box := BoxShape3D.new()
		box.size = Vector3(1.03, 1.03, 1.03) * width
		var body := _static_body(ANCHORS[i], box)
		var model := ANCHOR.instantiate() as Node3D
		model.scale = Vector3.ONE * (width / 5.0)
		body.add_child(model)
		if i >= 4:
			_swap(model, "Honey", Color("ff516d"))
			_swap(model, "Gold", Color("fa8379"))


func _static_body(at: Vector3, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body


func _swap(model: Node3D, material_name: String, color: Color) -> void:
	var mesh := model.get_child(0) as MeshInstance3D
	for i in mesh.mesh.get_surface_count():
		var source := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if source.resource_name != material_name:
			continue
		var key := material_name + color.to_html()
		if not _materials.has(key):
			_materials[key] = _paint(source, color)
		mesh.set_surface_override_material(i, _materials[key])
		return


func _paint(source: StandardMaterial3D, color: Color) -> Material:
	if source.resource_name == "Deck":
		var surface := ShaderMaterial.new()
		surface.shader = DECK
		surface.set_shader_parameter("base", color)
		return surface
	var replacement := source.duplicate() as StandardMaterial3D
	replacement.albedo_color = color
	return replacement


func _build_orb() -> void:
	var collider := SphereShape3D.new()
	collider.radius = 1.6
	var body := _static_body(Vector3(0, 5, 0), collider)
	body.add_to_group("orb")
	var globe := SphereMesh.new()
	globe.radius = 1.6
	globe.height = 3.2
	globe.material = _orb
	_add_mesh(body, globe)
	var light := OmniLight3D.new()
	light.omni_range = 9
	light.light_color = Color("ff98ec")
	light.light_energy = 1.6
	body.add_child(light)
	body.add_child(_orbit)
	_orbit.add_child(_ring)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color("fff7ce")
	var halo := TorusMesh.new()
	halo.inner_radius = 2.19
	halo.outer_radius = 2.31
	halo.ring_segments = 8
	halo.rings = 72
	halo.material = white
	_add_mesh(_ring, halo)
	var satellite := SphereMesh.new()
	satellite.radius = .16
	satellite.height = .32
	satellite.material = white
	for i in 3:
		var jewel := _add_mesh(_ring, satellite)
		jewel.position = Vector3(2.25, 0, 0).rotated(Vector3.UP, TAU * i / 3.0)


func _add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(prop)
	return prop


func _build_clouds() -> void:
	# One draw call for all cloud puffs. The fixed seed keeps silhouettes consistent.
	var rng := RandomNumberGenerator.new()
	rng.seed = 420
	var puffs: Array[Transform3D] = []
	for i in 64:
		var angle := i * 2.4
		var range_from_center := rng.randf_range(108.0, 196.0)
		var height := rng.randf_range(-41, 96)
		if i >= 48:
			range_from_center = rng.randf_range(4.0, 125.0)
			height = rng.randf_range(-82.0, -60.0)
		var center := Vector3(sin(angle), 0, cos(angle)) * range_from_center + Vector3.UP * height
		var axis := Vector3(cos(angle), 0, -sin(angle))
		var base := rng.randf_range(7.0, 17.0)
		var bank := Basis(Vector3.UP, angle).scaled_local(Vector3(1.84, .72, 1.0) * base)
		puffs.append(Transform3D(bank, center))
		for j in 7:
			var x := rng.randf_range(-1.7, 1.7)
			var y := rng.randf_range(-.15, .60)
			var radius := rng.randf_range(.78, 1.18) - .12 * absf(x)
			var offset := (
				axis * x + Vector3.UP * y + axis.cross(Vector3.UP) * rng.randf_range(-.62, .62)
			)
			var basis := Basis.IDENTITY.scaled(Vector3(1, .96, 1) * radius * base)
			puffs.append(Transform3D(basis, center + base * offset))
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.rings = 10
	sphere.radial_segments = 20
	sphere.material = _cloud
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = sphere
	instances.instance_count = puffs.size()
	for i in puffs.size():
		instances.set_instance_transform(i, puffs[i])
	_clouds.multimesh = instances
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_clouds)


func _build_balloons() -> void:
	var colors := [Color("ff516b"), Color("795de6"), Color("ffac26"), Color("24bfbd")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 67
	add_child(_balloons)
	for i in 13:
		var balloon := BALLOON.instantiate() as Node3D
		var angle := TAU * (i + .10) / 13.0
		var distance := rng.randf_range(71, 126)
		balloon.position = Vector3(
			sin(angle) * distance, rng.randf_range(2, 57), cos(angle) * distance
		)
		if i == 5:
			balloon.position = Vector3(86, 12, -45)
		elif i == 6:
			balloon.position = Vector3(26, 8, -74)
		elif i == 7:
			balloon.position = Vector3(-40, 6.0, -69)
		elif i == 8:
			balloon.position = Vector3(-88, 24, -47)
		balloon.rotation.y = angle
		balloon.scale = Vector3.ONE * rng.randf_range(.93, 1.52)
		_balloons.add_child(balloon)
		_swap(balloon, "Melon", colors[i % colors.size()])
		var mesh := balloon.get_child(0) as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_time += delta
	_clouds.rotation.y = _time * .005
	_balloons.rotation.y = -_time * .008
	_balloons.position.y = 1.3 * sin(_time * .33)
	_orbit.rotation = Vector3(.32, _time * .24, .29)
	_ring.rotation.y = _time * 1.3
