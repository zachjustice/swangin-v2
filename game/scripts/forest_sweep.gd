extends RefCounted

enum Kind { TRUNK, LIMB, BRANCH, ROOT }

const Batch = preload("res://scripts/forest_mesh.gd")


class Ring:
	var center: Vector3
	var tangent: Vector3
	var up: Vector3
	var side: Vector3
	var radius: float
	var arc: float
	var phase: float
	var rim := PackedVector3Array()
	var light := PackedFloat32Array()
	var lichen := PackedFloat32Array()


var rows: Array[Ring] = []
var collar: Ring
var fork_center: Vector3
var fork_radius := .0
var columns: int
var kind: Kind
var phase: float
var subdivisions: int


func _init(points: Array, sizes: Array, shape: Kind, seed_angle: float, sides: int, steps: int):
	kind = shape
	columns = sides
	subdivisions = steps
	phase = seed_angle
	var n := points.size() - 1
	var directions := PackedVector3Array()
	for i in n + 1:
		var here: Vector3 = points[i]
		var after := here.direction_to(points[mini(n, i + 1)])
		var before := -here.direction_to(points[maxi(0, i - 1)])
		directions.append((before + after).normalized())
	for i in n:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var handle := a.distance_to(b) * 0.36
		for j in steps:
			var f := float(j) / steps
			var center := a.bezier_interpolate(
				a + directions[i] * handle, b - directions[i + 1] * handle, b, f
			)
			var radius := lerpf(sizes[i], sizes[i + 1], f)
			_append(center, radius)
	_append(points[n], sizes[n])
	_shape()


func _append(p: Vector3, r: float):
	var row := Ring.new()
	row.center = p
	row.radius = r
	if rows.size():
		row.arc = rows[-1].arc + rows[-1].center.distance_to(p)
	var scale := 0.38 if kind == Kind.TRUNK else 0.95
	row.phase = phase + sin(row.arc * scale) * 0.18 + row.arc * 0.108
	rows.append(row)


func _shape():
	var last := rows.size() - 1
	var up := Vector3.RIGHT if kind == Kind.TRUNK else Vector3.UP
	for i in rows.size():
		var row := rows[i]
		var prev := rows[maxi(i - 1, 0)]
		var next := rows[mini(i + 1, last)]
		var axis := prev.center.direction_to(next.center)
		if absf(axis.dot(up)) > 0.99:
			up = Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT
		row.tangent = axis
		row.side = axis.cross(up).normalized()
		up = row.side.cross(axis)
		row.up = up
		row.light.resize(columns)
		row.light.fill(1.)
		for j in columns:
			var theta := TAU * j / columns
			var twist := theta + row.phase
			var relief := (
				0.058 * sin(5.0 * twist)
				+ 0.048 * cos(3.0 * twist - row.arc * 0.33)
				+ 0.027 * sin(8.0 * twist + row.arc * 0.14)
			)
			var c := cos(theta)
			var s := sin(theta)
			var r := row.radius
			var amount := 1.22 if kind == Kind.TRUNK else .87
			var direction := up * c + row.side * s
			row.rim.append(row.center + direction * r * (1.0 + relief * amount))


func point(row_number: float, angle: float) -> Vector3:
	var at := clampf(row_number, 0, rows.size() - 1)
	var i := floori(at)
	var j := fposmod(angle / TAU, 1.0) * columns
	var x := floori(j) % columns
	var y := (x + 1) % columns
	var before := rows[i]
	var after := rows[mini(i + 1, rows.size() - 1)]
	var from := before.rim[x].lerp(before.rim[y], j - floorf(j))
	var to := after.rim[x].lerp(after.rim[y], j - floorf(j))
	return from.lerp(to, at - i)


func angle_at(row: int, direction: Vector3) -> float:
	return atan2(direction.dot(rows[row].side), direction.dot(rows[row].up))


func shelter(row: float, theta: float, reach: float, darkness: float, lichen := 0.):
	var center := point(row, theta)
	var middle := roundi(theta * columns / TAU)
	for i in range(maxi(0, floori(row) - 3), mini(rows.size(), ceili(row) + 4)):
		var ring := rows[i]
		for j in range(middle - 4, middle + 5):
			var k := posmod(j, columns)
			var r := center.distance_squared_to(ring.rim[k]) / (reach * reach)
			if r < 1.:
				var falloff := (1. - r) * (1. - r)
				ring.light[k] = minf(ring.light[k], 1. - darkness * falloff)
				if lichen > 0.:
					if ring.lichen.is_empty():
						ring.lichen.resize(columns)
					ring.lichen[k] = maxf(ring.lichen[k], lichen * (1. - r))


func bake(batch: Batch, repeats: int, along: float):
	var last := rows.size() - 1
	for i in rows.size():
		var row := rows[i]
		var prev := rows[maxi(i - 1, 0)]
		var next := rows[mini(i + 1, last)]
		var flex := .0
		if kind == Kind.BRANCH:
			flex = (1. - smoothstep(.03, .32, row.radius)) * smoothstep(.0, .71, float(i) / last)
		for j in columns + 1:
			var k := j % columns
			var lateral := row.rim[(j + 1) % columns] - row.rim[(j + columns - 1) % columns]
			var normal := lateral.cross(next.rim[k] - prev.rim[k]).normalized()
			var join := .0
			if collar and i < subdivisions * 3:
				var outward := (row.rim[k] - collar.center).slide(collar.tangent)
				join = 1. - smoothstep(.0, 2.3, outward.length() - collar.radius)
				normal = normal.lerp(outward.normalized(), .72 * join).normalized()
			if fork_radius > .0:
				var distance := row.rim[k].distance_to(fork_center) / fork_radius
				join = maxf(join, 1. - smoothstep(.53, 1.92, distance))
			var theta := TAU * j / columns
			var u := float(j) / columns
			var v := row.arc * along + phase
			u = u * repeats + (row.phase - phase) * repeats / TAU
			var top := normal.y
			var tone := 0.71 + top * 0.14 + 0.07 * cos((theta + row.phase) * 5.0)
			var moss := 0.0
			if kind == Kind.TRUNK:
				moss = 0.65 * smoothstep(0.48, 0.9, top)
			elif kind == Kind.LIMB:
				moss = smoothstep(0.5, 0.98, top) * (0.6 + 0.4 * sin(row.arc * 1.9))
			elif kind == Kind.ROOT:
				tone *= 0.89
				moss = smoothstep(.42, .93, top) * (.64 + .23 * sin(row.arc * .78 + theta))
			else:
				moss = 0.47 * smoothstep(0.30, 0.87, top)
			if not row.lichen.is_empty():
				moss = maxf(moss, row.lichen[k])
			var channel := Color(tone * row.light[k], moss, join, flex)
			batch.vertex(row.rim[k], normal, channel, Vector2(u, v))
	batch.grid(rows.size(), columns + 1)


func collide(faces: PackedVector3Array, step: int):
	var last := rows.size() - 1
	for i in range(0, last, step):
		var before := rows[i]
		var after := rows[mini(last, i + step)]
		for j in range(0, columns, step):
			var b := (j + step) % columns
			faces.append(before.rim[j])
			faces.append(after.rim[j])
			faces.append(before.rim[b])
			faces.append(before.rim[b])
			faces.append(after.rim[j])
			faces.append(after.rim[b])
