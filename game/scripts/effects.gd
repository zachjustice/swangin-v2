extends Node3D

const INK := Color("#172344")
const SUN := Color("#ffca32")
const FLIGHT := 1.0 / 13.0
const FLASH := 0.23
var dust := CPUParticles3D.new()
var last_y := 0.0
var actor
var rig
var camera: Camera3D
var rope := MeshInstance3D.new()
var pin := MeshInstance3D.new()
var shield := MeshInstance3D.new()
var streak := MeshInstance3D.new()
var history: Array = []
var hook_time := 0.0


func simple_mesh(node, shape, tint: Color):
	add_child(node)
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	node.material_override = mat


func setup(subject, puppet, view):
	actor = subject
	rig = puppet
	camera = view
	simple_mesh(rope, ImmediateMesh.new(), Color.WHITE)
	rope.material_override.vertex_color_use_as_albedo = true
	rope.material_override.vertex_color_is_srgb = true
	rope.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ball := SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.28
	simple_mesh(pin, ball, SUN)
	simple_mesh(streak, ImmediateMesh.new(), Color.WHITE)
	streak.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material_override.vertex_color_use_as_albedo = true
	streak.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	simple_mesh(shield, SphereMesh.new(), Color.WHITE)
	shield.scale = Vector3(1.88, 2.25, 1.88)
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment(){
	float rim=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.5);
	ALBEDO=mix(vec3(0.10,0.89,1.0),vec3(1.0),rim);
	ALPHA=0.025+rim*0.86;
}
"""
	shield.material_override = skin
	_prepare_dust()
	pin.hide()
	rope.hide()
	shield.hide()


func _prepare_dust():
	# Reuse a small ring of shrinking puffs for successive landings.
	add_child(dust)
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 11
	dust.lifetime = 0.33
	dust.explosiveness = 1.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 0.40
	dust.emission_ring_inner_radius = 0.27
	dust.emission_ring_height = 0.04
	dust.direction = Vector3.UP
	dust.spread = 12
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.2
	dust.gravity = Vector3.DOWN * 2.4
	dust.radial_accel_min = 7
	dust.radial_accel_max = 13
	dust.scale_amount_min = 0.55
	dust.scale_amount_max = 1.05
	dust.scale_amount_curve = Curve.new()
	dust.scale_amount_curve.add_point(Vector2(0, 0.6))
	dust.scale_amount_curve.add_point(Vector2(0.22, 1))
	dust.scale_amount_curve.add_point(Vector2(1, 0))
	var puff := SphereMesh.new()
	puff.radius = 0.2
	puff.height = 0.24
	puff.radial_segments = 10
	puff.rings = 5
	puff.material = StandardMaterial3D.new()
	puff.material.albedo_color = Color("#f6faff")
	dust.mesh = puff
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(dt):
	if rig.tips.is_empty():
		return
	var speed: float = actor.velocity.length()
	if actor.grounded and not actor.dead and last_y < -4.0:
		dust.global_position = actor.global_position + Vector3.UP * 0.055
		dust.restart()
		dust.emitting = true
	last_y = actor.velocity.y if not actor.dead else 0.0
	if not history.is_empty() and history[0][0].distance_to(rig.tips[0]) > 4:
		history.clear()
	if speed >= 10.0 and not actor.dead:
		history.push_front(rig.tips.duplicate())
	if history.size() > 15 or (speed < 10.0 or actor.dead) and not history.is_empty():
		history.pop_back()
	shield.visible = actor.protection > 0 and not actor.dead
	shield.position = actor.global_position + Vector3.UP * 0.95
	shield.transparency = 1.0 - clampf(actor.protection * 4, 0, 1)
	if actor.hooked:
		hook_time += dt
	else:
		hook_time = 0


func _process(_dt):
	pin.visible = actor.hooked
	rope.visible = actor.hooked
	if actor.hooked:
		_draw_cable()
	var mesh: ImmediateMesh = streak.mesh
	mesh.clear_surfaces()
	if history.size() < 2:
		return
	for idx in 4:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in history.size():
			var p: Vector3 = history[i][idx]
			var next: Vector3 = history[mini(i + 1, history.size() - 1)][idx]
			var fade := 1 - float(i) / (history.size() - 1)
			var edge := (next - p).cross(camera.global_basis.z).normalized() * 0.045 * fade
			var tint := Color.WHITE.lerp(actor.tint, 1 - fade)
			tint.a = fade * 0.84
			mesh.surface_set_color(tint)
			mesh.surface_add_vertex(p - edge)
			mesh.surface_add_vertex(p + edge)
		mesh.surface_end()


func _draw_cable():
	var hand: Vector3 = rig.hand
	pin.position = hand.lerp(actor.anchor, minf(hook_time / FLIGHT, 1))
	var slack := maxf(0.0, actor.rope_length - hand.distance_to(actor.anchor))
	var sag := Vector3.DOWN * minf(slack * 0.32, 2.2)
	var line: ImmediateMesh = rope.mesh
	line.clear_surfaces()
	var view := camera.global_basis.z
	var eye := camera.global_position
	# A depth-dependent ink edge keeps the cable readable even across the arena.
	var weight := 1.0 if actor.name == &"Player" else 0.64
	for layer in 2:
		line.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in 25:
			var t := j / 24.0
			var p := hand.lerp(pin.position, t) + sag * sin(PI * t)
			var tangent := pin.position - hand + sag * PI * cos(PI * t)
			var edge := tangent.cross(eye - p).normalized()
			if edge.is_zero_approx():
				edge = camera.global_basis.x
			var depth := (eye - p).dot(view)
			var width := clampf(0.023 + depth * 0.0036, 0.012, 0.15) * weight
			if layer == 1:
				width *= 0.57
				p += view * 0.006
			line.surface_set_color(INK if layer == 0 else (Color.WHITE if j % 6 == 0 else SUN))
			line.surface_add_vertex(p - edge * width)
			line.surface_add_vertex(p + edge * width)
		line.surface_end()
	var progress := (hook_time - FLIGHT) / FLASH
	if progress >= 0 and progress < 1:
		_spark(line, progress, weight)


func _spark(line: ImmediateMesh, t: float, weight: float):
	# The pin touches down in a quick burst of gold and vanilla diamonds.
	var basis := camera.global_basis
	var center := pin.position + basis.z * 0.20
	var size := clampf(camera.global_position.distance_to(center) * 0.05, 0.42, 1.55) * weight
	line.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8:
		var ray := basis.x.rotated(basis.z, j * PI / 4 + 0.2)
		var middle := center + ray * (size * (0.45 + 0.7 * t))
		var tip := ray * size * (1 - t) * (0.44 if j % 2 == 0 else 0.26)
		var side := tip.cross(basis.z) * 0.30
		for direction in [-1, 1]:
			line.surface_set_color(SUN if direction == 1 else Color.WHITE)
			line.surface_add_vertex(middle + direction * tip)
			line.surface_add_vertex(middle + side)
			line.surface_add_vertex(middle - side)
	line.surface_end()


static var paper_shader: Shader


static func confetti(parent, at: Vector3, color: Color):
	# A normal non-billboard particle ignores its angular velocity. Use its
	# per-particle rotation for roll, and a second axis for flutter.
	if not paper_shader:
		paper_shader = Shader.new()
		paper_shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 hue : source_color;
mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}
void vertex() {
	VERTEX *= smoothstep(0.15, 1.6, -MODELVIEW_MATRIX[3].z);
	float roll = INSTANCE_CUSTOM.x;
	VERTEX.xy = spin(roll) * VERTEX.xy;
	VERTEX.yz = spin(roll * 0.72 + INSTANCE_CUSTOM.y * 6.28) * VERTEX.yz;
}
void fragment() {
	ALBEDO = hue.rgb;
}
"""

	for hue in [color, SUN, Color("#2de7de"), Color.WHITE, Color("#ff477c")]:
		var spray := CPUParticles3D.new()
		spray.emitting = false
		spray.amount = 21
		spray.one_shot = true
		spray.explosiveness = 1.0
		spray.lifetime = 1.45
		spray.randomness = 0.36
		spray.direction = Vector3.UP
		spray.spread = 112
		spray.initial_velocity_min = 3.0
		spray.initial_velocity_max = 11.0
		spray.gravity = Vector3.DOWN * 14
		spray.angle_min = -180
		spray.angle_max = 180
		spray.angular_velocity_min = -600
		spray.angular_velocity_max = 600
		spray.damping_min = 2
		spray.damping_max = 5
		var paper := BoxMesh.new()
		paper.size = Vector3(0.095, 0.19, 0.018)
		var mat := ShaderMaterial.new()
		mat.shader = paper_shader
		mat.set_shader_parameter("hue", hue)
		paper.material = mat
		spray.mesh = paper
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(spray)
		spray.global_position = at
		spray.finished.connect(spray.queue_free)
		spray.emitting = true
