extends Node3D

const Duel := preload("res://scripts/duel.gd")
const Audio := preload("res://scripts/combat_audio.gd")
const Brass := preload("res://scripts/combat_brass.gd")
const Marks := preload("res://scripts/combat_marks.gd")
const BURST := preload("res://shaders/combat_burst.gdshader")
const BEAM := preload("res://shaders/combat_beam.gdshader")
const COUNT := 44
const LIFETIME := .42
enum Burst { FLASH, WOOD, METAL, BLOOD, SCORCH }
var _round: Duel
var _audio := Audio.new()
var _shells := Brass.new()
var _marks := Marks.new()
var _beams: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _clouds: Array[MeshInstance3D] = []
var _ages := PackedFloat32Array()
var _following := PackedInt32Array()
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


func setup(session: Duel, _rigs: Array):
	_round = session
	process_physics_priority = 23
	add_child(_audio)
	add_child(_shells)
	add_child(_marks)
	_audio.setup(session)
	var cloud := _cloud_mesh()
	var material := _material(BURST)
	_ages.resize(COUNT)
	_following.resize(COUNT)
	for i in COUNT:
		_clouds.append(_effect(cloud,material,3.))
	var beam := _beam_mesh()
	var laser := _material(BEAM)
	for i in session.actors.size():
		_beams.append(_effect(beam,laser,Duel.MAX_RANGE+8.))
		var light := OmniLight3D.new()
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


func _burst(at: Vector3, direction: Vector3, kind: Burst, follow := -1):
	var effect := _clouds[_next]
	var frame := _frame(direction)*Basis(Vector3.FORWARD,2.39996*_next)
	effect.global_transform = Transform3D(frame,at)
	effect.reset_physics_interpolation()
	effect.set_instance_shader_parameter("kind",kind)
	effect.set_instance_shader_parameter("age",.0)
	effect.set_instance_shader_parameter("follow",Vector3.ZERO)
	effect.show()
	_ages[_next] = .0
	_following[_next] = follow
	_next = (_next+1)%COUNT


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
				_burst(at,direction,Burst.FLASH,i)
				_glow[i] = .049
		"head","flesh":
			_burst(at,direction,Burst.BLOOD)
		"guard":
			_burst(at,-direction,Burst.METAL)
		"wood","metal":
			if direction.is_zero_approx():
				direction = -kit.aim_dir
			_burst(at,direction,Burst.WOOD if kind=="wood" else Burst.METAL)
			if kit.weapon==Duel.Arsenal.Weapon.RIFLE:
				_marks.place(kind,at,direction)


func _weapons(i: int,dt: float):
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
		var owner_index := _following[i]
		if owner_index>=0 and _ages[i]<.05:
			var shooter := _round.actors[owner_index] as Duel.Climber
			if shooter.kit.muzzle.is_finite():
				effect.set_instance_shader_parameter("follow",shooter.kit.muzzle-effect.global_position)
		effect.set_instance_shader_parameter("age",_ages[i])
		_ages[i] += dt


func reset():
	for cloud in _clouds:
		cloud.hide()
	for beam in _beams:
		beam.hide()
	for light in _lights:
		light.hide()
	_glow.fill(.0)
	_heat.fill(.0)
	_sizzle.fill(.0)
	_last_mark.fill(-1)
	_shells.reset()
	_marks.reset()
	_audio.reset()


func stop_all():
	set_physics_process(false)
	reset()
	_audio.stop_all()
