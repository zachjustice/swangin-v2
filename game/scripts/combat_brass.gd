extends Node3D

const COUNT := 36
const SIDES := 10
const PROFILE := [
	Vector2(.0,-.024),Vector2(.007,-.024),Vector2(.007,-.022),Vector2(.0057,-.0215),
	Vector2(.0057,-.019),Vector2(.007,-.0185),Vector2(.0066,.012),Vector2(.0044,.017),
	Vector2(.0044,.022),Vector2(.0035,.022),Vector2(.0035,.016),Vector2(.0,.016)
]
var _cases: Array[MeshInstance3D] = []
var _velocity := PackedVector3Array()
var _spin := PackedVector3Array()
var _life := PackedFloat32Array()
var _query := PhysicsRayQueryParameters3D.new()
var _next := 0
var _random := RandomNumberGenerator.new()


func _mesh() -> ArrayMesh:
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.metallic = .77
	metal.roughness = .27
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	shell.set_material(metal)
	for j in PROFILE.size()-1:
		var width: Vector2 = PROFILE[j+1]-PROFILE[j]
		var tint := Color("d6953b").lerp(Color("f6c66a"),float(j%3)*.37)
		if j>=9 or j==3:
			tint = Color("542e0c")
		for i in SIDES:
			for corner in [0,2,1,1,2,3]:
				var point: Vector2 = PROFILE[j+(corner>>1)]
				var side := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+corner%2)/SIDES)
				shell.set_normal((side*width.y-Vector3.UP*width.x).normalized())
				shell.set_color(tint)
				shell.add_vertex((side*point.x+Vector3.UP*point.y)*1.16)
	return shell.commit()


func _ready():
	_random.seed = 19412
	_query.collision_mask = 1
	var mesh := _mesh()
	_velocity.resize(COUNT)
	_spin.resize(COUNT)
	_life.resize(COUNT)
	for i in COUNT:
		var casing := MeshInstance3D.new()
		casing.mesh = mesh
		casing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		casing.visibility_range_end = 23.
		casing.hide()
		add_child(casing)
		_cases.append(casing)


func eject(at: Vector3, frame: Basis, carry: Vector3):
	var shell := _cases[_next]
	shell.global_transform = Transform3D(frame.rotated(frame.x,-PI*.5),at)
	shell.show()
	shell.reset_physics_interpolation()
	var speed := _random.randf_range(2.78,4.22)
	var lift := _random.randf_range(1.37,2.89)
	_velocity[_next] = carry+frame*Vector3(speed,lift,_random.randf_range(.35,1.07))
	_spin[_next] = frame*Vector3(_random.randf_range(-23.,14.),23.,12.)
	_life[_next] = .87
	_next = (_next+1)%COUNT


func advance(dt: float):
	var space := get_world_3d().direct_space_state
	for i in COUNT:
		if _life[i]<=.0:
			continue
		var shell := _cases[i]
		_life[i] -= dt
		if _life[i]<=.0:
			shell.hide()
			continue
		_velocity[i].y -= 21.*dt
		_query.from = shell.global_position
		_query.to = _query.from+_velocity[i]*dt
		var contact := space.intersect_ray(_query)
		if contact:
			var normal: Vector3 = contact.normal
			_velocity[i] = _velocity[i].bounce(normal)*.34
			_spin[i] *= .56
			shell.global_position = contact.position+.01*normal
			_life[i] = minf(_life[i],.18)
		else:
			shell.global_position = _query.to
		shell.rotate(_spin[i].normalized(),_spin[i].length()*dt)


func reset():
	for shell in _cases:
		shell.hide()
	_life.fill(.0)
