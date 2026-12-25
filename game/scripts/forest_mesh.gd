extends RefCounted
## Batch each tree’s details by material. Vertices share a tangent along each row.

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var triangles := PackedInt32Array()
var grids: Array[Vector4i] = []


func vertex(p: Vector3, normal: Vector3, color: Color, tex := Vector2.ZERO):
	points.append(p)
	normals.append(normal)
	colors.append(color)
	uv.append(tex)


# Render and collide clockwise. Normals follow columns × rows.
func grid(rows: int, cols: int, reverse := false):
	var offset := points.size() - rows * cols
	grids.append(Vector4i(offset, rows, cols, int(reverse)))
	var stride_a := 1 if reverse else cols
	var stride_b := cols if reverse else 1
	for i in rows - 1:
		var row := offset + i * cols
		for j in cols - 1:
			var a := row + j
			var b := a + stride_a
			var c := a + stride_b
			var d := a + cols + 1
			triangles.append(a)
			triangles.append(b)
			triangles.append(c)
			triangles.append(c)
			triangles.append(b)
			triangles.append(d)


func _reduced(step: int) -> PackedInt32Array:
	# Preserve strip ends and leaf veins. Grass can drop to two triangles.
	var indices := PackedInt32Array()
	for g in grids:
		var across := g.z - 1
		var along := g.y - 1
		var minimum_rows := 1 if across == 1 else 3
		# Preserve curved roots even when a distant tree fills the skyline.
		if across >= 24:
			minimum_rows = 22
		var vertical := clampi(ceili(float(along) / step), mini(along, minimum_rows), along)
		var minimum := 2 if across < 5 else (4 if across < 12 else 6)
		if across >= 24:
			minimum = 16
		var horizontal := clampi(ceili(float(across) / step), mini(across, minimum), across)
		for i in vertical:
			var a := g.x + roundi(float(i) * along / vertical) * g.z
			var b := g.x + roundi(float(i + 1) * along / vertical) * g.z
			for j in horizontal:
				var x := roundi(float(j) * across / horizontal)
				var y := roundi(float(j + 1) * across / horizontal)
				var q := a + y if g.w else b + x
				var r := b + x if g.w else a + y
				indices.append(a + x)
				indices.append(q)
				indices.append(r)
				indices.append(r)
				indices.append(q)
				indices.append(b + y)
	return indices


func surface(material: Material, lod_size := 0.) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = triangles
	var result := ArrayMesh.new()
	var lods := {}
	if lod_size > 0.:
		var middle := _reduced(2)
		if middle.size() < triangles.size():
			lods[lod_size] = middle
		var distant := _reduced(4)
		if distant.size() < middle.size():
			lods[lod_size * 2.75] = distant
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	result.surface_set_material(0, material)
	return result


func shadow_mesh(solids: PackedVector3Array) -> ArrayMesh:
	# Batch coarse deck and trunk colliders with opaque sprays for shadows. Omit UVs,
	# materials and fasteners.
	var vertices := solids.duplicate()
	var offset := vertices.size()
	vertices.resize(offset + triangles.size())
	for i in triangles.size():
		vertices[offset + i] = points[triangles[i]]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


func add_mesh(
	parent: Node3D, label: String, material: Material, distance := 0.0, shadows := true
) -> MeshInstance3D:
	if triangles.is_empty():
		return null
	var inst := MeshInstance3D.new()
	inst.name = label
	var lod_size: float = {"Timber": .019, "Lashing": .013, "Rivets": .008}.get(label, .0)
	inst.mesh = surface(material, lod_size)
	inst.visibility_range_end = distance
	inst.visibility_range_end_margin = 3.0
	if not shadows:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst
