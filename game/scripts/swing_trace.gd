extends MeshInstance3D
## One continuous, depth-tested ribbon along the player's current flight.
## The shader faces the ribbon and its contact mark toward the active camera.

const SwingPath := preload("res://scripts/swing_path.gd")
const Duel := preload("res://scripts/duel.gd")
var segment_count := 0
var hit_normal := Vector3.ZERO
var blocked := false
var _ink := ShaderMaterial.new()
var _priming := false


func _init():
	hide()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ink.shader = preload("res://shaders/swing_trace.gdshader")
	material_override = _ink
	# Each pair of edges is shared with the next strip. Half steps round
	# the bends and the final quad carries the landing ring or impact X.
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spans := 2*(SwingPath.MAX_STEPS+1)
	for i in spans+1:
		for side in [-1,1]:
			strip.add_vertex(Vector3(i*.5,side,0))
		if i<spans:
			for index in [0,1,2,2,1,3]:
				strip.add_index(i*2+index)
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2.ONE]:
		strip.add_vertex(Vector3(corner.x,corner.y,1))
	for index in [0,1,2,2,1,3]:
		strip.add_index((spans+1)*2+index)
	mesh = strip.commit()


func prime(at: Vector3):
	# Draw a zero-length strip behind the opening fade, alongside the
	# tether. This keeps shader compilation out of the first swing.
	_priming = true
	custom_aabb = AABB(at,Vector3.ZERO).grow(1.)
	show()
	await RenderingServer.frame_post_draw
	_priming = false
	if segment_count==0:
		hide()


func update_path(run: Duel):
	segment_count = 0
	hit_normal = Vector3.ZERO
	blocked = false
	var hero := run.player as Duel.Climber
	if run.state!=Duel.ACTIVE or run.intro>.0 or not hero.tuning.current_path:
		visible = _priming
		return
	var flight := SwingPath.predict(hero,run.reel_input,run._climb_to,run.held_movement())
	var points := flight.points
	if points.size()<2:
		hide()
		return
	segment_count = points.size()-1
	hit_normal = flight.normal
	blocked = hit_normal!=Vector3.ZERO and hit_normal.y<cos(hero.floor_max_angle)
	# The mesh itself contains sample indices. Cull against the actual curve.
	var bounds := AABB(points[0],Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	custom_aabb = bounds.grow(1.)
	points.resize(SwingPath.MAX_STEPS+1)
	_ink.set_shader_parameter("path",points)
	_ink.set_shader_parameter("segments",segment_count)
	_ink.set_shader_parameter("blocked",blocked)
	_ink.set_shader_parameter("contact",hit_normal!=Vector3.ZERO)
	# Keep the nearest part equally bright with a shorter look-ahead.
	_ink.set_shader_parameter("fade_steps",maxf(flight.steps,1.5/SwingPath.INTERVAL))
	show()
