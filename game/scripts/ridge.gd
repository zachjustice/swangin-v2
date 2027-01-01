extends Node3D

const SPUR := preload("res://assets/models/bluff.glb")
const FIR := preload("res://assets/models/fir.glb")
const CROOK := preload("res://assets/models/crooked_fir.glb")
const PINE := preload("res://assets/pine.png")

var needles := ShaderMaterial.new()
var crag := ShaderMaterial.new()
var _meshes := {}

func _init():
	crag.shader = preload("res://shaders/crag.gdshader")
	needles.shader = preload("res://shaders/fir.gdshader")
	needles.set_shader_parameter("sprays",PINE)


func _source(model: PackedScene) -> Mesh:
	if not _meshes.has(model):
		var input := model.instantiate()
		_meshes[model] = input.find_children("*","MeshInstance3D",true,false)[0].mesh
		input.free()
	return _meshes[model]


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


func _grove(rock: MeshInstance3D, positions: Array):
	var mature: Array[Transform3D] = []
	var young: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(16.*rock.position.length())+174
	for pose: Vector4 in positions:
		var spot := Vector3(pose.x,pose.y,pose.z)
		var turn := Basis(Vector3.UP,pose.z).scaled(Vector3.ONE*pose.w)
		var target := mature if pose.w>.8 else young
		target.append(rock.transform*Transform3D(turn,spot))
	var arrays := rock.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var matches := {}
	for j in verts.size():
		var p := verts[j]
		if coords[j].x<2.5 or p.y>-.8 or p.y< -36.:
			continue
		if coords[j].x>3.5:
			var height := rng.randf_range(2.2,5.54)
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
