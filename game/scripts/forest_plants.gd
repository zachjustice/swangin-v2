extends RefCounted
## Plants bend from the root. Vertex alpha sets flexibility and integer U selects finish.

const Batch := preload("res://scripts/forest_mesh.gd")
const LEAF := 0
const STEM := 1
const GRASS := 2
const SEED := 3
const SOIL := 4
const LITTER := 5
const DARK := Color(.011, .021, .006)
const STEM_COLOR := Color(.108, .128, .028)

var material := ShaderMaterial.new()
var models := {}
var litter := PackedVector4Array()
var rng := RandomNumberGenerator.new()
var batch: Batch


func _init():
	rng.seed = 429
	material.shader = preload("res://shaders/forest_garden.gdshader")
	material.set_shader_parameter("shade_map", preload("res://assets/forest/cluster.png"))
	for kind in ["fern", "ivy", "grass", "reed", "tuft", "soil", "duff"]:
		batch = Batch.new()
		match kind:
			"fern":
				_fern()
			"ivy":
				_ivy()
			"grass":
				_grass()
			"reed":
				_reed()
			"tuft":
				_rosette()
			"soil":
				_earth()
			"duff":
				_leaves()
		models[kind] = batch.surface(material, .0064)
	batch = null


func _vertex(p: Vector3, n: Vector3, tint: Color, bend: float, surface: int, u: float, v: float):
	tint.a = bend
	batch.vertex(p, n, tint, Vector2(surface + clampf(u, .002, .998), v))


func _stem(
	a: Vector3, b: Vector3, thickness: float, paint: Color, weight: float, end_weight: float
):
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.RIGHT)
	if side.length_squared() < .02:
		side = axis.cross(Vector3.FORWARD)
	side = side.normalized()
	var front := axis.cross(side)
	# Crossed ribbons keep stems visible edge-on without the cost of tubes.
	for plane in [side, front]:
		var normal: Vector3 = plane.cross(axis)
		for row in 2:
			var p := a if row == 0 else b
			var bend := weight if row == 0 else end_weight
			_vertex(p - plane * thickness, normal, paint, bend, STEM, .0, float(row))
			_vertex(p + plane * thickness, normal, paint, bend, STEM, 1., float(row))
		batch.grid(2, 2)


func _fern():
	# Leaflets weigh down the stem and fan farther forward toward the tip.
	for j in 5:
		var angle := (j - 2) * .59 + rng.randf_range(-.23, .21)
		var outward := Vector3.BACK.rotated(Vector3.UP, angle)
		var across := outward.cross(Vector3.UP)
		var rise := rng.randf_range(.36, .74)
		var size := rng.randf_range(.77, 1.13)
		var shade := Color(.066, .143, .029).lerp(Color(.32, .39, .061), rng.randf())
		var stem := Vector3.ZERO
		var count := rng.randi_range(11, 14)
		for i in count:
			var t := float(i + 1) / count
			var curve := sin(t * 2.32)
			var tip := outward * (.41 * t + .52 * t * t) + Vector3.UP * rise * curve
			tip = size * (tip + across * .081 * t * cos(t * 3.2 + j))
			var color := DARK.lerp(shade, .24 + .72 * t)
			_stem(stem, tip, .012 - .008 * t, color * 1.4, (t - 1. / count) * .59, t * .59)
			if i > 0:
				var tangent := stem.direction_to(tip)
				var up := across.cross(tangent).normalized()
				if up.y < 0.:
					up = -up
				for s in [-1., 1.]:
					var length := (
						size * (.029 + .17 * pow(sin(PI * pow(t, .77)), .72))
						if i < count - 1
						else .019
					)
					var pinna: Vector3 = across * length * s + tangent * (.037 + .052 * t)
					pinna += up * rng.randf_range(-.071, .019) * length
					var width := (.022 + .011 * curve) * (1. - .51 * t)
					var normal := (up + across * rng.randf_range(-.21, .13)).normalized()
					var along := pinna.normalized()
					var edge := along.cross(normal) * width
					var at := tip.lerp(stem, .23 if s > 0 else .13)
					for row in 5:
						var f := row * .25
						var breadth: float = [.12, .92, 1., .57, .006][row]
						var p := at + pinna * f + up * (.024 * sin(f * PI) - .025 * f * f)
						p += edge * (.31 * f * f - .26 * sin(f * PI))
						var slope := (.056 * cos(f * PI) - .035 * f) / maxf(.124, pinna.length())
						var facing := (normal - along * slope).normalized()
						var leaf := color * (.72 + f * .58)
						for col in 2:
							_vertex(
								p + edge * breadth * (col * 2. - 1.),
								facing,
								leaf,
								t * .59 + f * .091,
								LEAF,
								float(col),
								f
							)
					batch.grid(5, 2)
			stem = tip


func _blade(
	start: Vector3, course: Vector3, width: float, paint: Color, up: Vector3, weight: float
):
	var n := course.normalized()
	var side := n.cross(up).normalized()
	var face := side.cross(n)
	var rows := 7
	for row in rows:
		var t := row / 6.
		var breadth: float = [.08, .54, .97, .81, .74, .39, .001][row]
		var curve := .18 * sin(t * PI) - .28 * t * t
		var center := start + course * t + face * curve * course.length()
		var tint := DARK.lerp(paint, .17 + t * .89)
		for col in 3:
			var x := col - 1.
			var normal := (face + side * x * .31 + n * (.46 * t - .58 * cos(t * PI))).normalized()
			var p := center + breadth * width * (side * x - face * .19 * x * x)
			_vertex(p, normal, tint, weight + t * .22, LEAF, col * .5, t)
	batch.grid(rows, 3)


func _ivy():
	var stem := Vector3(.0, .39, -.18)
	var sway := .0
	for i in 19:
		var t := i / 18.
		sway = .13 * sin(t * 6.93) + .054 * sin(t * 14.7)
		var p := Vector3(sway, -2.69 * t, .051 + .072 * sin(t * 6.5))
		_stem(stem, p, .018 - .013 * t, STEM_COLOR * .58, maxf(.0, t - .056) * .87, t * .87)
		var sign_x := 1. if i % 2 else -1.
		var length := (.218 - .091 * t) * rng.randf_range(.63, 1.31)
		var side := Vector3(sign_x, -.35 - rng.randf() * .78, .48)
		var shade := Color(.011, .033, .009).lerp(Color(.091, .153, .033), rng.randf())
		_blade(p, side * length, length * .49, shade, Vector3.BACK, t * .78)
		if rng.randf() < .47:
			_blade(
				p,
				Vector3(-sign_x * .71, -.91, .62) * length,
				length * .51,
				shade * .77,
				Vector3.BACK,
				t * .78
			)
		stem = p


func _rosette():
	for j in 13:
		var angle := 2.41 * j
		var outward := Vector3.BACK.rotated(Vector3.UP, angle)
		var dir := outward * rng.randf_range(.38, .73) + Vector3.UP * rng.randf_range(.16, .58)
		var paint := Color(.034, .094, .016).lerp(Color(.135, .211, .048), rng.randf())
		_blade(
			Vector3.ZERO,
			dir,
			rng.randf_range(.062, .129),
			paint,
			Vector3.UP + outward.cross(Vector3.UP) * .4,
			.0
		)


func _grass():
	# Twisted bent strips, with lower ends in cool shelter and dry ochre tips.
	for i in 29:
		var angle := rng.randf() * TAU
		var out := Vector3.BACK.rotated(Vector3.UP, angle)
		var width := rng.randf_range(.006, .017)
		var height := rng.randf_range(.11, .66)
		var lean := rng.randf_range(.16, 1.07)
		var root := out * rng.randf_range(.0, .23)
		var dry := pow(rng.randf(), 2.1)
		var tint := Color(.059, .112, .018).lerp(Color(.32, .247, .078), dry)
		var twist := rng.randf_range(-1., 1.)
		for j in 4:
			var f := j / 3.
			var side := out.cross(Vector3.UP).rotated(Vector3.UP, f * twist)
			var p := (
				root + out * (f * f * height * lean) + Vector3.UP * height * (f - .17 * f * f * f)
			)
			var normal := (Vector3.UP * f * lean * 2. - out).normalized()
			var paint := DARK.lerp(tint, f * .94) + Color(.15, .129, .026) * f * f
			for k in 2:
				var edge := (k * 2. - 1.) * width * (1.08 - f * f)
				_vertex(p + side * edge, normal, paint, f * f * .67, GRASS, float(k), f)
		batch.grid(4, 2)


func _reed():
	# Small ripe spikelets on wiry stems catch the late, low backlight.
	for i in 7:
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var root := out * rng.randf_range(.0, .13)
		var height := rng.randf_range(.41, .85)
		var lean := rng.randf_range(.23, .65)
		var bend := out.cross(Vector3.UP) * rng.randf_range(-.08, .08)
		var p := root
		var tip_shade := Color(.41, .32, .103).lerp(Color(.54, .448, .19), rng.randf())
		for j in 5:
			var f := (j + 1) / 5.
			var q := root + out * (f * f * lean * height) + Vector3.UP * height * f + bend * f
			var tint := DARK.lerp(tip_shade, f * .91)
			_stem(p, q, .0052, tint, (f - .2) * .74, f * .74)
			p = q
		var axis := (Vector3.UP + out * lean * 2.).normalized()
		var across := axis.cross(out).normalized()
		var normal := across.cross(axis)
		_stem(p, p + axis * .094, .0037, tip_shade, .74, .76)
		for j in 7:
			var sign_x := 1. if j % 2 else -1.
			var at := p + axis * .013 * j
			var end := at + axis * (.043 - .002 * j) + across * .019 * sign_x
			var w := across * .008
			_vertex(at, normal, tip_shade * .44, .74, SEED, 0., 0.)
			_vertex(at + w, normal, tip_shade, .74, SEED, 1., 0.)
			_vertex(end, normal, tip_shade, .77, SEED, 0., 1.)
			_vertex(end + w * .16, normal, tip_shade, .77, SEED, 1., 1.)
			batch.grid(2, 2)


func _earth():
	var count := 24
	for j in 3:
		var t := j * .5
		for k in count + 1:
			var a := TAU * k / count
			var radius := (.76 - .76 * t) * (1. + .13 * sin(a * 4.) + .16 * cos(a * 7.))
			var y := -.026 + .089 * sin(t * PI * .5) + .014 * sin(a * 5.) * (1. - t)
			var p := Vector3(cos(a) * radius, y, sin(a) * radius * .42)
			var n := Vector3(.18 * cos(a), 1., .31 * sin(a)).normalized()
			var color := Color(.72, .62, .34) * (.34 + t * .79)
			_vertex(p, n, color, .0, SOIL, float(k) / count, t)
	batch.grid(3, count + 1, true)


func _leaves():
	# Dry, dropped oak leaves collect where foot traffic brushes them aside.
	for i in 8:
		var turn := TAU * rng.randf()
		var along := Vector3.RIGHT.rotated(Vector3.UP, turn)
		var side := along.cross(Vector3.UP)
		var length := rng.randf_range(.071, .21)
		var at := Vector3(rng.randf_range(-.54, .48), .005, rng.randf_range(-.23, .21))
		var base := Color(.067, .036, .011).lerp(Color(.38, .193, .042), rng.randf())
		var lobe := [.04, .18, .46, .37, .64, .72, .57, .82, .91, .68, .89, .86, .51, .65, .56, .17]
		var bend := rng.randf_range(-.18, .36)
		for j in lobe.size():
			var t := j / 15.
			var width: float = lobe[j] * length * .28
			var center := at + along * length * t + Vector3.UP * .003 * sin(t * PI)
			center += side * length * t * t * bend
			if j in [5, 9, 12]:
				litter.append(Vector4(center.x, center.y, center.z, length * .34))
			for k in 3:
				var dx := k - 1.
				var p := center + side * dx * width + Vector3.UP * .19 * width * dx * dx
				var n := (Vector3.UP - side * dx * .33).normalized()
				_vertex(p, n, base * (.61 + t * .46 + .16 * absf(dx)), 0., LITTER, k * .5, t)
		batch.grid(lobe.size(), 3)
