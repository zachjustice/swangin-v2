extends RefCounted

const Valley := preload("res://scripts/valley.gd")
const AXIS := Vector3(-.49,.8,-.42)
const POOL := Vector3(-6.,.0,-3.)
const CLOUD := preload("res://assets/forest/reach/mist.png")


static func build(valley: Valley):
	valley.set_light(0,true)
	var env := valley.environment
	var source := AXIS.normalized()
	valley.sky.shader = preload("res://shaders/violet_sky.gdshader")
	valley.sky.set_shader_parameter("sun",source)
	valley.sky.set_shader_parameter("cloud",CLOUD)
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bbd3df")
	env.ambient_light_energy = .5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssr_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .91
	env.glow_intensity = .26
	env.glow_hdr_threshold = 1.43
	env.glow_hdr_scale = .91
	env.glow_bloom = .0
	env.fog_light_color = Color("99c2d6")
	env.fog_light_energy = 1.
	env.fog_depth_begin = 12.
	env.fog_depth_end = 151.
	env.fog_depth_curve = 1.39
	env.fog_density = .48
	env.fog_sun_scatter = .055
	env.fog_aerial_perspective = .06
	valley.sun.look_at(-source,Vector3.UP)
	valley.sun.light_color = Color("ffe4b5")
	valley.sun.light_energy = 2.35
	valley.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	valley.sun.directional_shadow_max_distance = 39.
	valley.sun.directional_shadow_fade_start = .78
	valley.sun.directional_shadow_blend_splits = false
	valley.sun.shadow_normal_bias = .84
	valley.sun.shadow_contact_shadows_allow = false
	valley.fill.look_at(Vector3(-.6,-.28,-.84),Vector3.UP)
	valley.fill.light_color = Color("a9d7cb")
	valley.fill.light_energy = .1
	valley.shafts.shader = preload("res://shaders/violet_beam.gdshader")
	valley.shafts.set_shader_parameter("pool",POOL+Vector3(1.,.0,2.))
	valley.shafts.set_shader_parameter("axis",source)
	valley.shafts.set_shader_parameter("cloud",CLOUD)


static func light_rangers(valley: Valley):
	valley.portrait(.0)
	valley.key.light_color = Color("fff0d9")
	valley.key.light_energy = .264
	valley.rim.rotation_degrees = Vector3(-18.,-115.,.0)
	valley.rim.light_color = Color("ffe4bc")
	valley.rim.light_energy = .495
