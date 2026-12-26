extends Node3D
## Three individually drawn oaks share the sweep, leaf and collision builders.

const Giant = preload("res://scripts/forest_giant.gd")
const Batch = preload("res://scripts/forest_mesh.gd")
const Sweep = preload("res://scripts/forest_sweep.gd")
const Landing = preload("res://scripts/forest_landing.gd")
const Garden = preload("res://scripts/forest_garden.gd")
const LENS_LAYER := 4

var slot: int
var rng := RandomNumberGenerator.new()
var bark := Batch.new()
var crown := Batch.new()
var shade := Batch.new()
var broad := Batch.new()
var faces := PackedVector3Array()
var twigs := PackedVector3Array()
var palette := 0


func build(index: int, seed_value: int, materials: Dictionary, anchors: Array[Vector3]):
	slot = index
	palette = [2, 1, 0][slot]
	position = Giant.STATIONS[slot] if slot < Giant.Site.FORK else Vector3.ZERO
	rng.seed = seed_value
	var inward: Vector3 = -Giant.TRUNKS[slot].normalized()
	var trunk := _sweep(Giant.STEMS[slot], true)
	_buttress(trunk)
	_crown(trunk, inward)
	var landing: Landing
	if slot < Giant.Site.FORK:
		var stem: Vector3 = Giant.TRUNKS[slot] - position
		var away := -stem.normalized()
		landing = Landing.new(away, position, rng.randi())
		_cradle(trunk, landing.along)
		landing.contact = materials.contact
	var limbs: Array[Sweep] = []
	for design in Giant.LIMBS[slot]:
		var arm := _sweep(design[0], false)
		limbs.append(arm)
		_root_shadow(trunk, arm)
		for knot: int in design[1]:
			# Aim a few centimetres inside a triangle. Rays exactly through
			# a shared vertex can miss both faces at an oblique angle.
			var i := knot * arm.subdivisions
			var j := arm.columns / 2
			var edge := arm.rows[i].rim[j]
			var across := arm.rows[i].rim[j + 1]
			var along := arm.rows[i + 1].rim[j]
			anchors.append(position + edge * .86 + across * .08 + along * .06)
		_sprays(arm, limbs.size() - 1)
	_understory(trunk)
	Garden.new().populate(self, trunk, landing, limbs, materials.plants, palette, seed_value, slot)
	for limb in limbs:
		limb.bake(bark, 4, .17)
		# The rendered top and the footing agree down to the last curled tip.
		limb.collide(faces, 1)
	# Extend the lowest ring into the basin without shifting the carved bark
	# or attachment points along the rest of the trunk.
	var base := trunk.rows[0]
	base.arc -= Giant.ROOT_DROP
	for j in trunk.columns:
		base.rim[j].y -= Giant.ROOT_DROP
	trunk.bake(bark, 8, .16)
	# Manual shots, sliding feet and tree jumps need the same bark contour.
	trunk.collide(faces, 1)
	_draw(materials, landing)


func _sweep(design: Array, stem: bool) -> Sweep:
	var points := []
	var radii := []
	for p: Vector4 in design:
		var y := p.y if stem else p.y - .53 * p.w
		points.append(Vector3(p.x, y, p.z) - position)
		radii.append(p.w)
	var shape := Sweep.Kind.TRUNK if stem else Sweep.Kind.LIMB
	# Geometry must not shift when the leaf or plant population changes.
	var phase := .0 if stem else fposmod(design[0].x * 1.21 + design[1].y * .48, TAU)
	if stem:
		phase = rng.randf_range(.0, TAU)
	var curve := Sweep.new(points, radii, shape, phase, 40 if stem else 24, 5 if stem else 4)
	if not stem:
		# Keep the limb broad and gently cambered underfoot. A level transverse
		# section prevents an inside corner turning into a wall on tight bends.
		for row in curve.rows:
			row.side = row.tangent.cross(Vector3.UP).normalized()
			row.up = Vector3.UP
			for j in curve.columns:
				var angle := TAU * j / curve.columns
				var c := cos(angle)
				var s := sin(angle)
				var edge := 1. + .045 * sin(row.phase + 4. * angle) + .03 * cos(row.arc * .8 + angle * 3.)
				var y := .53 * (1. - pow(absf(s), 3.8)) if c > .0 else c * .71 * edge
				row.rim[j] = row.center + (row.side * s * edge + Vector3.UP * y) * row.radius
	return curve


func _root_shadow(trunk: Sweep, arm: Sweep):
	# Let the underside of each large bough cast a cool pocket at its collar,
	# including in flat light and outside the shadow cascades.
	var foot := arm.rows[0]
	var index := 0
	var closest := INF
	for i in trunk.rows.size():
		var distance := trunk.rows[i].center.distance_squared_to(foot.center)
		if distance < closest:
			closest = distance
			index = i
	var stem := trunk.rows[index]
	if stem.center.distance_to(foot.center) > stem.radius + foot.radius:
		return
	var dir := stem.center.direction_to(arm.rows[6].center)
	var angle := trunk.angle_at(index,dir)
	trunk.shelter(index-.47,angle,foot.radius*1.61,.48,.33)
	for i in mini(10,arm.rows.size()):
		var row := arm.rows[i]
		for j in arm.columns:
			var distance := (row.rim[j] - stem.center).slide(Vector3.UP).length()
			var depth := 1.-smoothstep(stem.radius*.9,stem.radius+foot.radius,distance)
			row.light[j] *= 1.-depth*.35


func _sprays(arm: Sweep, limb: int):
	var tip := arm.rows[-1]
	var facing := tip.tangent.slide(Vector3.UP).normalized()
	# Let the low shoots and shoulder tips turn outwards. Preserve the wedge
	# of open sky between each porch and the free end of the fork.
	var away := Vector3.BACK if slot == Giant.Site.WEST else Vector3.FORWARD
	var outlying := slot != Giant.Site.FORK and limb in [2,3]
	if outlying:
		facing = (away + Vector3.RIGHT * .87).normalized()
	elif slot == Giant.Site.FORK and limb < 2:
		facing = (Vector3.RIGHT - Vector3.BACK * signf(tip.center.z) * .53).normalized()
	var spread := rng.randf_range(1.26, 2.03) * (.77 if outlying else 1.)
	var turn := .91 if outlying else 1.37
	if slot == Giant.Site.FORK and limb == 0:
		# Turn the last spray toward open air. Leave daylight all the way
		# to the west porch, even when viewed across both trees.
		facing = (Vector3.RIGHT - Vector3.BACK * .86).normalized()
		spread *= .77
		turn = .93
	# Hang the side shoots below both low catches. A shoot at eye level
	# can force a camera detour just as the climber plants on the rim.
	var low := outlying and limb == 3
	var tip_spread := spread
	if low and slot == Giant.Site.EAST:
		# The eastern tip points straight at the fork. Fan the foliage
		# either side of the landing and keep its central tuft small.
		facing = away
		turn = 1.51
		tip_spread *= .30
	_bouquet(tip.center, facing, tip_spread, 11, false)
	_bouquet(arm.rows[-3].center, -facing, tip_spread * .77, 6, true)
	for s: float in [-1., 1.]:
		var start := arm.rows[-4 if s < .0 else -2].center
		var dir := facing.rotated(Vector3.UP, s * turn)
		var rise := .83 if s < .0 else .46
		_shoot(start, dir, rng.randf_range(.53, 1.12) * spread, -.73 if low else rise)
	# Small offshoots follow bends and break the silhouette near the trunk.
	var count := 2 if arm.rows.size() > 21 else 1
	for i in count:
		var k := roundi((.31 + i * .29) * arm.rows.size())
		var sign_x := 1. if (limb + i + slot) % 2 else -1.
		# Keep the inside sprig near the stem. It used to catch the camera
		# as the climber slid past the eastern rim on a diagonal approach.
		if low and slot == Giant.Site.EAST and i == 0:
			k = roundi(.20 * arm.rows.size())
		# Keep the starting sightline to the duel on the fork open.
		if slot == Giant.Site.FORK and limb == 0 and i == 1:
			k = roundi(.73 * arm.rows.size())
			sign_x = -1.
		var point := arm.point(k, .98 * sign_x)
		var side := arm.rows[k].side * sign_x
		var dir := (side + arm.rows[k].tangent * .38).slide(Vector3.UP).normalized()
		var strength := rng.randf_range(.89, 1.71)
		# Keep the outer sprig clear of the drop beside each low bough.
		if low and i == 1:
			strength *= .33
		if slot == Giant.Site.FORK and limb < 2:
			strength *= .73
		# Leave the camera room to follow a high catch around the trunk.
		if slot == Giant.Site.FORK and limb == 4 and i == 0:
			strength *= .66
		_shoot(point - side * .21, dir, strength, rng.randf_range(.34, 1.19))
		arm.shelter(k, sign_x * 1.02, strength, .3, .93)


func _shoot(start: Vector3, facing: Vector3, scale_by: float, rise: float):
	var twist := facing.cross(Vector3.UP) * rng.randf_range(-.43, .46)
	var elbow := start + (facing * .68 + Vector3.UP * rise * .33 + twist) * scale_by
	var tip := start + (facing * 1.41 + Vector3.UP * rise) * scale_by
	var twig := Sweep.new([start, elbow, tip], [.19 * scale_by, .12 * scale_by, .016],
			Sweep.Kind.BRANCH, rng.randf_range(.0,TAU), 8, 3)
	twig.bake(bark, 2, .31)
	twig.collide(twigs, 2)
	_bouquet(elbow, facing, scale_by * .66, 6, true)
	_bouquet(tip, facing, scale_by * 1.17, 11, false)
	_bouquet(tip + Vector3.UP * scale_by * .23, facing, scale_by * .84, 7, true)


func _understory(trunk: Sweep):
	# Dense pockets of sunlit leaves frame the quieter wood below each crown.
	# Keep the handful nearest the routes close to the stem.
	for k in [12,15,18,21,23,26,28,30,32,34,35,36]:
		var row: int = k
		var phi := row * 2.37 + slot * .73
		# Nest this spray under the high bough, clear of the climb above the fork.
		if slot == Giant.Site.FORK and row == 26:
			row = 25
			phi = -.4
		# Lift the next shoot above the turn around the back of the fork.
		elif slot == Giant.Site.FORK and row == 28:
			row = 32
		var dir := Vector3(cos(phi),.0,sin(phi))
		var arc := trunk.angle_at(row, dir)
		var base := trunk.point(row, arc)
		var strength := rng.randf_range(1.93, 3.13)
		if dir.x > .38 and row < 27:
			strength *= .66
		trunk.shelter(row, arc, strength * 1.31, .33, .91)
		_shoot(base - dir * .59, dir, strength, rng.randf_range(.28, .92))
		_bouquet(base, -dir, strength * 1.19, 13, false)
		_bouquet(base + dir * .46 + Vector3.UP * strength * .24, dir, strength, 11, true)


func _collider(body: StaticBody3D, vertices: PackedVector3Array):
	var collider := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(vertices)
	collider.shape = shape
	body.add_child(collider)


func _draw(materials: Dictionary, landing: Landing = null):
	var body := StaticBody3D.new()
	body.name = "Heartwood"
	body.collision_layer = 1
	add_child(body)
	# Shape zero is living bark. Climbers can plant on it, but not on the deck or truss.
	_collider(body, faces)
	if landing:
		var deck := PackedVector3Array()
		landing.build(self, materials.timber, deck)
		_collider(body, deck)
		faces.append_array(deck)
	# Flexible tips block the camera but let climbers and hooks through.
	var limbs := StaticBody3D.new()
	limbs.name = "BranchTips"
	limbs.collision_layer = LENS_LAYER
	limbs.collision_mask = 0
	add_child(limbs)
	_collider(limbs, twigs)
	twigs.clear()
	var wood := bark.add_mesh(self, "Timber", materials.bark, 0., false)
	# Use visible bark for boot placement without changing the capsule hull.
	body.set_meta(&"bark", wood.mesh.generate_triangle_mesh())
	broad.add_mesh(self, "Leaves", materials.oak, 79.0)
	crown.add_mesh(self, "Crowns", materials.cluster, 162.0, false)
	var silhouette := MeshInstance3D.new()
	silhouette.mesh = shade.shadow_mesh(faces)
	silhouette.name = "GroveShade"
	silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	silhouette.visibility_range_end = 77.0
	add_child(silhouette)
	bark = null
	broad = null
	crown = null
	shade = null
	faces.clear()


func _buttress(trunk: Sweep):
	# Flare the root ribs with existing loops, keeping the trunk axis fixed.
	var count := 4 if slot % 3 else 5
	var phase := float(slot) * 2.41
	for i in 11:
		var ring := trunk.rows[i]
		var drop := smoothstep(11. + 3. * sin(phase), 48., -ring.center.y)
		for j in trunk.columns:
			var phi := TAU * j / trunk.columns + .19 * sin(.39 * i + phase)
			var wave := phi * count + phase + .66 * sin(phi * 2. + phase)
			var ridge := pow(.5 + .5 * cos(wave), 1.78)
			var reach := (.17 + (.81 + .22 * sin(phi + phase)) * ridge) * drop
			var spoke := ring.rim[j] - ring.center
			ring.rim[j] += spoke * reach
			ring.light[j] *= 1. - .31 * drop * (1. - ridge)


func _cradle(trunk: Sweep, forward: Vector3):
	# The rear of each porch sits on a rising crook. Keep the entire forward
	# half clear underneath so a low catch has headroom to swing back out.
	var back := -forward
	# The blue trunk is closer. Bring its crook out under the rim so a
	# climber rides around the edge instead of wedging against the trunk.
	var reach := .4 if slot == Giant.Site.EAST else .0
	var branch := Sweep.new([
		trunk.rows[12].center,
		trunk.rows[15].center + Vector3.RIGHT * 1.73,
		back * (2.6 + reach) + Vector3(-4.1,-4.68,0.),
		back * (2.1 + reach) + Vector3(-1.1,-2.73,0.),
		back * 1.96 + Vector3(1.85,-1.61,0.),
		back * 2.23 + Vector3(3.57,-.62,0.)
	], [2.13, 2.48, 1.83, 1.36, .67, .13], Sweep.Kind.ROOT, slot + .52, 20, 4)
	branch.bake(bark, 4, .23)
	branch.collide(faces, 1)


func _crown(trunk: Sweep, away: Vector3):
	var phase := rng.randf_range(0, TAU)
	for i in 9:
		var angle := phase + 2.4 * i
		var dir := Vector3(cos(angle), 0, sin(angle))
		var side := dir.cross(Vector3.UP)
		var start := trunk.rows[37 + i].center
		var length := rng.randf_range(8.5, 13.0) - i * .18
		if dir.dot(away) > .57:
			length *= .73
		var twist := rng.randf_range(-1.89, 1.36)
		var height := rng.randf_range(4.02, 6.83)
		var tip := start + dir * length + Vector3.UP * height + side * twist
		var path := [
			start,
			start + dir * length * .24 + Vector3.UP * height * .38 + side * .45,
			start + dir * length * .56 + Vector3.UP * height * .51 + side * twist,
			start + dir * length * .8 + Vector3.UP * height * .81 + side * twist * 1.36,
			tip,
		]
		var major := Sweep.new(path, [1.28, .89, .64, .32, .06], Sweep.Kind.BRANCH, angle, 12, 3)
		major.bake(bark, 2, .19)
		major.collide(faces, 2)
		_bouquet(tip, dir, 3.11, 9, false)
		_bouquet(major.rows[9].center, dir, 2.61, 6, true)
		for j in 3:
			var p := major.rows[5 + 2 * j].center
			var orientation := (dir * .35 + side * (1.0 if j % 2 else -1.0)).normalized()
			var end := (
				p
				+ orientation * rng.randf_range(2.36, 4.63)
				+ Vector3.UP * rng.randf_range(.91, 2.18)
			)
			var twig := Sweep.new(
				[p, p.lerp(end, .57) - Vector3.UP * .31, end],
				[.39, .24, .024],
				Sweep.Kind.BRANCH,
				angle,
				6,
				2
			)
			twig.bake(bark, 2, .26)
			twig.collide(twigs, 2)
			_bouquet(end, orientation, 2.82, 8, false)
	for j in 5:
		var dir := away.rotated(Vector3.UP, TAU * j / 5)
		_bouquet(trunk.rows[46 + j % 4].center + dir, dir, 3.7, 8, false)


func _bouquet(base: Vector3, facing: Vector3, scale_by: float, number: int, close: bool):
	# Curve the spray and vary tip angles to preserve volume from every view.
	var target := broad if close else crown
	var tint := rng.randf_range(.04, .34)
	var exposure := smoothstep(9., 20., base.y)
	var branch_align := .025 if close else .14
	var bright := 1.41 if close else .97
	var thin_crown := base.y > 21.
	# Keep the foliage on the low western return compact. Its tip sits below
	# the western shoulder and should stay distinct from above.
	if slot == Giant.Site.WEST and base.y < .0 and base.x > 2.:
		scale_by *= .69
	for j in number:
		var around := TAU * j / number + rng.randf_range(-.43, .43)
		var radial := (facing.rotated(Vector3.UP, around) + facing * .36).normalized()
		var spread := radial.cross(Vector3.UP).normalized()
		var size := scale_by * rng.randf_range(.76, 1.34)
		var climb := rng.randf_range(-.87, 1.15)
		if j % 4 == 0:
			climb = -1.21 + tint
		var tilt := rng.randf_range(-.74, .72)
		var axis := radial * cos(climb) + Vector3.UP * sin(climb)
		var up := Vector3.UP * cos(climb) - radial * sin(climb)
		var light := clampf(
			.55 * smoothstep(-.85, .61, climb) + .45 * exposure + tint * .29, 0., 1.
		)
		var color := Color(.113, .152, .059).lerp(Color(.63, .68, .33), light)
		if palette == 1:
			color *= Color(.75, .91, 1.04)
		elif palette == 2:
			color = color.lerp(Color(.57, .53, .19), light * .36)
		var span := rng.randf_range(.95, 1.42)
		# Move interior cards to the silhouette. Trim after sampling to preserve nearby placements.
		if thin_crown and radial.dot(facing) < -.89:
			continue
		if not close and j % 2 == 0:
			_leaf_shadow(base, axis, spread, up, size, tilt)
		var rows := 4 if close else 3
		for row in rows:
			var t := float(row) / (rows - 1)
			var curve := sin(t * PI) * .21
			for col in 3:
				var u := (col - 1) * .5
				var p := axis * (t - .12) + spread * ((u + branch_align * (1. - t)) * span)
				p += up * (curve + u * tilt * (.47 + t * .62) - .48 * u * u)
				var normal := (axis * (-.64 * cos(PI * t)) + up + spread * (u - tilt)).normalized()
				var paint := color * (.58 + (.47 + .13 * light) * t) * bright
				paint.a = t
				target.vertex(base + p * size, normal, paint, Vector2(u + .5, 1.0 - t))
		target.grid(rows, 3)


func _leaf_shadow(
	base: Vector3, axis: Vector3, side: Vector3, up: Vector3, size: float, tilt: float
):
	# Use opaque sprays across four shadow cascades. Animate cutout shadows only nearby.
	for sign_x in [-1., 1.]:
		var direction: Vector3 = axis * (.69 + .16 * sign_x) + side * .38 * sign_x
		var across: Vector3 = side * .27 - axis * .14 * sign_x
		for j in 4:
			var t := j / 3.
			var p: Vector3 = direction * t + up * (.12 + .19 * sin(PI * t) + tilt * sign_x * .18)
			var width := 1. if j == 1 else (.74 if j == 2 else .14)
			for s in [-1., 1.]:
				shade.vertex(base + (p + across * width * s) * size, up, Color.WHITE)
		shade.grid(4, 2)
