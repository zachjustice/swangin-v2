extends Node3D
## Model review and gameplay share landmark and tree meshes, materials and placement.

const ROCK := preload("res://assets/models/watch_rock.glb")
const FALL := preload("res://assets/models/cascade.glb")
const SPUR := preload("res://assets/models/bluff.glb")
const FIR := preload("res://assets/models/fir.glb")
const CROOK := preload("res://assets/models/crooked_fir.glb")
const Outposts := preload("res://scripts/outposts.gd")
const Basin := preload("res://scripts/basin.gd")
const PINE := preload("res://assets/pine.png")
const MOSS := preload("res://assets/forest/moss.png")
const WATCH := Vector3(23.,16.,-84.)

var needles := ShaderMaterial.new()
var crag := ShaderMaterial.new()
var water := ShaderMaterial.new()
var _meshes := {}
var basin: Basin
var tower: Outposts
var _watch_rock: MeshInstance3D

const MOUNTS := [
	[Vector3(-58.1,-10.,-65.7),1.17,1.07],
	[Vector3(40.8,-16.2,-57.9),.17,.91],
	[Vector3(83.,5.7,-8.4),-1.49,1.13],
	[Vector3(73.,-13.,26.6),2.68,.77],
	[Vector3(42.3,-2.6,83.),4.89,1.39],
	[Vector3(.81,-27.,63.3),2.49,.76],
	[Vector3(-47.72,-12.1,62.4),-1.85,1.06],
	[Vector3(-74.8,4.3,26.4),.48,.93],
	[Vector3(-78.2,-12.5,-12.4),2.81,1.16],
]


func _init():
	crag.shader = preload("res://shaders/crag.gdshader")
	needles.shader = preload("res://shaders/fir.gdshader")
	needles.set_shader_parameter("sprays",PINE)
	water.shader = preload("res://shaders/cascade.gdshader")
	water.set_shader_parameter("turbulence",MOSS)


func _source(model: PackedScene) -> Mesh:
	if not _meshes.has(model):
		var input := model.instantiate()
		_meshes[model] = input.find_children("*","MeshInstance3D",true,false)[0].mesh
		input.free()
	return _meshes[model]


func build():
	basin = Basin.new()
	basin.name = "Basin"
	add_child(basin)
	basin.build()
	# Leave the waterfall visible to the right of the blue perch from the fork.
	outcrop(WATCH,-.32,1.06)
	for mount in MOUNTS:
		bluff(mount[0],mount[1],mount[2])
	basin.seal()


func weather(_haze: Color, _energy: float, phase: Vector3, sun: DirectionalLight3D):
	var light := (_watch_rock.global_basis.inverse()*sun.global_basis.z).normalized()
	var dusk := phase.x*sqrt(phase.x)
	_watch_rock.set_instance_shader_parameter("sunset",Vector4(light.x,light.y,light.z,dusk))


func piece(model: PackedScene,surface: Material,point: Vector3,yaw := .0,factor := 1.) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _source(model)
	mesh.material_override = surface
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = point
	mesh.rotation.y = yaw
	mesh.scale = Vector3.ONE*factor
	add_child(mesh)
	return mesh


func _pines(poses: Array[Transform3D],mature := false):
	if poses.is_empty():
		return
	var stand := MultiMesh.new()
	stand.transform_format = MultiMesh.TRANSFORM_3D
	stand.mesh = _source(CROOK if mature else FIR)
	stand.instance_count = poses.size()
	for i in poses.size():
		stand.set_instance_transform(i,poses[i])
	var foliage := MultiMeshInstance3D.new()
	foliage.multimesh = stand
	foliage.material_override = needles
	foliage.lod_bias = .55
	foliage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foliage)


func _grove(rock: MeshInstance3D, positions: Array, open_summit := false):
	var mature: Array[Transform3D] = []
	var young: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(16.*rock.position.length())+174
	for pose: Vector4 in positions:
		var spot := Vector3(pose.x,pose.y,pose.z)
		var turn := Basis(Vector3.UP,pose.z).scaled(Vector3.ONE*pose.w)
		var target := mature if pose.w>.8 else young
		target.append(rock.transform*Transform3D(turn,spot))
	# Turf caps radiate inward to one repeated summit point. Use matching
	# GLB coordinates so the roots meet the rocks for every scale and yaw.
	var arrays := rock.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var matches := {}
	for j in verts.size():
		var p := verts[j]
		if coords[j].x<2.5 or p.y>-.8 or p.y< -36.:
			continue
		# Anchor hand-placed trees to the ledge mesh so roots stay flush on slopes.
		if coords[j].x>3.5:
			var height := rng.randf_range(2.2,5.54)
			var summit := open_summit and p.y> -4.
			if summit:
				height *= .56
			if basin:
				var root := rock.transform*(p+Vector3.DOWN*.37)
				var kind := rng.randi()%(4 if summit else 7)
				basin.sapling(root,height*rock.scale.y,kind,.86)
			else:
				var turn := Basis(Vector3.UP,p.z).scaled(Vector3.ONE*height*.098)
				young.append(rock.transform*Transform3D(turn,p+Vector3.DOWN*.37))
			continue
		var key := p.snapped(Vector3.ONE*.05)
		var count: int = matches.get(key,0)+1
		matches[key] = count
		if count==3:
			for n in rng.randi_range(1,3):
				var spot := p+Vector3(rng.randf_range(-.53,.53),-.53,rng.randf_range(-.53,.53))
				var turn := Basis(Vector3.UP,rng.randf_range(.0,TAU)).scaled(Vector3.ONE*rng.randf_range(.23,.61))
				if basin and (n>0 or j%4!=0):
					var scale_y := rock.scale.y
					var tree := rock.transform*spot
					for k in 2:
						var spread := Vector3(sin(j+5.8*n),-.54,cos(j*3.+n))*k
						basin.sapling(tree+spread*scale_y,rng.randf_range(2.4,6.41)*scale_y,rng.randi()%8)
				else:
					young.append(rock.transform*Transform3D(turn,spot))
	_pines(mature,true)
	_pines(young)


func bluff(point: Vector3, yaw: float, factor: float):
	var rock := piece(SPUR,crag,point,yaw,factor)
	var wind := sin(point.x*.52+point.z*.735)
	_grove(rock,[
		Vector4(-4.3,-.61,3.1,.88-.191*wind),
		Vector4(4.7,-.89,-2.7,.67+.109*wind),
		Vector4(-3.05,-.66,-1.86,.51+.148*wind),
		Vector4(-8.0,-7.61,8.1,.64),
		Vector4(-4.3,-7.52,10.1,.38)])


func outcrop(point: Vector3, yaw: float, factor: float):
	var rock := piece(ROCK,crag,point,yaw,factor)
	_watch_rock = rock
	piece(FALL,water,point,yaw,factor)
	tower = Outposts.new()
	add_child(tower)
	tower.watch(point-Vector3.UP*.49,yaw-.24,17.66*factor)
	_grove(rock,[
		Vector4(-6.52,-.37,3.36,.99), Vector4(-4.6,-.42,-2.61,.66),
		Vector4(5.13,-.33,3.4,.48), Vector4(6.78,-.72,-3.1,.93),
		Vector4(7.47,-.62,1.47,.51), Vector4(-4.2,-.4,6.2,.21),
		Vector4(3.54,-.44,-6.01,.62), Vector4(-8.08,-.88,-4.8,.52),
		Vector4(-13.01,-11.91,-1.58,.52), Vector4(-15.21,-11.75,-4.67,.38),
		Vector4(-9.89,-11.79,-9.77,.61), Vector4(14.87,-19.87,-4.02,.87),
		Vector4(13.02,-19.65,2.89,.78), Vector4(19.99,-19.47,-2.53,.64),
		Vector4(24.24,-19.66,-.15,.63), Vector4(19.42,-17.84,3.05,.42),
		Vector4(22.47,-17.52,6.31,.47), Vector4(9.53,-19.41,4.06,.55),
		Vector4(20.74,-17.41,6.42,.29), Vector4(28.14,-32.66,.59,.46),
		Vector4(25.65,-32.54,-.11,.37), Vector4(31.11,-32.91,-4.95,.86)],true)
