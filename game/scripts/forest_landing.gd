extends RefCounted
## Draw planks, skirt and strap together. Cull small fasteners separately.

const Contact = preload("res://scripts/forest_ao.gd")
const Batch = preload("res://scripts/forest_mesh.gd")
const WIDTH := 4.1
const FRONT := 3.1
const REAR := 3.62
const REACH := (FRONT + REAR) * .5
const BOARDS := 23
const PLANK_END := WIDTH - .12
const SPACING := PLANK_END * 2. / BOARDS
const RIM_DEPTH := .47
const TIMBER := .0
const FACING := .14
const IRON := 1.
const WALKWAY := .27

var rng := RandomNumberGenerator.new()
var origin: Vector3
var along: Vector3
var side: Vector3
var trunk: Vector3
var wood := Batch.new()
var contact: Contact
var hardware := Batch.new()
var faces := PackedVector3Array()
var seams := PackedFloat32Array()


func _init(away: Vector3, station: Vector3, seed_value: int):
	rng.seed = seed_value
	trunk = -away
	along = Vector3.FORWARD if station.z > 0. else Vector3.BACK
	side = along.cross(Vector3.UP)
	origin = along * ((FRONT - REAR) * .5)
	for i in BOARDS + 1:
		var wander := .0 if i == 0 or i == BOARDS else rng.randf_range(-.038, .038)
		seams.append(-PLANK_END + i * SPACING + wander)


func build(parent: Node3D, material: Material, collider: PackedVector3Array):
	faces = collider
	_deck()
	_frame()
	contact.bind(wood.add_mesh(parent, "Timberwork", material, .0, false))
	contact.bind(hardware.add_mesh(parent, "Rivets", material, 30., false))


func _solid(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
	faces.append(a)
	faces.append(c)
	faces.append(b)
	faces.append(b)
	faces.append(c)
	faces.append(d)


func _beam(
	a: Vector3,
	b: Vector3,
	w: float,
	h: float,
	up: Vector3,
	metal := TIMBER,
	solid := false
):
	var z := a.direction_to(b)
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	var q := x * w * .5
	var r := y * h * .5
	var lift := rng.randf_range(.68, .98)
	var color := Color(lift, metal, rng.randf(), 1.)
	var start := Vector2(rng.randf(), rng.randf())
	var span := a.distance_to(b)
	var radius := minf(.025, minf(w, h) * .16)
	var cut := [
		q - r + y * radius,
		q + r - y * radius,
		q + r - x * radius,
		-q + r + x * radius,
		-q + r - y * radius,
		-q - r + y * radius,
		-q - r + x * radius,
		q - r - x * radius
	]
	var normals := [
		x - y * .25,
		x + y * .25,
		y + x * .19,
		y - x * .19,
		-x + y * .25,
		-x - y * .25,
		-y - x * .19,
		-y + x * .19
	]
	for row in 2:
		var at := a if row == 0 else b
		var u := .0
		for i in 9:
			var k := i % 8
			var shift: Vector3 = cut[k]
			var n: Vector3 = normals[k]
			if i:
				u += shift.distance_to(cut[i - 1])
			var uv := Vector2(u * .65, row * span * .32) + start
			wood.vertex(at + shift, n.normalized(), color, uv)
	wood.grid(2, 9)
	color.a = 1.
	for end in 2:
		var at := b if end else a
		var n := z if end else -z
		for j in [5, 6, 7, 0, 4, 3, 2, 1]:
			var corner: Vector3 = cut[j]
			wood.vertex(at + corner, n, color, Vector2(x.dot(corner), y.dot(corner)) + start)
		wood.grid(2, 4, not end)
	if solid:
		var corners := [q - r, q + r, -q + r, -q - r]
		for j in 4:
			var m: Vector3 = corners[j]
			var n: Vector3 = corners[(j + 1) % 4]
			_solid(a + m, a + n, b + m, b + n)
		_solid(a - q - r, a - q + r, a + q - r, a + q + r)
		_solid(b - q - r, b + q - r, b - q + r, b + q + r)


func _stud(p: Vector3, normal: Vector3, radius: float, sides := 8):
	if normal.y > .95:
		contact.shade(p, radius * 1.89)
	var x := normal.cross(Vector3.FORWARD if absf(normal.z) < .91 else Vector3.UP).normalized()
	var y := normal.cross(x)
	var tint := rng.randf_range(.74, 1.)
	for row in 4:
		var breadth: float = [1., .95, .67, .001][row]
		var rise: float = [-.14, .23, .51, .66][row]
		var at := p + normal * radius * rise
		var patina: float = [1., .48, .16, .93][row]
		var color := Color(tint * (.48 + row * .18), IRON, .49 if sides > 8 else .72, patina)
		for k in sides + 1:
			var a := TAU * k / sides
			var outward := x * cos(a) + y * sin(a)
			var n := (outward * breadth + normal * rise * 2.).normalized()
			hardware.vertex(
				at + outward * radius * breadth,
				n,
				color,
				Vector2(.4 + radius * breadth * cos(a), .69 + radius * breadth * sin(a))
			)
	hardware.grid(4, sides + 1)


func _deck():
	for i in BOARDS:
		var x0 := seams[i] + rng.randf_range(.005, .015)
		var x1 := seams[i + 1] - rng.randf_range(.005, .015)
		var midpoint := .5 * (x0 + x1)
		var reach := REACH - .11
		if reach > 2.5 and rng.randf() < .64:
			var joint := rng.randf_range(-.69, .69) * reach
			_plank(x0, x1, -INF, joint - .008)
			_plank(x0, x1, joint + .008, INF)
			for s in [-1., 1.]:
				var p: Vector3 = (
					origin + side * (midpoint + rng.randf_range(-.027, .027)) + along * (joint + s * .096)
				)
				_stud(p + Vector3.UP * .003, Vector3.UP, .026)
		else:
			_plank(x0, x1, -INF, INF)
	# A single smooth plate spans the gaps so feet cannot snag on plank ends.
	var span := side * WIDTH
	var reach := along * REACH
	var rim := [origin - span - reach, origin + span - reach, origin + span + reach, origin - span + reach]
	var down := Vector3.DOWN * RIM_DEPTH
	_solid(rim[0], rim[1], rim[3], rim[2])
	_solid(rim[1] + down, rim[0] + down, rim[2] + down, rim[3] + down)
	for i in 4:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % 4]
		_solid(b, a, b + down, a + down)
	_beam(origin + down * .65 - span, origin + down * .65 + span, REACH * 2., RIM_DEPTH * .7, Vector3.UP)


func _frame():
	# End caps, iron straps, narrow uprights and braces into the branch below.
	for s: float in [-1., 1.]:
		var edge := side * s
		var end := along * s
		var cap := origin + end * (REACH - .07) + Vector3.DOWN * .19
		var bank := origin + edge * (WIDTH - .07) + Vector3.DOWN * .19
		_beam(cap-side*WIDTH, cap+side*WIDTH, .23, .38, Vector3.UP, FACING)
		_beam(bank-along*REACH, bank+along*REACH, .22, .39, Vector3.UP)
		for j in 9:
			var stud := cap + side * ((j - 4) * .92)
			_stud(stud + end * .12, end, .062)
			if j % 2 == 0:
				_stud(stud + Vector3.UP * .19, Vector3.UP, .037)
		for t: float in [-1., 1.]:
			var brace := origin + edge * (WIDTH - .44) + along * t * (REACH-.46) + Vector3.DOWN*.53
			if t < .0:
				# Seat both braces in the rising crook. Reaching all the way
				# to the corners pinched a capsule between oak and boards.
				var foot := Vector3.LEFT * 2.1 - along * 2.4 + Vector3.DOWN * 2.85
				_beam(foot, brace - edge * 1.1, .31, .42, Vector3.UP, TIMBER, true)
			_beam(brace - edge * (WIDTH - .43), brace + edge * .24, .32, .4, Vector3.UP)
			var strap := cap + side * t * (WIDTH - .53)
			_beam(strap + Vector3.UP*.23, strap + Vector3.DOWN*.39, .27,.16, side, IRON)
			_stud(strap + end * .14, end, .063)
		var start := origin + edge * 1.8 + Vector3.DOWN * .58
		_beam(start - along*REACH, start + along*REACH, .38, .31, Vector3.UP)


func _plank(x0: float, x1: float, min_length: float, max_length: float):
	var height := rng.randf_range(-.011, .006)
	var tint := rng.randf_range(.58, .98)
	var weather := rng.randf()
	# Vary grain per board. Keep splits and knots between nails on the same plank.
	var offsets := [.044, .352, .639]
	var u: float = offsets[rng.randi_range(0, 2)] + rng.randf_range(.012, .053)
	var v := rng.randf()
	var sign_uv := -1. if rng.randf() < .5 else 1.
	var bevel := rng.randf_range(.009, .022)
	var crosscut := [x0, x0, x0 + bevel, (x0 + x1) * .5, x1 - bevel, x1, x1]
	for row in 5:
		var t := row / 4.
		var wear := rng.randf_range(.63, 1.26)
		var nick := rng.randf_range(.003, .021) if rng.randf() < .22 else .0
		for j in crosscut.size():
			var x: float = crosscut[j]
			if j in [0, 1, 2]:
				x += nick
			var length := REACH - .087
			var z := lerpf(maxf(-length, min_length), minf(length, max_length), t)
			var edge := j < 2 or j > 4
			var y := height
			if j in [0, 6]:
				y = -.138
			elif edge:
				y -= bevel * wear
			elif j != 3:
				y -= nick * .43
			var n := Vector3.UP
			if edge:
				n = side * (-1. if j < 2 else 1.)
				if j in [1, 5]:
					n = (n + Vector3.UP * .65).normalized()
			var p := origin + side * x + along * z + Vector3.UP * y
			var color := Color(tint * (.59 if edge else 1.), WALKWAY, weather, 1. if j == 3 else .0)
			var st := Vector2(
				u + (.55 + sign_uv * ((x - x0) / (x1 - x0) - .5)) * .185, v + z * .397 * sign_uv
			)
			wood.vertex(p, n, color, st)
	wood.grid(5, 7)
