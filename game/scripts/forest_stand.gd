extends RefCounted

const Giant = preload("res://scripts/forest_giant.gd")

enum Limb { LANDING, BOUGH, FORK }
const RADII := [
	[3.06, 2.54, 2.26, 2.17, 2.07, 1.1, .08],
	[3.06, 2.54, 2.26, 1.72, 1.19, .61, .08],
	[1.72, 1.51, 1.26, 1.04, .79, .43, .06]
]
const TRUNKS := Giant.TRUNKS + [
	Vector3(26,0,-.5), Vector3(58,0,-.5), Vector3(42,0,39),
	Vector3(8,0,57), Vector3(-39,0,43), Vector3(-58,0,-.5),
	Vector3(-44,0,-38), Vector3(6,0,-58), Vector3(39,0,-43)
]
const PERCHES := [
	Vector3(29,2,-10), Vector3(42,0,10), Vector3(27,3,31),
	Vector3(2.5,2.25,40), Vector3(-26,2,29), Vector3(-37,3,1),
	Vector3(-26,1,-27), Vector3(-3,0,-45), Vector3(25,1,-33)
]
const BOUGHS := [
	[Vector3(14,15.5,20.6), Vector3(26,19,-24), Vector3(38,24,4), Vector3(31,14,14.8)],
	[Vector3(42,17,-12), Vector3(53,21,20), Vector3(69,25,-9), Vector3(39,15,0)],
	[Vector3(39,15,19), Vector3(20,19,36), Vector3(56,24,31), Vector3(30,16,23)],
	[Vector3(-1,17,37), Vector3(25,15,51), Vector3(-10,24,61), Vector3(-13,14,44)],
	[Vector3(-18,16,40), Vector3(-34,20,25), Vector3(-51,23,51), Vector3(-28,15,47)],
	[Vector3(-44,18,15), Vector3(-47,15,-18), Vector3(-67,25,11), Vector3(-34,17,9)],
	[Vector3(-28,17,-23), Vector3(-24,21,-43), Vector3(-56,14,-25), Vector3(-38,16,-16)],
	[Vector3(-2,15,-38), Vector3(-13,21,-54), Vector3(22,18,-48), Vector3(11,19,-39)],
	[Vector3(34,19,-24), Vector3(19,16,-33), Vector3(55,22,-36), Vector3(45,17,-23)]
]

var stem: Array[Vector4] = []
var limbs := []
var rng := RandomNumberGenerator.new()


func _init(slot: int, seed_value: int):
	if slot < Giant.TRUNKS.size():
		stem.assign(Giant.STEMS[slot])
		limbs = Giant.LIMBS[slot]
		return
	var index := slot - Giant.TRUNKS.size()
	rng.seed = seed_value
	_grow(TRUNKS[slot])
	_limb(_foot(PERCHES[index].y), PERCHES[index], Limb.LANDING, [4])
	var targets: Array = BOUGHS[index]
	for i in 3:
		var crossing := index == 0 and i < 2
		var base := _foot(targets[i].y + (2. if crossing else .0))
		var arm := _limb(base, targets[i], Limb.BOUGH, [4] if crossing else [2,3,4])
		if i == 0:
			var elbow: Vector3 = arm[2]
			_limb(elbow - Vector3.UP * .35, targets[3], Limb.FORK, [2,3,4])


static func _knot(at: Vector3, width: float) -> Vector4:
	return Vector4(at.x, at.y, at.z, width)


func _grow(base: Vector3):
	var lean := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(0., TAU))
	var across := lean.cross(Vector3.UP)
	var flare := rng.randf_range(.74, 1.06)
	var lift := rng.randf_range(.89, 1.19)
	var offset := rng.randf_range(-2.7, 2.7)
	var levels := [-72., -34., -18., -7., 0., 7., 14., 20., 26., 32., 37.]
	var sizes := [9., 7.5, 5.8, 4.7, 4.14, 3.63, 3.04, 2.59, 1.98, 1.21, .11]
	for i in levels.size():
		var y: float = levels[i]
		var curve := sin(y * .24) * (1.2 + offset * .28)
		var point := base + Vector3.UP * (y * lift if y > 0. else y)
		point += lean * (y * .115 + curve) + across * offset * sin(y * .16)
		stem.append(_knot(point, sizes[i] * flare))


func _foot(height: float) -> Vector3:
	height -= rng.randf_range(4., 8.)
	for i in range(1, stem.size()):
		var a: Vector4 = stem[i - 1]
		var b: Vector4 = stem[i]
		if b.y >= height:
			var p := a.lerp(b, inverse_lerp(a.y, b.y, height))
			return Vector3(p.x, p.y, p.z)
	return Vector3.INF


func _limb(start: Vector3, end: Vector3, kind: Limb, anchor_hints: Array) -> Array:
	var forward := (end - start).slide(Vector3.UP).normalized()
	var across := forward.cross(Vector3.UP)
	var turn := 1. if rng.randf() < .5 else -1.
	var bend := across * turn * rng.randf_range(1.35, 3.45)
	var rise := rng.randf_range(-1.5, 2.3) if kind != Limb.LANDING else .0
	var split := .52 + .085 * sin(end.x + end.z)
	var shoulder := start.lerp(end, split * .5) + bend * .54 + Vector3.UP * (1.3 - .45 * rise)
	var elbow := start.lerp(end, split) + bend + Vector3.UP * (1.6 + rise)
	var reach := end.lerp(elbow, .46) - bend * .36 + Vector3.UP * rise
	if kind == Limb.LANDING:
		reach.y = end.y - .13
	var tip := end + forward * rng.randf_range(3.5, 6.2) + bend * rng.randf_range(-1.2, 1.2)
	tip.y += rng.randf_range(.9, 4.8)
	var crook := end.lerp(tip, .59) - Vector3.UP * (.7 + rise * .37) + bend * .27
	if kind == Limb.LANDING:
		crook.y = end.y + .18
		tip.y = lerpf(end.y, tip.y, .4)
	var path := [start, shoulder, elbow, reach, end, crook, tip]
	var knots: Array[Vector4] = []
	for i in path.size():
		knots.append(_knot(path[i], RADII[kind][i]))
	limbs.append([knots, anchor_hints, kind])
	return path
