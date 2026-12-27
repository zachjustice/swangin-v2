extends RefCounted
## One draw per species per tree. Keep sedges at the rim and other ground cover low.

const Sweep := preload("res://scripts/forest_sweep.gd")
const Plants := preload("res://scripts/forest_plants.gd")
const Landing := preload("res://scripts/forest_landing.gd")
const DISTANCE := {
	"tuft": 30., "grass": 26., "soil": 19., "reed": 21., "ivy": 44., "fern": 32., "duff": 14.
}

const ROOTS := {"soil": .47, "grass": .23, "tuft": .17, "reed": .15, "fern": .26}

var rng := RandomNumberGenerator.new()
var species := {}
var palette := 0


func populate(
	parent: Node3D,
	tree: Sweep,
	landing: Landing,
	limbs: Array[Sweep],
	kit: Plants,
	zone: int,
	seed_value: int,
	slot: int
):
	rng.seed = seed_value * 73
	palette = zone
	if landing:
		_groundcover(landing, slot)
		_soil(tree, landing)
	for arm in limbs:
		_hanging(arm)
	plant(parent, kit, landing)


func plant(parent: Node3D, kit: Plants, landing: Landing = null, distance := 1.):
	for key in species:
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_custom_data = true
		group.mesh = kit.models[key]
		var copies: Array = species[key]
		group.instance_count = copies.size()
		for i in copies.size():
			var place: Transform3D = copies[i]
			group.set_instance_transform(i, place)
			if landing and key == "duff":
				for p in kit.litter:
					landing.contact.shade(
						place * Vector3(p.x, p.y, p.z), p.w * place.basis.x.length()
					)
			elif landing and absf(place.origin.y) < .09:
				var radius: float = ROOTS.get(key, .0)
				if radius > .0:
					landing.contact.shade(place.origin, radius * place.basis.x.length())
			var variation := fposmod(i * .618034 + palette * .37, .999)
			group.set_instance_custom_data(i, Color(variation, .0, .0, 1.))
		var node := MultiMeshInstance3D.new()
		node.name = key.capitalize()
		node.multimesh = group
		node.visibility_range_end = DISTANCE[key] * distance
		node.visibility_range_end_margin = 2.
		node.extra_cull_margin = .20
		node.set_instance_shader_parameter("palette", float(palette))
		if key not in ["fern", "tuft"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


func _put(kind: String, p: Vector3, direction: Vector3, size: float, roll := 0., pitch := 0.):
	var yaw := atan2(direction.x, direction.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch)
	if kind == "ivy":
		basis = basis.scaled(Vector3(.96, rng.randf_range(.67, 1.19), 1.))
	if kind in ["tuft", "grass", "reed"]:
		basis *= Basis(Vector3.UP, p.x * 4.73 + p.z * 1.861)
	if not species.has(kind):
		species[kind] = []
	species[kind].append(Transform3D(basis.scaled(Vector3.ONE * size), p))


func _groundcover(deck: Landing, slot: int):
	# Wind-blown litter gathers by the side rails. Clear the center for landing.
	for sign_x: float in [-1., 1.]:
		var side := deck.side * sign_x
		for aft: float in [-1., 1.]:
			var bank := deck.along * aft
			var edge := deck.origin + side * rng.randf_range(2.6, 3.4) + bank * (deck.REACH - .3)
			if slot == 0 and aft < .0 and sign_x < .0:
				# The hut takes up this corner. Let ivy trail from the rear beam.
				for i in 4:
					var at := deck.along * (-deck.REAR - .05) + side * (2.17 + .38 * i)
					_put("ivy", at, bank, rng.randf_range(.48, .91), .18, -.18)
				continue
			_clump(edge, -bank, rng.randf_range(.67, 1.12))
			for i in 4:
				var at := edge + side * rng.randf_range(-.43, .41)
				_put("fern", at, -bank + side * .37, rng.randf_range(.54, 1.16), i * .19)
				_put("ivy", at + bank * .39, bank, rng.randf_range(.39, .98), i * .14 - .22, -.19)
			for i in 9:
				var at := side * rng.randf_range(2.6, 3.94) + bank * rng.randf_range(.7, 2.8)
				_put("grass", at, -side, rng.randf_range(.18, .81))
				_put("soil", at, -side, rng.randf_range(.16, .46))
				_put("tuft", at, -side, rng.randf_range(.18, .49))
		for i in 4:
			var p := side * rng.randf_range(1.13, 2.65) + deck.along * rng.randf_range(-2., 2.)
			_put("duff", p, side, rng.randf_range(.49, .79))
	if slot == 0:
		_clump(Vector3(-2.04, 0., 3.12), Vector3.RIGHT, 1.04)
		_put("fern", Vector3(-2.67, 0., -.25), Vector3.RIGHT, 1.23)


func _clump(foot: Vector3, face: Vector3, size: float):
	# Short tufts backed against a sill, with a few wisps in the lee.
	var across := face.cross(Vector3.UP)
	_put("soil", foot, face, size * .83)
	_put("grass", foot, face, size)
	_put("reed", foot + across * .069, face, size * .73)
	_put("duff", foot + face * .28, face, size * .91)
	for s in [-1., 1.]:
		var at := foot + across * rng.randf_range(.19, .43) * size * float(s)
		_put("soil", at, face, size * .42)
		_put("grass", at, face, size * rng.randf_range(.27, .68))


func _soil(tree: Sweep, deck: Landing):
	for j in 14:
		var direction := -deck.trunk.rotated(Vector3.UP, rng.randf_range(-2., 2.))
		var theta := tree.angle_at(20, direction)
		var row := rng.randf_range(13.2, 27.1)
		tree.shelter(row, theta, rng.randf_range(1.12, 2.34), .29, rng.randf_range(.57, .89))
		if j % 3 == 1:
			_put(
				"ivy",
				tree.point(row, theta),
				direction,
				rng.randf_range(.45, .94),
				rng.randf_range(-.28, .29)
			)
		_put("fern", tree.point(row + .12, theta), direction, rng.randf_range(.42, .81), .18)


func _hanging(arm: Sweep):
	# Seating roots directly on the curved bark keeps moss and grass in step.
	for i in range(4, arm.rows.size() - 3, 2):
		var width := arm.rows[i].radius
		if width < .6:
			continue
		var s := signf(rng.randf() - .5)
		var theta := s * rng.randf_range(.69, 1.03)
		var side := arm.rows[i].side * s
		var foot := arm.point(i, theta)
		arm.shelter(i, theta, minf(1.26, width), .21, .87)
		var size := rng.randf_range(.61, 1.13)
		for j in 4:
			var base := arm.point(i + rng.randf_range(-.64, .68), theta * rng.randf_range(.77, 1.08))
			_put("tuft", base + Vector3.DOWN * .02, side, rng.randf_range(.51, .96) * size)
		_put("grass", foot, side, size)
		if rng.randf() < .54:
			_put("fern", foot, side, size * 1.07, .06, -.11)
		if rng.randf() < .38:
			for strand in rng.randi_range(2, 4):
				var at := arm.point(i + .34 * strand, s * rng.randf_range(1.29, 1.56))
				var length := 1.26 if strand == 0 else rng.randf_range(.41, .86)
				_put("ivy", at, side, size * length, rng.randf_range(-.27, .25), -.21)
