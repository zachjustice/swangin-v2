extends Node3D

const Duel := preload("res://scripts/duel.gd")
const Audio := preload("res://scripts/combat_audio.gd")
const Brass := preload("res://scripts/combat_brass.gd")
const Marks := preload("res://scripts/combat_marks.gd")
const BURST := preload("res://shaders/combat_burst.gdshader")
const BEAM := preload("res://shaders/combat_beam.gdshader")
const TRACER := preload("res://shaders/combat_tracer.gdshader")
const FLASH_TIME := .049
const COUNT := 44
const LIFETIME := .42
enum Burst { FLASH, WOOD, METAL, BLOOD, SCORCH, CLASH, CUT }
var _round: Duel
var _audio := Audio.new()
var _shells := Brass.new()
var _marks := Marks.new()
var _beams: Array[MeshInstance3D] = []
var _tracers: Array[MeshInstance3D] = []
var _shot_targets := PackedVector3Array()
var _lights: Array[OmniLight3D] = []
var _clouds: Array[MeshInstance3D] = []
var _ages := PackedFloat32Array()
var _flashes: Array[MeshInstance3D] = []
var _next := 0
var _glow := [.0,.0,.0,.0]
var _heat := [.0,.0,.0,.0]
var _sizzle := [.0,.0,.0,.0]
var _last_mark := [-1,-1,-1,-1]


func _material(shader: Shader) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = shader
	return surface


func _effect(mesh: Mesh, surface: ShaderMaterial, margin: float) -> MeshInstance3D:
	var effect := MeshInstance3D.new()
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.mesh = mesh
	effect.material_override = surface
	effect.extra_cull_margin = margin
	effect.hide()
	add_child(effect)
	return effect


func setup(session: Duel):
	_round = session
	process_physics_priority = 23
	process_priority = 23
	add_child(_audio)
	add_child(_shells)
	add_child(_marks)
	_audio.setup(session)
	var cloud := _cloud_mesh()
	var material := _material(BURST)
	_ages.resize(COUNT)
	_flashes.resize(session.actors.size())
	for i in COUNT:
		_clouds.append(_effect(cloud,material,3.))
	var beam := _beam_mesh()
	var laser := _material(BEAM)
	var streak := QuadMesh.new()
	streak.orientation = PlaneMesh.FACE_Y
	streak.size = Vector2(.08,1.)
	streak.center_offset = Vector3.FORWARD*.5
	var glint := _material(TRACER)
	_shot_targets.resize(session.actors.size())
	_shot_targets.fill(Vector3.INF)
	for i in session.actors.size():
		var tracer := _effect(streak,glint,.1)
		tracer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_tracers.append(tracer)
		var line := _effect(beam,laser,Duel.MAX_RANGE+8.)
		line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_beams.append(line)
		var light := OmniLight3D.new()
		light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		light.omni_range = 2.51
		light.light_color = Color("ffab68")
		light.light_energy = .0
		light.hide()
		add_child(light)
		_lights.append(light)
	session.cue.connect(_cue)
	session.practice_reset.connect(reset)


func _cloud_mesh() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = 64721
	for i in 17:
		var path := Vector3(random.randfn(),random.randfn(),-absf(random.randfn())).normalized()
		var seed_color := Color(random.randf(),random.randf(),random.randf(),float(i)/16.)
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			builder.set_color(seed_color)
			builder.set_uv(corner)
			builder.add_vertex(path)
		for j in [0,1,2,2,3,0]:
			builder.add_index(4*i+j)
	return builder.commit()


func _beam_mesh() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in 3:
		for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			builder.set_uv2(Vector2(float(part!=0),float(part==2)))
			builder.set_uv(corner)
			builder.add_vertex(Vector3(corner.x-.5,corner.y-.5,.0))
		for j in [0,1,2,2,3,0]:
			builder.add_index(4*part+j)
	return builder.commit()


func _frame(direction: Vector3) -> Basis:
	if direction.is_zero_approx():
		return Basis.IDENTITY
	var normal := Vector3.RIGHT if absf(direction.normalized().y)>.998 else Vector3.UP
	return Basis.looking_at(direction,normal)


func _burst(at: Vector3, direction: Vector3, kind: Burst) -> MeshInstance3D:
	var effect := _clouds[_next]
	var frame := _frame(direction)*Basis(Vector3.FORWARD,2.39996*_next)
	effect.global_transform = Transform3D(frame,at)
	effect.reset_physics_interpolation()
	effect.set_instance_shader_parameter("kind",kind)
	effect.set_instance_shader_parameter("age",.0)
	effect.set_instance_shader_parameter("follow",Vector3.ZERO)
	effect.show()
	_ages[_next] = .0
	_next = (_next+1)%COUNT
	return effect


func _trace(i: int, muzzle: Vector3, lag: float):
	var tracer := _tracers[i]
	if not tracer.visible:
		var span := _shot_targets[i]-muzzle
		if not span.is_finite() or span.length_squared()<.0001:
			_shot_targets[i] = Vector3.INF
			return
		var basis := _frame(span).scaled_local(Vector3(1.,1.,span.length()))
		tracer.global_transform = Transform3D(basis,muzzle)
		tracer.show()
	var progress := clampf(1.-(_glow[i]+lag)/FLASH_TIME,.0,1.)
	tracer.set_instance_shader_parameter("progress",progress)


func _cue(i: int, kind: String, at: Vector3, direction: Vector3):
	var actor := _round.actors[i] as Duel.Climber
	var kit := actor.kit
	if kind=="scorch":
		if _sizzle[i]<=.0:
			_audio.play(kind,at)
			_sizzle[i] = .24
		if _heat[i]>.0:
			return
		_heat[i] = .083
		if direction.is_zero_approx():
			direction = -kit.aim_dir
		_last_mark[i] = _marks.scorch(_last_mark[i],at,direction)
		_burst(at,direction,Burst.SCORCH)
		return
	_audio.play(kind,at)
	match kind:
		"rifle":
			_shells.eject(kit.ejection,_frame(direction),actor.velocity)
			if not kit.barrel_blocked:
				_flashes[i] = _burst(at,direction,Burst.FLASH)
				_glow[i] = FLASH_TIME
				_shot_targets[i] = kit.impact
		"head","flesh":
			_burst(at,direction,Burst.CUT if kit.hit_kind=="sword" else Burst.BLOOD)
		"guard":
			_burst(at,-direction,Burst.CLASH)
		"wood","metal":
			if direction.is_zero_approx():
				direction = -kit.aim_dir
			_burst(at,direction,Burst.WOOD if kind=="wood" else Burst.METAL)
			if kit.weapon==Duel.Arsenal.Weapon.RIFLE:
				_marks.place(kind,at,direction)


func _weapons(i: int,dt: float):
	if _glow[i]<=.0 and _shot_targets[i].is_finite():
		_tracers[i].hide()
		_shot_targets[i] = Vector3.INF
	var actor := _round.actors[i] as Duel.Climber
	var kit := actor.kit
	var light := _lights[i]
	var beam := _beams[i]
	var active := not actor.dead and _round.state==Duel.ACTIVE and kit.muzzle.is_finite()
	var spot := active and kit.beam and kit.contact and kit.impact.is_finite()
	if spot or (_glow[i]>.0 and active):
		light.global_position = kit.impact.lerp(kit.muzzle,.002) if spot else kit.muzzle
		light.omni_range = .63 if spot else 1.85
		light.light_color = Color("63edff") if spot else Color("ffac63")
		light.light_energy = .48 if spot else 1.95*smoothstep(.0,.042,_glow[i])
		if not light.visible:
			light.reset_physics_interpolation()
			light.show()
	else:
		light.hide()
	_glow[i] = maxf(.0,_glow[i]-dt)
	_heat[i] = maxf(.0,_heat[i]-dt)
	_sizzle[i] = maxf(.0,_sizzle[i]-dt)
	if not active or not kit.beam or not kit.impact.is_finite():
		_last_mark[i] = -1
		beam.hide()
		return
	var start := kit.impact if kit.barrel_blocked else kit.muzzle
	beam.global_position = start
	beam.set_instance_shader_parameter("span",kit.impact-start)
	beam.set_instance_shader_parameter("contact",float(kit.contact))
	beam.set_instance_shader_parameter("strength",.84 if i==0 else .71)
	if not beam.visible:
		beam.reset_physics_interpolation()
		beam.show()


func _physics_process(dt: float):
	if _round.state in [Duel.READY,Duel.WON]:
		if visible:
			reset()
			hide()
		return
	show()
	_audio.update(dt)
	_shells.advance(dt)
	_marks.advance(dt)
	for i in _beams.size():
		_weapons(i,dt)
	for i in COUNT:
		var effect := _clouds[i]
		if not effect.visible:
			continue
		if _ages[i]>LIFETIME:
			effect.hide()
			continue
		effect.set_instance_shader_parameter("age",_ages[i])
		_ages[i] += dt


func _process(_dt: float):
	if not visible:
		return
	var lag := (1.-Engine.get_physics_interpolation_fraction())*get_physics_process_delta_time()
	for i in _beams.size():
		if not _beams[i].visible and not _lights[i].visible and not _shot_targets[i].is_finite():
			continue
		var kit := _round._kit(i)
		var muzzle := kit.muzzle
		if i<_round.rigs.size():
			var rig = _round.rigs[i]
			if rig.armed.enabled and kit.weapon!=Duel.Arsenal.Weapon.SWORD:
				muzzle = rig.armed.gear.muzzle(kit.weapon)
		if _shot_targets[i].is_finite():
			_trace(i,muzzle,lag)
		if _beams[i].visible and not kit.barrel_blocked:
			_beams[i].global_position = muzzle
			_beams[i].set_instance_shader_parameter("span",kit.impact-muzzle)
		elif _lights[i].visible and kit.weapon==Duel.Arsenal.Weapon.RIFLE:
			_lights[i].global_position = muzzle
			var flash := _flashes[i]
			if flash:
				flash.set_instance_shader_parameter("follow",muzzle-flash.global_position)


func reset():
	for cloud in _clouds:
		cloud.hide()
	for tracer in _tracers:
		tracer.hide()
	for beam in _beams:
		beam.hide()
	for light in _lights:
		light.hide()
	_shot_targets.fill(Vector3.INF)
	_flashes.fill(null)
	_glow.fill(.0)
	_heat.fill(.0)
	_sizzle.fill(.0)
	_last_mark.fill(-1)
	_shells.reset()
	_marks.reset()
	_audio.reset()


func stop_all():
	set_physics_process(false)
	set_process(false)
	reset()
	_audio.stop_all()
