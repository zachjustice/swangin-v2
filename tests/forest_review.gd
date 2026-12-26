extends SceneTree
## Tree contacts and views. --single shows the first oak, --lineup three angles per
## oak, --arena landmarks and --assets geometry counts.
## --timing measures flight. Add --canopy for leaf overdraw. --profile isolates timber,
## plants and foliage.

const Forest = preload("res://scripts/forest.gd")
const Arena = preload("res://scripts/grove.gd")
const OUTPUT := "res://../build/forest"

var anchors: Array[Vector3] = []
var camera := Camera3D.new()
var forest := Forest.new()
var failed := false
var single := false
var shots := []
var key := DirectionalLight3D.new()


func _initialize():
	run.call_deferred()


func setup():
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR if single else Environment.BG_SKY
	env.background_color = Color("687582")
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("017bd0")
	mat.sky_horizon_color = Color("76d5f9")
	mat.ground_horizon_color = Color("c9eefe")
	mat.ground_bottom_color = Color("75b6e1")
	sky.sky_material = mat
	env.sky = sky
	env.fog_enabled = not single
	env.fog_density = .004
	env.fog_light_color = Color("8cceff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9ddf0")
	env.ambient_light_energy = .48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	root.add_child(camera)
	camera.environment = env
	root.add_child(key)
	key.rotation_degrees = Vector3(-38, 148, 0)
	key.light_color = Color("ffe3b1")
	key.light_energy = 2.04
	key.shadow_enabled = true
	key.shadow_normal_bias = 1.12
	key.directional_shadow_max_distance = 66.0
	key.directional_shadow_split_1 = .125
	key.directional_shadow_split_2 = .295
	key.directional_shadow_split_3 = .545
	key.directional_shadow_fade_start = .85
	key.directional_shadow_blend_splits = true
	var fill := DirectionalLight3D.new()
	root.add_child(fill)
	fill.light_color = Color("efd8b2")
	fill.rotation_degrees = Vector3(-31, -31, 0)
	fill.light_energy = .26
	forest.follow_sun(key)
	camera.fov = 53


func run():
	if "--arena" in OS.get_cmdline_user_args():
		await arena_views()
		quit(1 if failed else 0)
		return
	single = "--single" in OS.get_cmdline_user_args() or "--lineup" in OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_usec()
	root.add_child(forest)
	forest.build(anchors,8219)
	print("Forest build ms ", (Time.get_ticks_usec() - t0) * .001)
	await physics_frame
	await physics_frame
	_check()
	if "--assets" in OS.get_cmdline_user_args():
		count_geometry()
	if DisplayServer.get_name() != "headless":
		setup()
		if "--shadows" in OS.get_cmdline_user_args():
			await shadow_cost()
		elif "--profile" in OS.get_cmdline_user_args():
			await profile()
		elif "--timing" in OS.get_cmdline_user_args():
			await benchmark()
		else:
			await capture()
	if not camera.is_inside_tree():
		camera.free()
		key.free()
	quit(1 if failed else 0)


func _check():
	if forest.get_child_count() != Arena.TRUNKS.size():
		push_error("Missing tree geometry")
		failed = true
		return
	var physics := root.world_3d.direct_space_state
	_check_trunks(physics)
	var room := PhysicsShapeQueryParameters3D.new()
	room.collision_mask = 1 | Forest.Oak.LENS_LAYER
	var footprint := CylinderShape3D.new()
	footprint.radius = .69
	footprint.height = 2.32
	room.shape = footprint
	for i in Arena.STATIONS.size():
		var p: Vector3 = Arena.STATIONS[i]
		room.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.49)
		if physics.intersect_shape(room, 1):
			push_error("Blocked start %d" % i)
			failed = true
		for j in 33:
			var reach := .0 if not j else (2.88 if i<2 else 1.02)
			var pos := p + Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 32.0) * reach
			var ray := PhysicsRayQueryParameters3D.create(
				pos + Vector3.UP * 2.35, pos + Vector3.DOWN * 1.4, 1
			)
			var hit := physics.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < .78 or absf(hit.position.y - p.y) > .43:
				push_error("Unsafe floor at landing %d, %s" % [i, pos])
				failed = true
		# Reach wood from each start without firing through a branch.
		var eye := p + Vector3.UP * 1.02
		var reachable := 0
		for point in anchors:
			if point.y < eye.y + 3. or point.distance_to(eye) > 22.:
				continue
			var ray := PhysicsRayQueryParameters3D.create(eye,point+eye.direction_to(point)*.12,1)
			var hit := physics.intersect_ray(ray)
			if hit and hit.position.distance_to(point)<.8 and hit.shape==0:
				reachable += 1
		if reachable < 3:
			push_error("Too few grips visible from start %d" % i)
			failed = true
	# Both gaps must stay open at playing height. Test the empty space
	# between the free tips and porches, including decorative twigs.
	var gap := BoxShape3D.new()
	gap.size = Vector3(11., 7., 5.)
	room.shape = gap
	for sign_z: float in [-1., 1.]:
		room.transform.origin = Vector3(1.5, 2., sign_z * 12.)
		if physics.intersect_shape(room, 1):
			push_error("Branch across the %s gap" % ("west" if sign_z>0. else "east"))
			failed = true
	# Check flexible tips at face and hand height on the turn above the fork.
	room.collision_mask = Forest.Oak.LENS_LAYER
	gap.size = Vector3(2., 3., 3.)
	room.transform.origin = Vector3(-14., 10., -.5)
	if physics.intersect_shape(room, 1):
		push_error("Branch across the climb above the fork")
		failed = true
	# A fast turn carries the climber around the far side before the descent.
	gap.size = Vector3(3., 3., 3.)
	room.transform.origin = Vector3(-18.5, 14.5, -4.)
	if physics.intersect_shape(room, 1):
		push_error("Branch across the far side of the fork")
		failed = true
	if not failed:
		print("All ", Arena.STATIONS.size(), " landings and overhead boughs passed.")


func _check_trunks(physics: PhysicsDirectSpaceState3D):
	# A coarser hull once let a manually aimed line end well short of the
	# visible trunk. Compare contact with the actual triangles used by boots.
	for i in Arena.TRUNKS.size():
		var sampled := 0
		for level: float in [-8.5, .75, 11.5]:
			var target: Vector3 = Arena.TRUNKS[i] + Vector3.UP * level
			for j in 8:
				var eye := target + Vector3.RIGHT.rotated(Vector3.UP,TAU*(j+.27)/8.) * 9.
				var hit := physics.intersect_ray(PhysicsRayQueryParameters3D.create(eye,target,1))
				if hit.is_empty() or hit.shape!=0 or not hit.collider.has_meta(&"bark"):
					continue
				sampled += 1
				var wood: TriangleMesh = hit.collider.get_meta(&"bark")
				var point: Vector3 = hit.collider.to_local(hit.position)
				var normal: Vector3 = hit.collider.global_basis.inverse() * hit.normal
				var face := wood.intersect_ray(point + normal * .02, -normal)
				if face.is_empty() or point.distance_to(face.position) > .015:
					push_error("Visible bark and collider disagree at %s" % hit.position)
					failed = true
		if sampled < 16:
			push_error("Too few clear trunk shots at oak %d" % i)
			failed = true


func count_geometry():
	var tree := forest.get_child(0)
	for item in tree.get_children():
		var mesh: ArrayMesh
		var copies := 1
		if item is MeshInstance3D:
			mesh = item.mesh
		elif item is MultiMeshInstance3D:
			copies = item.multimesh.instance_count
			mesh = item.multimesh.mesh
		else:
			continue
		var tris: int = mesh.surface_get_array_index_len(0) / 3
		if not tris:
			tris = mesh.surface_get_array_len(0) / 3
		print(
			item.name, " ×", copies, ", ", tris * copies, " triangles, shadows ", item.cast_shadow
		)


func capture():
	var folder := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(folder)
	if single:
		_isolate(0)
		var p := Vector3(-4, 11, 22)
		var limb := anchors[3]
		shots = [
			["elevation", p + Vector3(4, 3, 49), p, 59],
			["side", p + Vector3(52, 6, -6), p, 58],
			["aerial", p + Vector3(-27, 39, -29), p + Vector3.UP * 3., 56],
			["below", Vector3(6, -7, 17), Vector3(-1, -2, 24), 62],
			["trail", Vector3(4, 2.03, 27.2), Vector3(-2, .41, 22), 58],
			["trunk", Vector3(.4, 1.6, 23), Vector3(-7, 3, 27), 52],
			["limb", limb + Vector3(3, -1.3, 4.2), limb, 43],
			["branch", Vector3(5, -2.5, 11), Vector3(-.6, -3, 20), 54],
			["canopy", Vector3(4, 6, 18), Vector3(-6, 18, 24), 66],
		]
	else:
		compose()
	await _record_views(folder)
	if "--lineup" in OS.get_cmdline_user_args():
		await lineup(folder.path_join("specimens"))


func _isolate(index: int):
	for i in forest.get_child_count():
		forest.get_child(i).visible = i == index


func lineup(folder: String):
	DirAccess.make_dir_recursive_absolute(folder)
	for i in Arena.TRUNKS.size():
		_isolate(i)
		var stem: Vector3 = Arena.TRUNKS[i]
		var face := -stem.normalized()
		var side := face.cross(Vector3.UP)
		var target := stem + face * 5. + Vector3.UP * 12.
		var crown := stem + face * 4. + Vector3.UP * 15.
		var title := "oak-%02d-" % i
		shots = [
			[title + "face", target + face * 56. + side * 9. + Vector3.UP * 6., target, 58],
			[title + "side", target + side * 57. + face * 13., target, 58],
			[title + "top", crown - face * 25. - side * 22. + Vector3.UP * 53., crown, 56]
		]
		await _record_views(folder)


func compose():
	shots = [
		["start", Vector3(2.47,1.12,28.75),Vector3(0,5,10),57],
		["launch", Vector3(1,5,17),Vector3(0,5,-6),65],
		["giants", Vector3(28,6,1),Vector3(-6,6,0),64],
		["upper-route", Vector3(11,25,14),Vector3(-5,10,-9),67],
		["shelf", Vector3(6,2,13),Vector3(2,-4,16),62],
		["overlook", Vector3(29,46,5),Vector3(-3,4,.4),56],
		["pin", Vector3(1.45,.46,21.94),Vector3(1.84,.02,20.95),42],
		["edge-back", Vector3(5.41,.83,20.),Vector3(3.68,.0,20.91),45],
		["edge", Vector3(2.7,1.18,23.),Vector3(3.61,.29,25.27),58],
		["perch", Vector3(3,8,4),Vector3(-5,4,-5),65],
		["below", Vector3(0,-4,7),Vector3(1,-7,-23),62],
		["lookout", Vector3(6,3,17),Vector3(0,.4,24),65],
		["cradle", Vector3(7,-4,19),Vector3(1,-1.46,24),57],
		["walk", Vector3(2,1.62,23.41),Vector3(-3,1,24),56],
		["spur", Vector3(14,10,-2),Vector3(-4,3,0),58],
		["roost", Vector3(3,4,-16),Vector3(-2,0,-24),63],
		["gorge", Vector3(.0,-4.,.0),Vector3(18.,-15.,-35.),63],
		["buttress", Vector3(-13.,-3.1,9.8),Vector3(-37.,-21.,17.),63],
	]


func arena_views():
	var scene := Arena.new()
	root.add_child(scene)
	root.add_child(camera)
	forest.free()
	key.free()
	var folder := ProjectSettings.globalize_path(OUTPUT + "/arena")
	DirAccess.make_dir_recursive_absolute(folder)
	compose()
	await _record_views(folder)
	scene.valley.set_light(1, true)
	shots = [
		["evening", Vector3(3,5,12),Vector3(-6,3,24),54],
		["sunset", Vector3(-11,6,2),Vector3(8,6,-3),64],
	]
	await _record_views(folder)
	scene.valley.set_light(2, true)
	shots = [
		["twilight", Vector3(0,1.7,-26),Vector3(-1,5,0),63],
		["fall", Vector3(-14.,-8.3,9.8),Vector3(1.,-10.,-4.),68.]
	]
	await _record_views(folder)


func _record_views(folder: String):
	for shot in shots:
		camera.position = shot[1]
		camera.look_at(shot[2])
		camera.fov = shot[3]
		camera.reset_physics_interpolation()
		for frame in 4:
			await process_frame
			RenderingServer.force_draw(false)
		var path := folder.path_join(shot[0] + ".png")
		var img := root.get_texture().get_image()
		if img.save_png(path) != OK:
			failed = true
		print(
			shot[0],
			" ",
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			" prim ",
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" draws"
		)


func profile():
	var groups := {"wood": [], "plants": [], "leaves": []}
	for tree in forest.get_children():
		for item in tree.get_children():
			if item is MultiMeshInstance3D:
				groups.plants.append(item)
			elif item is MeshInstance3D:
				if item.name in ["Timber", "Timberwork", "Rivets", "Lashing"]:
					groups.wood.append(item)
				else:
					groups.leaves.append(item)
	for names in [
		["wood", "plants", "leaves"],
		[],
		["wood"],
		["wood", "plants"],
		["wood", "leaves"],
		["wood", "plants", "leaves"]
	]:
		key.shadow_enabled = names.size() == 3
		for group in groups:
			for instance in groups[group]:
				instance.visible = group in names
		print("Testing ", names, " shadow maps ", key.shadow_enabled)
		await benchmark(26)
		if names.size() == 3:
			key.shadow_enabled = false
			print("Testing ", names, " shadow maps off")
			await benchmark(26)


func shadow_cost():
	var views := [
		["start", Vector3(2.12, 1.7, 22.12), Vector3(-.02, .18, 0)],
		["canopy", Vector3(.3, 3.16, 14.1), Vector3(.64, -.14, 0)],
		["corner", Arena.STATIONS[5] + Vector3(-3, 1.7, 3), Vector3(.12, -.84, 0)]
	]
	var stages := [[], ["Fern", "Tuft"], ["Leaves"], ["GroveShade"]]
	var path := ProjectSettings.globalize_path(OUTPUT + "/shadows")
	DirAccess.make_dir_recursive_absolute(path)
	for i in stages.size():
		print("Disabling shadows on ", stages[i])
		for tree in forest.get_children():
			for instance in tree.get_children():
				if instance.name in stages[i]:
					instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shots = []
		for v in views:
			shots.append(
				[v[0] + "-%02d" % i, v[1], v[1] + Basis.from_euler(v[2]) * Vector3.FORWARD, 53]
			)
		await _record_views(path)
		await benchmark(28)


func benchmark(steps := 60):
	var canopy := "--canopy" in OS.get_cmdline_user_args()
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var samples := []
	var gpu := []
	var cpu := []
	var tris := []
	var draws := []
	var prev := Time.get_ticks_usec()
	var settle := 145 if steps == 60 else 39
	var frames := steps * (Arena.STATIONS.size() - 1)
	for i in settle + frames:
		var t := maxf(i - settle, 0.) / steps
		var theta := t * TAU * steps / frames
		var orbit := Vector3(sin(theta), 0., cos(theta))
		var height := 1.9 + 7.3 * pow(sin(4. * theta), 2.)
		camera.position = orbit * (21.8 - 9. * absf(sin(4. * theta))) + Vector3.UP * height
		camera.look_at(Vector3.UP * 4.4)
		if canopy:
			camera.rotate_object_local(Vector3.RIGHT, .71 + .21 * sin(3.1 * t))
		await process_frame
		await RenderingServer.frame_post_draw
		var current := Time.get_ticks_usec()
		if i >= settle:
			samples.append(float(current - prev) * .001)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			tris.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		prev = current
	print("Path samples ", frames, ", after ", settle, " warmup frames")
	print_range("Frame times (ms)", samples)
	print_range("GPU render (ms)", gpu)
	print_range("CPU render (ms)", cpu)
	print_range("Triangles", tris)
	print_range("Draws", draws)


func print_range(label: String, samples: Array):
	samples.sort()
	var n := samples.size()
	print(
		label,
		" median ",
		samples[n / 2],
		" p95 ",
		samples[floori(n * .95)],
		" p99 ",
		samples[floori(n * .99)],
		" peak ",
		samples[-1]
	)
