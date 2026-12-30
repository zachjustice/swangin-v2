extends Node3D

const Valley := preload("res://scripts/valley.gd")
const HORIZON := preload("res://shaders/sunreach_sky.gdshader")
const BREAKERS := preload("res://assets/sunreach/breakers.png")
const SUN := Vector3(.67,.48,-.70)
var sky := ShaderMaterial.new()
var sea := ShaderMaterial.new()
var vapor := ShaderMaterial.new()
var wash := ShaderMaterial.new()
var air: Valley
var breeze := .0
var wind: Array[ShaderMaterial] = []


func setup(valley: Valley):
	air = valley
	wind.append_array([sky,sea,vapor,wash])
	sky.shader = HORIZON
	sky.set_shader_parameter(&"breakers",BREAKERS)
	sky.set_shader_parameter(&"sun",SUN.normalized())
	clouds()
	banks()
	groves()
	var env := valley.environment
	env.background_mode = Environment.BG_SKY
	env.sky.sky_material = sky
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ssr_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bbcbff")
	env.ambient_light_sky_contribution = .0
	env.ambient_light_energy = .79
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_light_color = Color("699aff")
	env.fog_light_energy = 1.
	env.fog_density = .91
	env.fog_sun_scatter = .138
	env.fog_aerial_perspective = .18
	env.fog_depth_begin = 7.
	env.fog_depth_end = 184.
	env.fog_depth_curve = 1.36
	env.tonemap_exposure = .90
	env.glow_intensity = .33
	env.glow_hdr_threshold = 1.36
	env.glow_hdr_scale = .71
	valley.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	valley.sun.directional_shadow_max_distance = 86.
	valley.sun.directional_shadow_split_1 = .197
	valley.sun.shadow_normal_bias = .96
	valley.fill.light_cull_mask = 2
	valley.shafts.set_shader_parameter(&"sunlight",SUN.normalized())
	valley.shafts.set_shader_parameter(&"gain",.48)
	valley.shafts.set_shader_parameter(&"tint",Color("ffdfa5"))
	light()


func clouds():
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(440.,440.)
	mesh.subdivide_width = 179
	mesh.subdivide_depth = 179
	sea.shader = preload("res://shaders/sunreach_clouds.gdshader")
	sea.set_shader_parameter(&"breakers",BREAKERS)
	sea.set_shader_parameter(&"sun",SUN.normalized())
	var layer := MeshInstance3D.new()
	layer.mesh = mesh
	layer.material_override = sea
	layer.custom_aabb = AABB(Vector3(-1500,-99,-1500),Vector3(3000,66,3000))
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)


func banks():
	vapor.shader = preload("res://shaders/sunreach_vapor.gdshader")
	vapor.set_shader_parameter(&"atlas",preload("res://assets/sunreach/cumulus.png"))
	vapor.set_shader_parameter(&"sun",SUN.normalized())
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.,.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1674
	for group in [[9,101.,48.],[17,212.,97.],[19,372.,120.],[25,606.,197.]]:
		for i: int in group[0]:
			var bearing := TAU*(i+rng.randf_range(-.41,.42))/float(group[0])
			var radius: float = group[1]+rng.randf_range(-.5,.5)*group[2]
			var span: float = group[2]*rng.randf_range(.97,2.22)
			var node := MeshInstance3D.new()
			node.mesh = sheet
			node.material_override = vapor
			node.position = Vector3(-21.+sin(bearing)*radius,-66.+radius*rng.randf_range(-.025,.077),cos(bearing)*radius)
			node.scale = Vector3.ONE*span
			node.extra_cull_margin = 1.
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_instance_shader_parameter(&"cell",Vector2(i%2,rng.randi_range(0,3)))
			node.set_instance_shader_parameter(&"thickness",rng.randf_range(.45,1.18))
			add_child(node)


func groves():
	var stand := (load("res://assets/models/sunreach_horizon.glb") as PackedScene).instantiate()
	var canopy := stand.get_child(0) as MeshInstance3D
	wash.shader = preload("res://shaders/sunreach_distant.gdshader")
	wash.render_priority = -42
	wash.set_shader_parameter(&"breakers",BREAKERS)
	wash.set_shader_parameter(&"sprays",preload("res://assets/sunreach/sprays.png"))
	wash.set_shader_parameter(&"sun",SUN.normalized())
	canopy.material_override = wash
	canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stand)


func light():
	air.sun.look_at(-SUN,Vector3.UP)
	air.sun.light_color = Color("ffe1af")
	air.sun.light_energy = 2.14
	air.lighting.emit(air.environment.fog_light_color,1.,Vector3.ZERO)


func _physics_process(delta: float):
	breeze += delta
	for surface in wind:
		surface.set_shader_parameter(&"breeze",breeze)
