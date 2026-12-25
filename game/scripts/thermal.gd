extends Node3D
## Two kites hunt below the ridge flock. Sample paths by distance in metres.

const KITE := preload("res://assets/models/red_kite.glb")
const PLUMAGE := preload("res://shaders/kite.gdshader")
const DRIFT := preload("res://shaders/autumn.gdshader")
const GORGE := [
	Vector3(-3.7,-11.,-21.), Vector3(-7.,-8.5,-7.5),
	Vector3(-3.1,-10.,9.8), Vector3(-5.2,-16.3,18.9),
	Vector3(.6,-21.,29.), Vector3(5.,-18.,26.),
	Vector3(6.,-14.1,10.), Vector3(7.4,-12.,-7.3),
	Vector3(3.8,-7.3,-17.2), Vector3(-.6,-9.1,-25.)
]
const SKY := [
	Vector3(-7.,7.5,-53.), Vector3(29.,10.,-42.),
	Vector3(42.,18.,-13.), Vector3(47.,22.,4.),
	Vector3(39.,21.,28.), Vector3(10.,19.,43.),
	Vector3(-16.,17.8,47.), Vector3(-41.,13.7,29.),
	Vector3(-47.,10.,-1.), Vector3(-41.3,13.,-33.)
]
var birds: Array[Flight] = []
var _air := ShaderMaterial.new()
var _clock := .0


class Flight:
	var path: Curve3D
	var wing: MeshInstance3D
	var t := .0
	var phase := .0
	var speed := 8.
	var lift := .0
	var bank := .0


func build():
	var canyon := _course(GORGE)
	var ridge := _course(SKY)
	var feathers := ShaderMaterial.new()
	feathers.shader = PLUMAGE
	var reference := KITE.instantiate()
	var shape: Mesh = reference.find_children("*","MeshInstance3D",true,false)[0].mesh
	reference.free()
	for setting in [[canyon,39.,.0,7.8],[canyon,106.,-4.6,7.65],[ridge,37.,.0,10.3],
			[ridge,234.,1.32,12.1],[ridge,227.,3.2,12.21],[ridge,151.,-2.35,10.97]]:
		var bird := Flight.new()
		bird.path = setting[0]
		bird.t = setting[1]
		bird.lift = setting[2]
		bird.speed = setting[3]
		bird.phase = birds.size()*3.63
		bird.wing = MeshInstance3D.new()
		bird.wing.mesh = shape
		bird.wing.material_override = feathers
		bird.wing.extra_cull_margin = 1.5
		bird.wing.lod_bias = .36
		bird.wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bird.wing)
		_fly(bird,.0)
		bird.wing.reset_physics_interpolation()
		birds.append(bird)
	_drift()


static func _course(nodes: Array) -> Curve3D:
	var path := Curve3D.new()
	for i in nodes.size():
		var next := (i+1)%nodes.size()
		var tangent: Vector3 = (nodes[next]-nodes[i-1])*.168
		path.add_point(nodes[i],-tangent,tangent)
	path.closed = true
	path.bake_interval = .18
	return path


static func _arc(path: Curve3D,t: float) -> Vector3:
	return path.sample_baked(fposmod(t,path.get_baked_length()),true)


func _physics_process(dt: float):
	_clock += dt
	for bird in birds:
		_fly(bird,dt)
	_air.set_shader_parameter("time",_clock)


func _fly(bird: Flight,dt: float):
	var path := bird.path
	var current := _arc(path,bird.t)
	var next := _arc(path,bird.t+2.14)
	var back := _arc(path,bird.t-2.14)
	var lead := back.direction_to(next)
	var climb := smoothstep(.0,.47,lead.y)
	var speed := bird.speed*(1.-lead.y*.28)
	var left := back.direction_to(current)
	var right := current.direction_to(next)
	# Bank into the curve according to centripetal acceleration.
	var roll := atan2(left.cross(right).y*speed*speed,21.)
	bird.bank = lerpf(bird.bank,clampf(roll,-.83,.83),1.-exp(-dt*5.8))
	bird.t = fposmod(bird.t+dt*speed,path.get_baked_length())
	var phase := _clock*.97+bird.phase
	var beat := 15.73*_clock+bird.phase
	var flap := smoothstep(.24,.86,sin(phase)+.68*climb)
	var rise := .077*flap*sin(beat-1.7)+.24*sin(phase*.34)
	var forward := Basis.looking_at(lead,Vector3.UP)
	bird.wing.basis = forward*Basis(Vector3.BACK,bird.bank+.041*sin(phase*1.55))
	bird.wing.position = current+Vector3.UP*(bird.lift+rise)
	bird.wing.set_instance_shader_parameter("pitch",.048+.06*sin(phase*.87))
	bird.wing.set_instance_shader_parameter("beat",beat)
	bird.wing.set_instance_shader_parameter("bank",.081*bird.bank)
	bird.wing.set_instance_shader_parameter("fan",.35*absf(bird.bank)-.32*flap)
	bird.wing.set_instance_shader_parameter("stroke",.67*flap)


func _drift():
	_air.shader = DRIFT
	var seed := RandomNumberGenerator.new()
	seed.seed = 7482
	for kind in 2:
		var pool := MultiMesh.new()
		pool.transform_format = MultiMesh.TRANSFORM_3D
		pool.use_custom_data = true
		pool.mesh = _leaf() if kind==0 else QuadMesh.new()
		pool.instance_count = 104 if kind==0 else 377
		for i in pool.instance_count:
			var r := 30.*sqrt(seed.randf())
			var a := seed.randf()*TAU
			var point := Vector3(r*sin(a),.0,r*cos(a))
			var params := Color(seed.randf(),seed.randf(),seed.randf(),kind)
			pool.set_instance_custom_data(i,params)
			pool.set_instance_transform(i,Transform3D(Basis.IDENTITY,point))
		var air := MultiMeshInstance3D.new()
		air.multimesh = pool
		air.material_override = _air
		air.extra_cull_margin = 24.
		air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(air)


func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := [.05,.69,.59,.98,.74,1.,.72,.81,.38,.04]
	for j in side.size():
		var h := (j-4.5)/9.
		for i in 3:
			var k := i-1
			var center := Vector3(side[j]*.043*k,.024*abs(k)+h*h*.062,h*.18)
			st.set_color(Color(.54,.33,.062) if k!=0 else Color(.71,.53,.14))
			st.add_vertex(center)
			if i>0 and j>0:
				for index in [-4,-3,0,-4,0,-1]:
					st.add_index(j*3+i+index)
	st.generate_normals()
	return st.commit()
