extends MeshInstance3D

const SwingPath := preload("res://scripts/swing_path.gd")
const Duel := preload("res://scripts/duel.gd")
const MARK_SPACING := 4.
const MARK_SLOTS := 32
var segment_count := 0
var returning := false
var turn_distance := .0
var hit_normal := Vector3.ZERO
var blocked := false
var release_marker: MeshInstance3D
var rope: MeshInstance3D
var _clearance := .0
var _ink := ShaderMaterial.new()
var _priming := false


func _init():
	hide()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ink.shader = preload("res://shaders/swing_trace.gdshader")
	material_override = _ink
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spans := 2*(SwingPath.MAX_STEPS+1)
	for i in spans+1:
		for side in [-1,1]:
			strip.add_vertex(Vector3(i*.5,side,0))
		if i<spans:
			for index in [0,1,2,2,1,3]:
				strip.add_index(i*2+index)
	for i in MARK_SLOTS+1:
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2.ONE]:
			strip.add_vertex(Vector3(corner.x,corner.y,i+1))
		for index in [0,1,2,2,1,3]:
			strip.add_index((spans+1)*2+4*i+index)
	mesh = strip.commit()
	if "--release-preview" in OS.get_cmdline_user_args():
		release_marker = MeshInstance3D.new()
		release_marker.mesh = QuadMesh.new()
		release_marker.cast_shadow = cast_shadow
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://shaders/release_marker.gdshader")
		release_marker.material_override = ink
		release_marker.hide()
		add_child(release_marker)


func _ready():
	process_priority = 1
	set_process(release_marker!=null and rope!=null)
	visibility_changed.connect(_clear_hidden_turn)


func dim_under(center := Vector2.ZERO, size := Vector2.ZERO):
	_ink.set_shader_parameter("label",Vector4(center.x,center.y,size.x*.5,size.y*.5))


func _clear_hidden_turn():
	if not is_visible_in_tree():
		_rope_turn()


func _rope_turn(tip := Vector4.ZERO, leg := Vector3.ZERO):
	if rope:
		rope.set_instance_shader_parameter(&"turn_tip",tip)
		rope.set_instance_shader_parameter(&"turn_leg",leg)


func _process(_dt: float):
	if _clearance<=.0 or not visible:
		return
	var camera := get_viewport().get_camera_3d()
	var half := rope.global_basis.y*.5
	var palm := rope.global_position-half
	var tip := rope.global_position+half
	if not rope.is_visible_in_tree() or camera.is_position_behind(palm) or camera.is_position_behind(tip):
		release_marker.show()
		return
	var center := camera.unproject_position(release_marker.global_position)
	var closest := Geometry2D.get_closest_point_to_segment(center,
			camera.unproject_position(palm),camera.unproject_position(tip))
	release_marker.visible = center.distance_to(closest)>=_clearance


func prime(at: Vector3):
	_priming = true
	custom_aabb = AABB(at,Vector3.ZERO).grow(1.)
	if release_marker:
		release_marker.global_position = at
		release_marker.show()
	show()
	await RenderingServer.frame_post_draw
	_priming = false
	if segment_count==0:
		if release_marker:
			release_marker.hide()
		hide()


func update_path(run: Duel):
	_clearance = .0
	segment_count = 0
	var was_returning := returning
	returning = false
	turn_distance = .0
	hit_normal = Vector3.ZERO
	blocked = false
	var hero := run.player as Duel.Climber
	if run.state!=Duel.ACTIVE or run.intro>.0 or not hero.tuning.current_path:
		if release_marker:
			release_marker.visible = _priming and run.state==Duel.READY
		visible = _priming
		return
	var flight := SwingPath.predict(hero,run.reel_input,run._climb_to,run.held_movement(),run._chase)
	var points := flight.points
	if points.size()<2:
		if release_marker:
			release_marker.hide()
		hide()
		return
	var turn := flight.first_return() if hero.hooked else 0
	returning = turn>0
	segment_count = turn if returning else points.size()-1
	hit_normal = Vector3.ZERO if returning else flight.normal
	blocked = hit_normal!=Vector3.ZERO and hit_normal.y<cos(hero.floor_max_angle) and not flight.climbable
	if release_marker:
		release_marker.visible = hero.hooked and _preview(run,flight)
	var bounds := AABB(points[0],Vector3.ZERO)
	var marks := PackedFloat32Array()
	var distance := .0
	for i in range(1,segment_count+1):
		bounds = bounds.expand(points[i])
		var length := points[i-1].distance_to(points[i])
		var target := MARK_SPACING*(marks.size()+1)
		if distance+length>=target:
			marks.append(i-.5+(target-distance)/length)
		distance += length
	if returning:
		turn_distance = distance
		var tip := points[segment_count]
		var radius := smoothstep(.4,1.1,points[0].distance_to(tip))
		_rope_turn(Vector4(tip.x,tip.y,tip.z,radius),tip-points[maxi(segment_count-4,0)])
	elif was_returning:
		_rope_turn()
	marks.resize(MARK_SLOTS)
	_ink.set_shader_parameter("marks",marks)
	_ink.set_shader_parameter("solo",run._grove.solo)
	_ink.set_shader_parameter("returning",returning)
	custom_aabb = bounds.grow(1.)
	points.resize(SwingPath.MAX_STEPS+1)
	_ink.set_shader_parameter("path",points)
	_ink.set_shader_parameter("segments",segment_count)
	_ink.set_shader_parameter("blocked",blocked)
	_ink.set_shader_parameter("climbable",flight.climbable and not returning)
	var contact := hit_normal!=Vector3.ZERO
	if contact and run._grove.solo and run.recast_target_anchor.is_finite():
		var camera := run._camera
		var tip := points[segment_count]
		if camera.is_position_in_frustum(tip) and camera.is_position_in_frustum(run.recast_target_anchor):
			var gap := camera.unproject_position(run.recast_target_anchor).distance_to(camera.unproject_position(tip))
			contact = gap>22.+camera.get_viewport().get_visible_rect().size.y*.028
	_ink.set_shader_parameter("contact",contact)
	_ink.set_shader_parameter("fade_steps",maxf(flight.steps,1.5/SwingPath.INTERVAL))
	show()


func _preview(run: Duel, held: SwingPath.Forecast) -> bool:
	var hero := run.player as Duel.Climber
	var steer := run.held_movement()
	var path := SwingPath.release(hero,steer,run._chase)
	if not path.contact_tick:
		return false
	var at := path.points[-1]
	var impact := path.normal.y<cos(hero.floor_max_angle) and not path.climbable
	var radius := .023 if impact else .017
	if not _clear_mark(run,held,at,radius):
		return false
	_clearance = run.get_viewport().get_visible_rect().size.y*(.028 if impact else .014)
	release_marker.global_position = at
	release_marker.material_override.set_shader_parameter("radius",radius)
	release_marker.material_override.set_shader_parameter("blocked",impact)
	return true


func _clear_mark(run: Duel, held: SwingPath.Forecast, at: Vector3, fraction: float) -> bool:
	var camera := run._camera
	if not camera.is_position_in_frustum(at) or run._view_ray(camera.global_position,at):
		return false
	var box := camera.get_viewport().get_visible_rect()
	var radius := box.size.y*fraction
	var pixel := camera.unproject_position(at)
	var center := box.get_center()
	if not box.grow_individual(0,-76,0,-80).grow(-radius).has_point(pixel):
		return false
	if pixel.distance_to(center)<radius+17. or pixel.distance_to(center+Vector2(0,27))<radius+20.:
		return false
	if run.target_anchor_available() and (run.target_anchor_index>=0 or run.recovery_target_ready()):
		var aim := run.target_anchor
		if camera.is_position_in_frustum(aim) and pixel.distance_to(camera.unproject_position(aim))<radius+18.:
			return false
	var tip := held.points[segment_count]
	if (held.contact_tick or returning) and camera.is_position_in_frustum(tip):
		var extent := .042 if returning else .023
		if pixel.distance_to(camera.unproject_position(tip))<radius+box.size.y*extent:
			return false
	var gap := radius+box.size.y*.004
	var last := Vector2.INF
	for i in segment_count+1:
		var point := held.points[i]
		if camera.is_position_behind(point):
			last = Vector2.INF
			continue
		var sample := camera.unproject_position(point)
		if last.is_finite() and pixel.distance_to(Geometry2D.get_closest_point_to_segment(pixel,last,sample))<gap:
			return false
		last = sample
	for i in range(1,run.actors.size()):
		var other := run.actors[i].chest()
		if not run.actors[i].visible or run.actors[i].dead or camera.is_position_behind(other):
			continue
		var chest := camera.unproject_position(other)
		var span := chest.distance_to(camera.unproject_position(other+camera.global_basis.x))
		var offset := (pixel-chest).abs()
		offset.y = maxf(.0,offset.y-span*.5)
		if offset.length()<radius+span*.6 and (run.clear_view[i] or not run._view_ray(camera.global_position,other)):
			return false
	return true
