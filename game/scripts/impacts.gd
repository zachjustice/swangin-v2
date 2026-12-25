extends Node3D
## Batch sparks, dust and both wrist trails. Sample after posing the rig, even on blocked strikes.

const Duel := preload("res://scripts/duel.gd")
const Explorer := preload("res://scripts/explorer.gd")
const FLASH := preload("res://shaders/impact.gdshader")
const WAKE := preload("res://shaders/wake.gdshader")
const POOL := 13
const COUNT := 44
const FADE := .66
var _session: Duel
var _rigs: Array[Explorer]
var _bursts: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _sweeps: Array[MeshInstance3D] = []
var _footage: Array[PackedVector3Array] = []
var _floor := [true,true,true,true]
var _last := [0.,0.,0.,0.]
var _hit := OmniLight3D.new()
var _index := 0


func setup(session: Duel, puppets: Array[Explorer]):
	process_physics_priority = 24
	_session = session
	_rigs = puppets
	var material := ShaderMaterial.new()
	material.shader = FLASH
	var ash := FastNoiseLite.new()
	ash.seed = 721
	ash.frequency = .082
	ash.fractal_octaves = 4
	var flecks := ash.get_seamless_image(128,128)
	flecks.generate_mipmaps()
	material.set_shader_parameter("flecks",ImageTexture.create_from_image(flecks))
	var mesh := _seeds()
	for i in POOL:
		var star := MeshInstance3D.new()
		star.mesh = mesh
		star.material_override = material
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.extra_cull_margin = 4.
		star.visible = i==0
		star.set_instance_shader_parameter("age",2.)
		star.set_instance_shader_parameter("turn", Vector2.from_angle(i*2.39996))
		add_child(star)
		_bursts.append(star)
		_ages.append(2.)
	var ribbon := _ribbon()
	for i in 4:
		var trail := MeshInstance3D.new()
		add_child(trail)
		trail.mesh = ribbon
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.extra_cull_margin = 12.
		trail.visible = i==0
		_sweeps.append(trail)
		var history := PackedVector3Array()
		history.resize(32)
		history.fill(session.player.chest())
		_footage.append(history)
		var fabric := ShaderMaterial.new()
		fabric.shader = WAKE
		fabric.set_shader_parameter("path",history)
		trail.material_override = fabric
	_hit.light_energy = .0
	_hit.light_color = Color("ffca84")
	_hit.omni_range = 3.3
	_hit.omni_attenuation = .78
	add_child(_hit)
	session.scored.connect(_hit_by)
	session.bounced.connect(func(at): _throw(at,Vector3.UP*.54,.61))
	session.dashed.connect(_dash)


func _seeds() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = 8191
	for i in COUNT:
		var d := Vector3(random.randfn(),random.randfn(),random.randfn()).normalized()
		var seeds := Color(random.randf(),random.randf(),random.randf(),random.randf())
		for p in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			builder.set_color(seeds)
			builder.set_uv(p)
			builder.add_vertex(d)
		for j in [0,2,1,0,3,2]:
			builder.add_index(i*4+j)
	return builder.commit()


func _ribbon() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		# Sample the quadratic trail every half tick to smooth changes in arm direction.
		for k in 31:
			for edge in 2:
				builder.set_uv(Vector2(edge,k/30.))
				builder.add_vertex(Vector3(side,k*.5,edge))
			if k==30:
				break
			for j in [0,1,2,2,1,3]:
				builder.add_index(side*62+2*k+j)
	return builder.commit()


func _hit_by(w: int,v: int,at: Vector3):
	if w<0:
		return
	at = at.lerp(_session.actors[w].chest(),.5)
	var drive := _session.actors[v].velocity.normalized()
	_throw(at,drive,1.)
	_hit.position = at
	_hit.reset_physics_interpolation()
	_hit.light_energy = 5.4


func _throw(at: Vector3,impulse: Vector3,force: float,dust := false):
	var star := _bursts[_index]
	star.position = at
	star.reset_physics_interpolation()
	star.set_instance_shader_parameter("impulse",impulse)
	star.set_instance_shader_parameter("age",.0)
	star.set_instance_shader_parameter("force",force)
	star.set_instance_shader_parameter("dust",float(dust))
	star.show()
	_ages[_index] = .0
	_index = (_index+1)%POOL


func _dash(i: int):
	var p := _session.actors[i]
	if p.grounded:
		_throw(p.position+Vector3.UP*.035,Vector3.UP,.76,true)
	_sweeps[i].transform = _rigs[i].global_transform
	_sweeps[i].reset_physics_interpolation()
	for j in 2:
		for k in 16:
			_footage[i][j*16+k] = _rigs[i].tips[j*2]


func _sweep(i: int,dt: float):
	var p := _session.actors[i]
	var trail := _sweeps[i]
	var active := p.dash_cooldown>p.DASH_PERIOD-.43 and not p.dead
	trail.visible = active and _rigs[i].visible
	if not active:
		return
	var path := _footage[i]
	for j in 2:
		var root := j*16
		for k in range(15,0,-1):
			path[k+root] = path[k+root-1]
		path[root] = _rigs[i].tips[2*j]
	var puppet := _rigs[i]
	trail.transform = puppet.global_transform
	var fabric := trail.material_override as ShaderMaterial
	var amount := smoothstep(p.DASH_PERIOD-.43,p.DASH_PERIOD-.11,p.dash_cooldown)
	fabric.set_shader_parameter("reach",minf((p.DASH_PERIOD-p.dash_cooldown+dt)*4.,1.))
	fabric.set_shader_parameter("gain",amount*(1. if i==0 else .67))
	fabric.set_shader_parameter("fingers",PackedVector3Array([puppet.to_local(path[0]),puppet.to_local(path[16])]))
	fabric.set_shader_parameter("path",path)


func reset():
	for i in _bursts.size():
		_bursts[i].hide()
		_ages[i] = 2.
	for i in _sweeps:
		i.hide()
	_hit.light_energy = .0


func _physics_process(dt: float):
	if _session.state in [Duel.READY,Duel.WON]:
		return
	_hit.light_energy = move_toward(_hit.light_energy,.0,dt*34.)
	for i in _bursts.size():
		if not _bursts[i].visible:
			continue
		_ages[i] += dt
		if _ages[i]>FADE:
			_bursts[i].hide()
		else:
			_bursts[i].set_instance_shader_parameter("age",_ages[i])
	for i in 4:
		_sweep(i,dt)
		var p := _session.actors[i]
		if p.grounded and not _floor[i] and not p.dead and _last[i] < -5.:
			_throw(p.position+Vector3.UP*.045,Vector3.UP,.54,true)
		_floor[i] = p.grounded
		_last[i] = p.velocity.y
