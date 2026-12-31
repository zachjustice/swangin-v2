extends Node3D

const Climber := preload("res://scripts/climber.gd")
const Explorer := preload("res://scripts/explorer.gd")
const LINE := preload("res://shaders/line.gdshader")
const GLINT := preload("res://shaders/glint.gdshader")
const SHOT := .105
const INTERVALS := 17
var actor: Climber
var rig: Explorer
var rope := MeshInstance3D.new()
var shadows: Array[Decal] = []
static var soft: GradientTexture2D
var spark: MeshInstance3D
var _time := 0.
var _last_anchor := Vector3.INF
var _windup := .0
var _priming := false
var _fade := 0.
var _probe := PhysicsRayQueryParameters3D.new()
var _spans: Array[MeshInstance3D] = []


static func glint(parent: Node3D, size: float) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = GLINT
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = size
	node.set_instance_shader_parameter("radius",size)
	parent.add_child(node)
	return node


func setup(subject: Climber, puppet: Explorer):
	actor = subject
	rig = puppet
	process_physics_priority = 18
	var cable := CylinderMesh.new()
	cable.radial_segments = 9
	cable.rings = INTERVALS-1
	var local := actor.name==&"Player"
	cable.top_radius = .021 if local else .016
	cable.bottom_radius = .025 if local else .019
	cable.height = 1.
	rope.mesh = cable
	var braid := ShaderMaterial.new()
	braid.shader = LINE
	rope.material_override = braid
	rope.set_instance_shader_parameter("local_hero",local)
	rope.extra_cull_margin = 1.
	add_child(rope)
	rope.hide()
	rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not soft:
		soft = GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(.5,.5)
		soft.fill_to = Vector2(.99,.5)
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.,.33,.69,1.])
		ramp.colors = PackedColorArray([Color(.041,.007,.002,.96),Color(.05,.007,.001,.82),Color(.07,.016,.003,.32),Color(.08,.02,.005,0.)])
		soft.gradient = ramp
	for i in 3:
		var mark := Decal.new()
		mark.texture_albedo = soft
		mark.cull_mask = 1
		mark.size = Vector3(1.29,.8,.87) if i==0 else Vector3(.45,.55,.54)
		mark.distance_fade_enabled = true
		mark.distance_fade_begin = 12.
		mark.distance_fade_length = 4.
		shadows.append(mark)
		add_child(mark)
	_probe.collision_mask = 1
	spark = glint(self,1.)
	spark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	spark.hide()
	if local and DisplayServer.get_name()!="headless":
		_prime()


func _prime():
	_priming = true
	rope.position = actor.chest()
	rope.set_instance_shader_parameter("spool",1.)
	rope.set_instance_shader_parameter("slack",.0)
	rope.set_instance_shader_parameter("occlusion",1.)
	rope.show()
	spark.position = rope.position
	spark.set_instance_shader_parameter("flare",.0)
	spark.show()
	await RenderingServer.frame_post_draw
	_priming = false
	rope.set_instance_shader_parameter("occlusion",_fade)
	rope.hide()
	spark.hide()


func obscure(amount: float):
	_fade = amount
	rig.armed.gear.obscure(amount)
	rope.set_instance_shader_parameter("occlusion",amount)


func _physics_process(dt: float):
	if _priming:
		return
	if actor.hooked:
		var current_anchor := actor.current_anchor()
		if current_anchor!=_last_anchor:
			_time = 0.
			_windup = .0
			if _last_anchor==Vector3.INF and not rig.armed.enabled:
				var reach := (rig.hand-actor.chest()).dot(actor.chest().direction_to(actor.swing_pivot))
				_windup = 1.-smoothstep(-.05,.23,reach)
			_last_anchor = current_anchor
		_time += dt
	else:
		_last_anchor = Vector3.INF
		_time = 0.
	visible = actor.visible and rig.visible and not actor.dead and _fade < .999
	if not visible:
		return
	_contact()
	rope.visible = actor.hooked
	if not actor.hooked:
		for segment in _spans:
			segment.hide()
	spark.visible = actor.hooked and _time < SHOT+.18


func _fixed_spans(points: PackedVector3Array, distance: float) -> Vector3:
	while _spans.size()<points.size()-1:
		var span := MeshInstance3D.new()
		span.mesh = rope.mesh
		span.material_override = rope.material_override
		span.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		span.set_instance_shader_parameter("local_hero",true)
		add_child(span)
		_spans.append(span)
	var end := points[-1]
	for i in _spans.size():
		var span := _spans[i]
		span.visible = i<points.size()-1 and distance>.0001
		if not span.visible:
			continue
		var point := points[points.size()-2-i]
		var length := minf(distance,end.distance_to(point))
		var axis := end.direction_to(point)
		var frame := Basis(Quaternion(Vector3.UP,axis))
		span.transform = Transform3D(frame.scaled_local(Vector3(1,length,1)),end+axis*length*.5)
		span.set_instance_shader_parameter("spool",length)
		span.set_instance_shader_parameter("occlusion",_fade)
		end = point if length>=end.distance_to(point) else end+axis*length
		distance -= length
	return end


func _process(_dt: float):
	if _priming or not visible or not actor.hooked:
		return
	var hand := rig.armed.gear.outlet() if rig.armed.enabled else rig.interpolated_hand()
	var points := actor.bends.to_hand(actor,hand)
	var fixed := .0
	for i in range(1,points.size()):
		fixed += points[i-1].distance_to(points[i])
	var reach := hand.distance_to(points[-1])
	var travel := minf(1.,_time/SHOT)
	if travel<1. and _windup>.0:
		var min_travel := .15/maxf(.15,reach+fixed)
		travel = lerpf(travel,maxf(min_travel,travel*travel*travel),_windup)
	var paid := (reach+fixed)*travel
	var line := (points[-1]-hand).limit_length(paid)
	var extent := maxf(.001,line.length())
	var span := actor.swing_pivot.distance_to(actor.chest())*travel
	var sag := clampf((actor.rope_length-span)*.23,0.,1.5)*travel
	if actor.solo:
		sag = actor.bends.slack(hand,line,sag,INTERVALS)
	var axis := line/extent
	if axis.length_squared()<.99:
		axis = Vector3.UP
	rope.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis)).scaled_local(Vector3(1,extent,1)),hand+line*.5)
	rope.set_instance_shader_parameter("spool",extent)
	rope.set_instance_shader_parameter("slack",sag)
	rope.set_instance_shader_parameter("lift",1. if actor.in_window() else 0.)
	var tip := _fixed_spans(points,paid-reach)
	spark.position = tip if paid>reach else hand+line
	spark.set_instance_shader_parameter("flare",(1.-smoothstep(SHOT,SHOT+.18,_time))*(1.-_fade))
	spark.set_instance_shader_parameter("radius",.14+smoothstep(.04,.118,_time)*.68)


func _contact():
	if not actor.grounded:
		_probe.from = actor.position+Vector3.UP*.34
		_probe.to = actor.position+Vector3.DOWN*3.
		var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
		shadows[0].visible = not hit.is_empty() and hit.normal.y>.58
		if shadows[0].visible:
			var height := actor.position.y-float(hit.position.y)
			shadows[0].position = hit.position
			shadows[0].modulate.a = .48*(1.-smoothstep(0.,2.7,height))
		shadows[1].hide()
		shadows[2].hide()
		return
	shadows[0].visible = true
	shadows[0].position = actor.position
	shadows[0].modulate.a = .56
	for i in 2:
		var mark := shadows[i+1]
		var foot := rig.tips[1+i*2]+actor.basis.z*.119
		mark.visible = foot.y-actor.position.y<.32
		mark.position = Vector3(foot.x,actor.position.y,foot.z)
		mark.rotation.y = actor.rotation.y
		mark.modulate.a = 1.-smoothstep(.08,.32,foot.y-actor.position.y)
