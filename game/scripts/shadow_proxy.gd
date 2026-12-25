extends RefCounted
## Batch the two porches into a single depth mesh. Preserve visible detail.

var _geometry := SurfaceTool.new()
var _box := BoxMesh.new()


func _init():
	_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)


func _add(mesh: PrimitiveMesh,pose: Transform3D):
	for point in mesh.get_faces():
		_geometry.add_vertex(pose*point)


func building(body: StaticBody3D):
	for node in body.get_children():
		if node is CollisionShape3D and node.shape is BoxShape3D:
			var shape: BoxShape3D = node.shape
			_box.size = shape.size
			_add(_box,body.transform*node.transform)
		elif node is MeshInstance3D:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.lod_bias = minf(node.lod_bias,.68)


func bake(parent: Node3D):
	var proxy := MeshInstance3D.new()
	proxy.name = "SunShadow"
	_geometry.index()
	proxy.mesh = _geometry.commit()
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(proxy)
