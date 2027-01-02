extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const Mode := Canopy.Duel.Climber.SurfaceGrip.Mode
const RopeContact := Canopy.Duel.Climber.RopeContact
const SwingPath := preload("res://scripts/swing_path.gd")
const SunreachPass := preload("res://scripts/sunreach_pass.gd")
var world: Canopy
var arena: Canopy.Sunreach
var hero: Canopy.Duel.Climber
var pad: Playback
var failures := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error("Sunreach "+label)


func layout():
	var wood := arena.timber
	var body := arena.forest.get_node("Heartwood") as StaticBody3D
	var shape := body.get_child(0).shape as ConcavePolygonShape3D
	expect(wood.global_transform.is_equal_approx(body.global_transform),"wood and contact frames")
	expect(wood.mesh.get_faces()==shape.get_faces(),"wood and contact triangles")
	expect(not wood.get_parent().get_node("LeafVolume").visible,"bare review")
	for part in ["Branchlets","Twigs"]:
		expect(wood.get_parent().get_node(part).is_visible_in_tree(),"missing "+part)
	expect(arena.spawn_points.size()==arena.PERCHES.size(),"perch count")
	expect(arena.anchors.size()==arena.ANCHOR_HINTS.size()+arena.OAK_LIMBS.size(),"anchor count")
	expect(not arena.needs_reset(Vector3(-147,-29,25)),"outside swing room")
	expect(arena.needs_reset(Vector3(-20,-76,-30)),"fall reset")
	for spot in arena.spawn_points:
		var hit := world.session._ray(spot+Vector3.UP*.5,spot-Vector3.UP*.5)
		expect(hit and hit.collider==body and hit.position.distance_to(spot)<.01 and hit.normal.y>.75,
				"unsupported perch "+str(spot))
	for angle: float in [26.565,45.,206.565,225.]:
		var along := Vector3(sin(deg_to_rad(angle)),0,cos(deg_to_rad(angle)))
		for side: float in [-1.,.0,1.]:
			var start := Vector3(-21.8,3.,0.)+Vector3.UP.cross(along)*side-along*14.
			expect(not hero.test_move(Transform3D(Basis.IDENTITY,start),along*28.),"hollow at "+str(angle))


func tree_span(tree: Node, direction: Vector3) -> Vector3:
	var span := Vector3(-INF,INF,-INF)
	for label in ["Heartwood","Branchlets","Twigs","Foliage","LeafShadows","LeafVolume"]:
		var part := tree.get_node(label) as MeshInstance3D
		var points: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in part.global_transform*points:
			span.x = maxf(span.x,direction.dot(point))
			span.y = minf(span.y,point.y)
			span.z = maxf(span.z,point.y)
	return span


func redwood():
	var neighbor := arena.forest.get_node("Redwood") as Node3D
	var trunk := neighbor.get_node("Heartwood") as MeshInstance3D
	var body := arena.forest.get_node("RedwoodBark") as StaticBody3D
	var shape := body.get_child(0).shape as ConcavePolygonShape3D
	expect(trunk.global_transform.is_equal_approx(body.global_transform),"redwood contact frame")
	expect(trunk.mesh.get_faces()==shape.get_faces(),"redwood contact triangles")
	for label in ["Branchlets","Twigs","Foliage","LeafShadows"]:
		var part := neighbor.get_node(label) as MeshInstance3D
		expect(part.get_instance_shader_parameter(&"part_for_camera")==false,"redwood camera clearance "+label)
	var direction := (neighbor.global_position-Vector3(-21,0,0)).normalized()
	var first := tree_span(arena.timber.get_parent(),direction)
	var second := tree_span(neighbor,-direction)
	var gap := -second.x-first.x
	expect(gap>1.,"wind clearance "+str(gap))
	expect(absf((first.z-first.y)-(second.z-second.y))<5.,"similar tree heights")
	var center := neighbor.global_position
	var start := center+Vector3(19,-12,0)
	var hit := world.session._ray(start,center)
	var rope := arena.rope_surface.intersect_segment(start,center)
	expect(hit and hit.collider==body and rope and hit.position.distance_to(rope.position)<.01,
			"redwood rope contact")
	expect(hit and world.session.bark_anchor(start,hit.position).is_finite(),"redwood anchor")
	expect(not arena.needs_reset(center+direction*60.),"room beyond redwood")
	expect(arena.needs_reset(center+direction*130.) and arena.needs_reset(center+Vector3.DOWN*65.),
			"redwood reset")


func live_oak():
	var tree := arena.forest.get_node("LiveOak") as Node3D
	var trunk := tree.get_node("Heartwood") as MeshInstance3D
	var body := arena.forest.get_node("LiveOakBark") as StaticBody3D
	var shape := body.get_child(0).shape as ConcavePolygonShape3D
	expect(trunk.global_transform.is_equal_approx(body.global_transform),"oak contact frame")
	expect(trunk.mesh.get_faces()==shape.get_faces(),"oak contact triangles")
	var edge := tree_span(tree,Vector3.RIGHT)
	var west := tree_span(arena.timber.get_parent(),Vector3.LEFT)
	expect(-west.x-edge.x>1.,"oak wind clearance "+str(-west.x-edge.x))
	expect(absf(edge.y-west.y)<1.,"oak roots")
	expect(not arena.needs_reset(tree.position+Vector3.LEFT*119.),"oak swing room")
	expect(arena.needs_reset(tree.position+Vector3.LEFT*145.),"oak reset")
	for anchor in arena.oak_hooks:
		var start := anchor-Vector3.UP*5.
		var end := anchor+Vector3.UP
		var rope := arena.rope_surface.intersect_segment(start,end)
		var hit := world.session._ray(start,end)
		expect(hit and hit.collider==body and rope and rope.position.distance_to(anchor)<.01
				and hit.position.distance_to(anchor)<.01,"oak anchor "+str(anchor))


func oak_crossing(start: Vector3, yaw: float, release: int, target: Vector3):
	world.start(false)
	hero.spawn(start)
	world.camera.start(false)
	world.camera.yaw = yaw
	world.camera.pitch = .14
	await ticks(30)
	var landed := false
	for i in 270:
		if i==2:
			pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
			pad.press(KEY_W)
		if i==release:
			pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
			pad.key(KEY_W,true)
		await physics_frame
		if i==8:
			expect(hero.hooked,"oak cast from "+str(start))
		if i>20 and (hero.bends.fixed>.1 or (i<=release and hero.grounded) or hero.is_on_wall() or hero.is_on_ceiling()):
			expect(false,"oak swing obstructed at "+str(hero.position))
			break
		if i>release and hero.grounded:
			var floor_hit := world.session._ray(hero.chest(),hero.position-Vector3.UP)
			landed = floor_hit and floor_hit.collider==arena.forest.get_node("LiveOakBark") \
					and hero.position.distance_to(arena.LIVE_OAK+target)<5.
			break
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	pad.key(KEY_W,false)
	expect(landed,"oak landing near "+str(target))


func marker_checks():
	var branches: Dictionary = arena.BOUGHS.data.duplicate(true)
	var hints := arena.ANCHOR_HINTS.duplicate()
	var crest: Array = branches.Crest
	var graze: Array
	for knot: Array in crest:
		if knot.size()>4 and knot[4]=="graze":
			graze = knot
	crest.append(graze)
	expect(arena.resolve_markers(branches,hints)=="Duplicate marker Crest/graze","duplicate graze")
	crest.pop_back()
	graze[4] = "absent"
	expect(arena.resolve_markers(branches,hints)=="Missing hint Crest/graze","missing graze")
	graze[4] = "graze"
	var original := arena.catches[arena.GRAZE]
	var rook := graze.duplicate()
	rook[0] = -34
	rook[2] = -5
	var index := crest.find(graze)
	crest[index] = rook
	expect(arena.resolve_markers(branches,hints)=="Unreachable hint Crest/graze","reject Rook wood")
	crest[index] = graze
	var shift := Vector3(200,0,0)
	for knot: Array in crest:
		knot[0] += shift.x
	expect(arena.resolve_markers(branches,hints)=="Unreachable hint Crest/graze","detached graze")
	expect(arena.catches[arena.GRAZE]==original,"invalid markers preserve previous layout")
	var faces := arena.timber.mesh.get_faces()
	var moved := PackedVector3Array()
	for i in range(0,faces.size(),3):
		if faces[i].distance_to(original)<18.:
			for j in 3:
				moved.append(faces[i+j]+shift)
	faces.append_array(moved)
	var surface := arena.bark
	arena.bark = TriangleMesh.new()
	arena.bark.create_from_faces(faces)
	expect(arena.resolve_markers(branches,hints).is_empty(),"moved Crest")
	expect(arena.catches[arena.GRAZE].distance_to(original+shift)<.001,"graze follows Crest")
	arena.bark = surface
	expect(arena.resolve_markers(arena.BOUGHS.data,hints).is_empty(),"restore original layout")


func reordered_crossing():
	var hints := arena.ANCHOR_HINTS.duplicate()
	hints.reverse()
	hints.push_front("Beacon/high")
	expect(arena.resolve_markers(arena.BOUGHS.data,hints).is_empty(),"insert and reorder")
	expect(arena.anchors.size()==hints.size()+arena.OAK_LIMBS.size() and arena.anchors[0]==arena.catches["Beacon/high"],"new hint")
	await crossing(false)
	graze_high_limb()
	expect(arena.resolve_markers(arena.BOUGHS.data,arena.ANCHOR_HINTS).is_empty(),"restore hints")


func crossing(reverse: bool):
	world.start(false)
	if reverse:
		hero.spawn(arena.footholds[arena.NORTH]+Vector3.UP*.07)
		world.camera.start(false)
		world.camera.yaw = PI
		world.camera.pitch = .14
	for i in 24:
		await physics_frame
	var landed := -1
	for i in 300:
		if i==0:
			pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
			pad.press(KEY_W)
		if i==96:
			pad.press(KEY_W)
		if i==207:
			pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
			pad.key(KEY_W,true)
		await physics_frame
		if i==2 or i==98:
			var key := arena.CAST if (i==2)!=reverse else arena.TRANSFER
			var baseline := Vector3(0,16.7802,13.6) if key==arena.CAST else Vector3(0,16.92106,-12.55)
			expect(hero.hooked and hero.swing_pivot.distance_to(arena.catches[key])<.01,"catch "+key)
			expect(hero.swing_pivot.distance_to(baseline)<.01,"baseline "+key)
		if hero.hooked:
			var hit := world.session._ray(hero.chest(),hero.swing_pivot)
			expect(not hit or hit.position.distance_to(hero.swing_pivot)<.13,"rope through wood")
		expect(world.session._view_ray(world.camera.position,hero.chest()).is_empty(),"hidden ranger")
		if i>207 and landed<0 and hero.grounded:
			landed = i
			var landing := arena.SOUTH if reverse else arena.NORTH
			var baseline := Vector3(0,3.386,36.702) if reverse else Vector3(0,3.385,-28.215)
			expect(hero.position.distance_to(arena.footholds[landing])<8.,"land on "+landing)
			expect(i==(262 if reverse else 237) and hero.position.distance_to(baseline)<.05,"baseline "+landing)
		if landed>=0 and i>=landed+8:
			break
	pad.key(KEY_W,false)
	var distance := hero.position.z*(1. if reverse else -1.)
	expect(landed>=0 and hero.grounded and distance>20. and hero.velocity.length()>9.,
			"running landing "+str(hero.position))


func check_wrap(point: Vector3, swing_pivot: Vector3, bends: RopeContact):
	var paid := .0
	for j in range(bends.points.size(),-1,-1):
		var target := swing_pivot if j==bends.points.size() else bends.points[j]
		var hit := world.session._ray(point,target)
		expect(not hit or hit.position.distance_to(target)<RopeContact.WIDTH+.001,"rope cuts through limb")
		if j<bends.points.size():
			paid += point.distance_to(target)
		point = target
	expect(is_equal_approx(paid,bends.fixed),"incorrect paid length")


func graze_high_limb():
	var chest := Vector3(17.64,31.51,-2.19)+hero.CHEST_OFFSET
	var next := chest+Vector3(-.08,.32,-.19)
	var target_anchor: Vector3 = arena.catches[arena.GRAZE]
	var bends := RopeContact.new()
	bends.surface = arena.bark
	bends.advance(chest,next,target_anchor,chest.distance_to(target_anchor),.0)
	expect(bends.fixed>.0 and bends.current_anchor(bends.swing_pivot)==target_anchor,"lost current anchor at glancing contact")
	check_wrap(next,bends.swing_pivot,bends)


func swing_around_limb():
	world.start(false)
	for i in 24:
		await physics_frame
	pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
	pad.press(KEY_T)
	var first := Vector3.ZERO
	var bent := 0
	for i in 99:
		await physics_frame
		if i==0:
			first = hero.current_anchor()
		expect(hero.hooked and hero.current_anchor()==first,"current anchor moved")
		check_wrap(hero.chest(),hero.swing_pivot,hero.bends)
		if hero.bends.fixed>.0:
			bent += 1
			expect(hero.swing_pivot!=hero.current_anchor(),"a rope bend should move the swing pivot")
			expect(hero.near_anchor_or_pivot(first,.8),"lost original anchor on wrap")
			expect(world.rigs[0]._handoff==1.,"changed hands on wrap")
			expect(hero.rope_length+hero.bends.fixed<=hero.MAX_ROPE+.001,"overextended rope")
	expect(bent>15,"missing wrap")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	await physics_frame
	expect(not hero.hooked and hero.bends.points.is_empty() and hero.bends.fixed==.0,"release wrap")
	await fatal_retry(first+Vector3.UP*2.2,"wrapped anchor")


func wrapped_prediction():
	world.start(false)
	hero.spawn(arena.spawn_points[7]+Vector3.UP*.07)
	world.camera.start(false)
	world.camera.yaw = deg_to_rad(96.)
	world.camera.pitch = deg_to_rad(7.)
	for i in 24:
		await physics_frame
	for i in 100:
		if i==0:
			pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
			pad.press(KEY_W)
		if i==91:
			pad.press(KEY_W)
		await physics_frame
	var path := SwingPath.predict(hero,.0,-INF,Vector3.ZERO,world.camera)
	expect(path.points.size()>=31 and hero.bends.points.is_empty(),"unexpected start of bend")
	for i in 90:
		await physics_frame
	expect(hero.bends.points.size()>=2,"missing bends")
	expect(hero.chest().distance_to(path.points[-1])<.025,"prediction on wrapped line")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)


func climb_prediction():
	world.start(false)
	for i in 24:
		await physics_frame
	var expected := 0
	for i in 286:
		match i:
			5: pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
			17: pad.press(KEY_W)
			132: pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
			151: pad.key(KEY_W,true)
			186: pad.press(KEY_SPACE)
			244: pad.key(KEY_W,false)
			245:
				var path := SwingPath.predict(hero,.0,-INF,Vector3.ZERO,world.camera)
				expect(path.climbable and not world.trace.blocked,"catchable wall reported as a miss")
				expected = i+path.contact_tick
		if hero.grip.mode!=Mode.FREE:
			expect(hero.grip.mode==Mode.WALL and absi(i-expected)<=1,"wall catch timing")
			return
		await physics_frame
	expect(false,"missed predicted wall")


func thread_hollow():
	world.start(false)
	for i in 24:
		await physics_frame
	var crossed := false
	for i in 208:
		match i:
			0:
				pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
				pad.press(KEY_Z)
			99,160: pad.press(KEY_W)
		await physics_frame
		if i in [98,159]:
			expect(world.session.recast_target_anchor.is_finite(),"hidden transfer")
		if absf(hero.position.z)<1. and absf(hero.position.x+21.8)<2.:
			crossed = true
		if i>30:
			expect(hero.hooked and not hero.grounded and not hero.is_on_wall(),"interrupted hollow swing")
			expect(world.camera.hero_visible and world.session._view_ray(world.camera.position,hero.chest()).is_empty(),
					"hidden in the hollow")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	expect(crossed and hero.position.z< -12. and hero.velocity.length()>14.,"hollow exit "+str(hero.position))


func uphill_landing():
	world.start(false)
	hero.spawn(arena.footholds[arena.NORTH]+Vector3.UP*.07)
	world.camera.start(false)
	world.camera.yaw = PI
	world.camera.pitch = deg_to_rad(8.)
	for i in 60:
		await physics_frame
	var landed := false
	for i in 235:
		match i:
			0: pad.key(KEY_W,true)
			6:
				pad.key(KEY_W,false)
				pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
				pad.press(KEY_W)
			92: pad.press(KEY_W)
			192:
				pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
				pad.key(KEY_W,true)
		var dust := world.impacts._index
		await physics_frame
		if i>192 and hero.grounded:
			var rig := world.rigs[0]
			var sole := rig.landing_sole()
			expect(hero.get_floor_normal().y<.82 and hero.velocity.y>.0,"rising into the slope")
			expect(world.impacts._index==dust,"dust before the boot")
			expect(sole.is_finite(),"uphill step")
			if sole.is_finite():
				var hit := world.session._ray(sole+Vector3.UP*.35,sole-Vector3.UP*.35)
				expect(hit and sole.distance_to(hit.position)<.025,"toe at the bark")
				await physics_frame
				expect(world.impacts._index!=dust and sole.distance_to(world.impacts._bursts[dust].position)<.09,
						"dust at the planted toe")
			landed = true
			break
	pad.key(KEY_W,false)
	expect(landed,"missed the uphill landing")


func hollow_rim():
	world.start(false)
	hero.spawn(Vector3(-19.46414,1.760843,-8.855464))
	hero.grip.mode = Mode.WALL
	hero.grip.normal = Vector3(-.109135,0,-.994027).normalized()
	pad.key(KEY_W,true)
	for i in 35:
		await physics_frame
	expect(hero.position.y>4. and hero.grip.mode==Mode.WALL,"lost the curved rim")
	hero.spawn(Vector3(-25.92177,10.14065,-3.623492))
	hero.grip.mode = Mode.WALL
	hero.grip.normal = Vector3(.90262,0,-.430439).normalized()
	for i in 12:
		await physics_frame
	expect(hero.grip.blocked and hero.position.y<10.2,"missed the overhead limb")
	pad.key(KEY_W,false)
	pad.key(KEY_A,true)
	var start := hero.position
	for i in 30:
		await physics_frame
	pad.key(KEY_A,false)
	expect(hero.grip.mode==Mode.WALL and hero.position.z-start.z>1.5,"stuck under the arch")


func ticks(count: int):
	for i in count:
		await physics_frame


func return_swing():
	world.start(false)
	await ticks(60)
	var flight := SunreachPass.new(root,world)
	var outside := false
	var landed := false
	var restored := func(_index: int): expect(false,"reset during the return swing")
	world.session.restored.connect(restored)
	for i in SunreachPass.FRAMES:
		flight.circuit(i)
		await physics_frame
		if hero.dead:
			expect(false,"fell during the return swing")
			break
		outside = outside or (hero.position.x>20. and hero.position.z< -28.)
		if outside and hero.grounded and not landed:
			landed = true
			expect(hero.position.distance_to(arena.footholds[arena.SOUTH])<10. and hero.velocity.length()>9.,
					"missed the running landing on the starting limb")
	world.session.restored.disconnect(restored)
	expect(landed and hero.grounded and hero.position.distance_to(arena.footholds[arena.SOUTH])<10.,
			"missed the return swing from open sky")


func run_both_ways(a: Vector3, b: Vector3, label: String):
	for from: Vector3 in [a,b]:
		world.start(false)
		var floor_hit := world.session._ray(from,from-Vector3.UP*12.)
		if not floor_hit:
			expect(false,"missing wood at "+str(from))
			return
		var span := (b-a).slide(Vector3.UP)
		var heading := span.normalized()*(1. if from==a else -1.)
		hero.spawn(floor_hit.position)
		world.camera.start(false)
		world.camera.yaw = atan2(-heading.x,-heading.z)
		await ticks(16)
		var start := hero.position
		var crossed := false
		pad.key(KEY_W,true)
		for i in 80:
			await physics_frame
			if not hero.grounded or hero.grip.mode!=Mode.FREE:
				break
			if (hero.position-start).dot(heading)>=span.length()-.18:
				crossed = hero.velocity.length()>9.
				break
		pad.key(KEY_W,false)
		expect(crossed,"broken stride along %s from %s at %s"%[label,from,hero.position])


func running_surfaces():
	await run_both_ways(Vector3(-16.55,4.,14.5),Vector3(-12.96,6.,21.47),"the hollow")
	var fork := Vector3(-13,38,4)
	await run_both_ways(fork,Vector3(-10.8,38,-5.5),"Arch")
	await run_both_ways(fork,Vector3(-11,38,10),"Window")
	await run_both_ways(fork,Vector3(-5,38,5),"Spindle")


func start_climb(at: Vector3, out: Vector3, yaw: float):
	world.start(false)
	hero.spawn(at-Vector3.UP*.03)
	hero.grip.mode = Mode.WALL
	hero.grip.normal = out.normalized()
	world.camera.start(false)
	world.camera.yaw = deg_to_rad(yaw)
	await ticks(12)


func climb_fork(at: Vector3, out: Vector3, yaw: float, height: float, label: String):
	await start_climb(at,out,yaw)
	pad.key(KEY_W,true)
	var stopped := 0
	var reached := false
	var rig := world.rigs[0]
	for i in 200:
		var start := hero.position
		var walking := hero.grounded
		var shoulder := rig.to_global(rig._frames[rig._bones.ArmR].origin)
		var wrist := rig.to_global(rig._frames[rig._bones.HandR].origin)
		var left := rig.to_global(rig._frames[rig._bones.HandL].origin)
		await physics_frame
		if walking and hero.grip.low_step(hero):
			expect(shoulder.distance_to(rig.to_global(rig._frames[rig._bones.ArmR].origin))<.25,"shoulder jumped at "+label)
			expect(wrist.distance_to(rig.to_global(rig._frames[rig._bones.HandR].origin))<.38,"hand jumped at "+label)
		if hero.grip.mode==Mode.MANTLE and hero.grip.progress>.0:
			expect(left.distance_to(rig.to_global(rig._frames[rig._bones.HandL].origin))<.48,"arm flipped at "+label)
		stopped = stopped+1 if hero.position.distance_to(start)<.004 else 0
		if stopped>10 or hero.grip.blocked or (hero.grip.mode==Mode.FREE and not hero.grounded):
			break
		if hero.grounded and hero.position.y>height:
			reached = true
			break
	pad.key(KEY_W,false)
	expect(reached,"%s stopped at %s"%[label,hero.position])


func pull_up():
	var rig := world.rigs[0]
	var started := false
	pad.key(KEY_W,true)
	for i in 24:
		var left := rig.to_global(rig._frames[rig._bones.HandL].origin)
		var right := rig.to_global(rig._frames[rig._bones.HandR].origin)
		await physics_frame
		if hero.grip.mode==Mode.MANTLE and not started:
			started = true
			expect(left.distance_to(rig.to_global(rig._frames[rig._bones.HandL].origin))<.12,"left hand jumped on pull")
			expect(right.distance_to(rig.to_global(rig._frames[rig._bones.HandR].origin))<.12,"right hand jumped on pull")
	pad.key(KEY_W,false)
	expect(started,"no pull after moving sideways")


func stick_axis(axis: JoyAxis, amount: float):
	var stick := InputEventJoypadMotion.new()
	stick.device = 7
	stick.axis = axis
	stick.axis_value = amount
	root.push_input(stick)


func sidestep(move: Vector2, low: bool):
	var label := ("low step " if low else "main fork ")+str(move)
	var start := hero.position
	var along := Vector3.UP.cross(hero.grip.normal)*signf(move.x)
	var key := KEY_A if move.x<0 else KEY_D
	if move.y!=.0:
		stick_axis(JOY_AXIS_LEFT_X,move.x)
		stick_axis(JOY_AXIS_LEFT_Y,-move.y)
	else:
		pad.key(key,true)
	await ticks(16 if low else 35)
	if move.y!=.0:
		stick_axis(JOY_AXIS_LEFT_X,.0)
		stick_axis(JOY_AXIS_LEFT_Y,.0)
	else:
		pad.key(key,false)
	var stop := hero.position
	expect((stop-start).dot(along)>(.35 if low else .8),"stuck on the "+label)
	await ticks(12)
	expect(hero.grip.mode!=Mode.FREE,"lost the hold on the "+label)
	expect(hero.position.distance_to(stop)<(.2 if low else .3),"drift at the "+label)
	if low and move==Vector2.RIGHT:
		expect(hero.solo and hero.grip.mode==Mode.LEDGE,"pause on the curved fork")
		for direction: int in [-1,1]:
			var origin := hero.position
			var normal := hero.grip.normal
			var turn := KEY_A if direction<0 else KEY_D
			pad.key(turn,true)
			for i in 12:
				await physics_frame
				expect(hero.grip.mode==Mode.LEDGE and hero.grip.hold.body!=null and hero.grip.footing.body!=null,"keep both contacts through the turn")
			pad.key(turn,false)
			expect((hero.position-origin).dot(Vector3.UP.cross(normal))*direction>.2,"reverse and resume along the fork")
			expect(normal.angle_to(hero.grip.normal)>.1,"follow the curve of the fork")
		await ticks(12)
	await pull_up()
	await ticks(30)
	expect(hero.grounded and hero.position.y>start.y+(.3 if low else 1.),"pull after sidestep on the "+label)


func upper_forks():
	await climb_fork(Vector3(-8.01819,28.98,-6.),Vector3(.892,0,.453),63.,29.5,"low shoulder")
	await climb_fork(Vector3(-9.,25.98,-12.72551),Vector3(-.178,0,-.984),-170.,29.8,"Arch shoulder")
	await climb_fork(Vector3(-9.51827,28.98,7.43356),Vector3(.705,0,-.709),135.,35.,"Window shoulder")
	await climb_fork(Vector3(-18.25972,44.98,.63865),Vector3(.949,0,.315),105.,57.,"upper bend")
	await climb_fork(Vector3(-25.5,48.98,6.39358),Vector3(-.1254,0,.9921),49.25,60.4,"main fork")
	await climb_fork(Vector3(-24.26122,48.98,6.40352),Vector3(.16684,0,.98598),48.,61.6,"double fork")
	await climb_fork(Vector3(-35.8603,67.98,-5.76464),Vector3(.812,0,.584),64.,70.35,"crown fork")
	await climb_fork(Vector3(-21.81244,78.01,12.06375),Vector3(.40761,0,.91315),10.,80.85,"high shoulder")
	await climb_fork(Vector3(-7.9136,75.01,-3.),Vector3(.95624,0,.29258),90.,77.1,"narrow crown limb")
	await climb_fork(Vector3(-9.20317,75.01,-4.15224),Vector3(-.6712,0,-.74128),-170.,77.1,"far side of the narrow limb")
	for move: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2(.95,.25)]:
		await start_climb(Vector3(-25.5,48.98,6.39358),Vector3(-.1254,0,.9921),49.25)
		pad.key(KEY_W,true)
		for i in 120:
			await physics_frame
			if hero.grip.mode==Mode.LEDGE:
				break
		pad.key(KEY_W,false)
		await ticks(22)
		await sidestep(move,false)


func stay_attached(count: int):
	for i in count:
		await physics_frame
		if hero.grip.mode==Mode.FREE:
			expect(false,"lost grip by the hollow at "+str(hero.position))
			break


func turn_under_limb():
	await start_climb(Vector3(-30.4021,11.41,-3.77361),Vector3(-.82278,0,-.56835),-120.)
	pad.key(KEY_W,true)
	await stay_attached(65)
	pad.key(KEY_W,false)
	pad.key(KEY_D,true)
	await stay_attached(65)
	pad.key(KEY_D,false)
	await stay_attached(12)
	expect(hero.grip.mode==Mode.WALL and hero.position.x< -34.,"lost the underside at the hollow")
	var rig := world.rigs[0]
	for side in ["L","R"]:
		var hand := rig._frames[rig._bones["Hand"+side]]
		var point := rig.to_global(hand*Vector3(.024 if side=="L" else -.024,-.08,0))
		var wood := world.session._ray(point-Vector3.UP*.1,point+Vector3.UP*.1)
		expect(wood and wood.position.distance_to(point)<.09,"hand below the overhead hold")
	pad.key(KEY_A,true)
	await stay_attached(83)
	pad.key(KEY_A,false)
	await stay_attached(2)
	pad.key(KEY_W,true)
	for i in 120:
		await physics_frame
		if hero.grounded or hero.grip.mode==Mode.FREE:
			break
	pad.key(KEY_W,false)
	expect(hero.grounded and hero.position.y>18.,"could not climb out of the hollow")


func rising_fork(heading: float, pause := false):
	world.start(false)
	var at := Vector3(-31.15,66.,-2.89)
	var floor_hit := world.session._ray(at,at-Vector3.UP*12.)
	hero.spawn(floor_hit.position)
	world.camera.start(false)
	world.camera.yaw = deg_to_rad(heading)
	await ticks(30)
	pad.key(KEY_W,true)
	var approach := hero.position.y
	var drop := .0
	var catch_tick := -1
	var shoulders := .0
	var crouch := .0
	var knee := Vector3.INF
	var rig := world.rigs[0]
	var reached := false
	for i in 205:
		await physics_frame
		if hero.grip.mode==Mode.LEDGE:
			drop = maxf(drop,approach-hero.position.y)
		else:
			approach = hero.position.y
		if hero.grip.mode in [Mode.LEDGE,Mode.MANTLE]:
			var left := rig._frames[rig._bones.ArmL].origin
			var right := rig._frames[rig._bones.ArmR].origin
			var height := rig.to_global((left+right)*.5).y
			if catch_tick<0 and hero.grip.mode==Mode.LEDGE and hero.grip.lip.y-hero.position.y<.5:
				catch_tick = i
				shoulders = height
				if pause:
					pad.key(KEY_W,false)
			if catch_tick>=0:
				crouch = maxf(crouch,shoulders-height)
				if pause and i>=catch_tick+24 and hero.grip.progress<.22:
					var joint := rig.to_global(rig._frames[rig._bones.KneeR].origin)
					if knee.is_finite():
						expect(joint.distance_to(knee)<.25,"knee snapped on the short step")
					knee = joint
		if pause and catch_tick>=0 and i==catch_tick+24:
			expect(hero.grip.mode==Mode.LEDGE,"lost the short hold")
			pad.key(KEY_W,true)
		if hero.grounded and hero.position.y>73.:
			reached = true
			break
	pad.key(KEY_W,false)
	expect(reached,"missed the upper fork at "+str(heading))
	expect(drop<.1,"lost height on the upper fork "+str(drop))
	expect(catch_tick>=0 and crouch<.5,"sank into the short step "+str(crouch))


func low_transfer():
	for move: Vector2 in [Vector2.LEFT,Vector2.RIGHT]:
		await start_climb(Vector3(-35.8603,67.98,-5.76464),Vector3(.812,0,.584),64.)
		pad.key(KEY_W,true)
		for i in 80:
			await physics_frame
			if hero.grip.mode==Mode.LEDGE and hero.grip.lip.y-hero.position.y<.5:
				break
		pad.key(KEY_W,false)
		expect(hero.grip.low_step(hero),"missed the low step")
		await sidestep(move,true)


func narrow_transfer():
	await start_climb(Vector3(-9.20317,74.98,-4.15224),Vector3(-.6712,0,-.74128),-170.)
	pad.key(KEY_W,true)
	await ticks(20)
	pad.key(KEY_W,false)
	await ticks(14)
	expect(hero.grip.low_step(hero),"missed the narrow step")
	var start := hero.position
	pad.key(KEY_A,true)
	await ticks(28)
	pad.key(KEY_A,false)
	await ticks(10)
	expect(hero.grip.low_step(hero) and hero.position.distance_to(start)>.6,"lost the narrow side hold")
	var rig := world.rigs[0]
	var palm := rig.to_global(rig._frames[rig._bones.HandL]*Vector3(.024,-.08,0))
	var out := (hero.grip.normal+Vector3.UP).normalized()
	var hit := world.session._ray(palm+out*.45,palm-out*.16)
	expect(hit and absf((hit.position-palm).dot(hit.normal))<.06,"missed the palm contact on the narrow limb")
	await pull_up()
	await ticks(12)
	expect(hero.grounded and hero.position.y>start.y+.3,"lost the narrow landing")


func gentle_climb():
	await start_climb(Vector3(-35.8603,67.98,-5.76464),Vector3(.812,0,.584),64.)
	stick_axis(JOY_AXIS_LEFT_Y,-.49)
	await ticks(65)
	expect(hero.grip.mode==Mode.LEDGE and hero.position.y>68.3,"hold the curved lip at a gentle tilt")
	stick_axis(JOY_AXIS_LEFT_Y,-1.)
	await ticks(19)
	stick_axis(JOY_AXIS_LEFT_Y,.0)
	await ticks(28)
	expect(hero.grounded and hero.position.y>70.35,"finish the pull with the stick")


func wrapped_view():
	world.start(false)
	for i in 20:
		await physics_frame
	var eye := world.camera
	var bends := 0
	var sweep := .0
	var turn := .0
	for i in 375:
		if i==4:
			pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
		if i in [9,99,189]:
			pad.press(KEY_W)
		var before := eye.quaternion
		await physics_frame
		bends = maxi(bends,hero.bends.points.size())
		sweep = maxf(sweep,absf(eye.rotation.y))
		turn = maxf(turn,before.angle_to(eye.quaternion))
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	expect(bends>=3 and sweep<PI*.9 and turn<.17,"lost bearing while the rope wrapped")


func rising_impact():
	world.start(false)
	hero.spawn(arena.spawn_points[11]+Vector3.UP*.07)
	var eye := world.camera
	eye.start(false)
	eye.yaw = .0
	eye.pitch = deg_to_rad(7.)
	for i in 20:
		await physics_frame
	pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
	var hit := false
	var shift := .0
	var screen := eye.get_viewport().get_visible_rect().size
	for i in 185:
		if i==0 or i==91:
			pad.press(KEY_W)
		var last := eye.unproject_position(hero.chest())/screen
		await physics_frame
		if i>=130:
			hit = hit or (hero.is_on_wall() and hero.hooked and not hero.bends.points.is_empty())
			shift = maxf(shift,last.distance_to(eye.unproject_position(hero.chest())/screen))
			expect(world.session._view_ray(eye.position,hero.chest()).is_empty(),"impact behind wood")
			expect(absf(eye.rotation.y)<PI*.75,"orbit after impact")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	expect(hit and shift<.1,"framing at rising impact "+str(shift))


func manual_turn(under: bool):
	world.start(false)
	hero.spawn(arena.spawn_points[11 if under else 10]+Vector3.UP*.07)
	var eye := world.camera
	var target := deg_to_rad(245. if under else 223.)
	eye.start(false)
	eye.yaw = deg_to_rad(130. if under else 108.)
	eye.pitch = deg_to_rad(6.)
	for i in 20:
		await physics_frame
	for i in 164:
		if i==0:
			pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
			pad.press(KEY_E if under else KEY_Z)
		if i==(60 if under else 81):
			pad.press(KEY_T if under else KEY_W)
		if i>=104:
			var delta := Vector2(wrapf(eye.control_heading()-target,-PI,PI),eye.pitch-deg_to_rad(11.))
			pad.move(delta/(.00244*(164-i)))
		await physics_frame
		expect(eye.hero_visible and eye.hero_occlusion==.0,"hidden during the turn")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	expect(absf(angle_difference(eye.rotation.y,target))<(.88 if under else .04),"lost the turn beside the upper fork")


func overhead(perch: int, pixels: int, pan: bool):
	world.start(false)
	hero.spawn(arena.spawn_points[perch]+Vector3.UP*.07)
	var eye := world.camera
	eye.start(false)
	eye.auto_pan = pan
	for i in 60:
		await physics_frame
	var steps := 640/pixels
	var pause := 256/pixels
	var error := .0
	var shift := .0
	var drift := .0
	var blocked := false
	for i in steps+18:
		var moving := i<pause or i>=pause+18
		var old := eye.position
		var tilt := eye.rotation.x
		if moving:
			pad.move(Vector2(0,-pixels))
		await physics_frame
		var expected := minf(eye.MAX_PITCH,tilt+pixels*.00244) if moving else tilt
		error = maxf(error,absf(eye.rotation.x-expected))
		shift = maxf(shift,old.distance_to(eye.position))
		if not moving:
			drift = maxf(drift,old.distance_to(eye.position))
		blocked = blocked or not world.session._view_ray(eye.position,hero.chest()).is_empty()
	var label := "overhead %d %d pan %s" % [perch,pixels,pan]
	expect(error<.001 and eye.rotation.x>1.56,label+" pitch "+str(error))
	expect(shift<pixels*.025 and drift<.01,label+" step %.3f drift %.3f" % [shift,drift])
	expect(not blocked,label+" behind wood")
	for i in 40:
		pad.move(Vector2(0,18))
		await physics_frame
	expect(eye.rotation.x<-.17 and eye.hero_visible,label+" downward return")
	eye.auto_pan = true


func overhead_cast(pan: bool):
	world.start(false)
	var eye := world.camera
	eye.auto_pan = pan
	for i in 60:
		await physics_frame
	for i in 88:
		if i<64:
			pad.move(Vector2(0,-4))
		if i==72 or i==74:
			pad.move(Vector2(0,1 if i==72 else -1))
		await physics_frame
	var target := world.session.target_anchor
	expect(world.session.can_grapple and target.distance_to(arena.catches[arena.CAST])<1.,"south bough")
	pad.key(KEY_F,true)
	var turn := .0
	for i in 95:
		var before := eye.quaternion
		await physics_frame
		turn = maxf(turn,before.angle_to(eye.quaternion))
		expect(hero.hooked and hero.swing_pivot.distance_to(target)<.1,"manual cast")
		expect(world.session._view_ray(eye.position,hero.chest()).is_empty(),"blocked after cast")
	pad.key(KEY_F,false)
	expect(turn<.1 and hero.position.z<target.z and eye.hero_visible,"swing past bough")
	eye.auto_pan = true


func fatal_retry(expected: Vector3, label: String, lateral := false):
	var returns := []
	var watch := func(index: int): returns.append(index)
	world.session.restored.connect(watch)
	hero.position = Vector3(160,4,50) if lateral else Vector3(35,-61.1,45)
	await ticks(30)
	world.session.restored.disconnect(watch)
	expect(returns==[0],label+" one return")
	expect(hero.position.distance_to(expected)<3.,label+" returned to "+str(hero.position))
	expect(hero.grounded and not hero.hooked and hero.velocity.length()<.1,label+" stable")
	expect(world.session._view_ray(world.camera.position,hero.chest()).is_empty(),label+" clear view")


func retry_contacts():
	world.start(false)
	var north := arena.footholds[arena.NORTH]
	hero.spawn(north)
	hero.velocity = Vector3.RIGHT*10.
	pad.key(KEY_D,true)
	for i in 10:
		await physics_frame
		if hero.grounded:
			break
	expect(hero.grounded and hero.velocity.x>5.,"running step")
	pad.press(KEY_SPACE)
	await physics_frame
	pad.key(KEY_D,false)
	expect(not hero.grounded,"jump from step")
	hero.position = Vector3(45,-59,40)
	hero.velocity = Vector3.DOWN*30.
	await ticks(3)
	expect(hero.position.y< -60. and hero.position.y>= -61.,"recoverable descent")
	await ticks(32)
	expect(hero.position.distance_to(north)<2. and hero.grounded,"step survived fatal descent")
	expect(-hero.basis.z.x>.95 and -world.camera.basis.z.x>.95,"retry along approach")
	pad.key(KEY_W,true)
	await ticks(6)
	pad.key(KEY_W,false)
	expect(hero.velocity.x>3.,"retry control")
	var shelf := arena.footholds["Bridge/east"]
	hero.spawn(shelf)
	await ticks(12)
	expect(hero.grounded,"shelf before obstruction")
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9,.2,9)
	shape.shape = box
	roof.add_child(shape)
	roof.position = shelf+Vector3.UP*1.55
	arena.add_child(roof)
	hero.spawn(arena.footholds["North/top"])
	await ticks(12)
	expect(hero.grounded,"narrow perch")
	await fatal_retry(north,"narrow perch and obstructed shelf")
	roof.queue_free()
	world.start(false)
	await fatal_retry(arena.footholds[arena.SOUTH],"no progress")
	await start_climb(Vector3(-9.,25.98,-12.72551),Vector3(-.178,0,-.984),-170.)
	pad.key(KEY_W,true)
	for i in 100:
		await physics_frame
		if hero.grip.mode==Mode.LEDGE:
			break
	pad.key(KEY_W,false)
	expect(hero.grip.mode==Mode.LEDGE,"grip before fall")
	var rim := hero.grip.top
	hero.grip.release()
	await fatal_retry(rim,"lost grip")


func airborne_retry():
	world.start(false)
	await ticks(24)
	pad.press(KEY_SPACE)
	await ticks(4)
	expect(not hero.grounded,"vertical jump before dash")
	pad.key(KEY_D,true)
	pad.press(KEY_SHIFT)
	await ticks(3)
	pad.key(KEY_D,false)
	expect(hero.velocity.x>20.,"sideways air dash")
	hero.position = Vector3(35,-60.,45)
	hero.velocity = Vector3(0,-30,4)
	await ticks(3)
	expect(world.hud.fade>.5,"retry reveal started")
	world.pause(true)
	await ticks(24)
	expect(world.hud.fade==.0,"pause menu clear during retry")
	world.pause(false)
	await ticks(30)
	expect(-hero.basis.z.x>.95 and -world.camera.basis.z.x>.95,"retry along air dash")


func late_save():
	world.start(false)
	var anchor := arena.catches["Keel/rest"]
	hero.spawn(Vector3(anchor.x,-54.,anchor.z))
	hero.velocity = Vector3.DOWN*24.
	pad.move(Vector2(0,-720))
	await ticks(15)
	expect(hero.position.y< -60. and hero.position.y>= -61. and not hero.hooked,"fall before cast")
	pad.key(KEY_F,true)
	await physics_frame
	expect(hero.hooked and hero.current_anchor().distance_to(anchor)<1.,"last moment cast")
	await ticks(5)
	expect(hero.hooked and hero.position.y< -59. and hero.velocity.y>=-.1,"last moment save")
	pad.key(KEY_F,false)
	await physics_frame


func retry_route():
	for loaded in [false,true]:
		world.start(false)
		await ticks(24)
		pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
		pad.press(KEY_W)
		await ticks(96)
		pad.press(KEY_W)
		await ticks(95 if loaded else 1)
		expect(hero.hooked and hero.current_anchor().distance_to(arena.catches[arena.TRANSFER])<.1,"second cast")
		var anchor := arena.catches[arena.TRANSFER if loaded else arena.CAST]
		var top := anchor+Vector3.UP*3.8
		await fatal_retry(top,"swing "+str(loaded))
		pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
		if loaded:
			var missed := arena.catches[arena.CAST]
			hero.spawn(missed-Vector3.UP*1.94)
			hero.velocity = Vector3(12,9,0)
			await physics_frame
			expect(hero.get_slide_collision_count()>0 and not hero.grounded and hero.grip.mode==Mode.FREE,
					"brush underside without a hold")
		await fatal_retry(top,"repeat",true)
		pad.press(KEY_BACKSPACE)
		await ticks(20)
		expect(hero.position.distance_to(arena.footholds[arena.SOUTH])<.3,"manual restart")
		await fatal_retry(arena.footholds[arena.SOUTH],"cleared")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var capture := preload("./capture_input.gd").new()
	capture.pad_device = 7
	root.add_child(capture)
	pad = Playback.new(root,world)
	arena = world.arena
	hero = world.session.player
	for i in 30:
		await physics_frame
	expect(arena.practice and arena.solo,"solo practice")
	for runner in world.session.actors:
		expect(runner.visible==(runner==hero),"only the ranger is visible")
	layout()
	redwood()
	live_oak()
	marker_checks()
	await retry_contacts()
	await airborne_retry()
	await late_save()
	await retry_route()
	await oak_crossing(Vector3(-101,-3,24),PI*.5,170,Vector3(59,-12,-2))
	await oak_crossing(arena.LIVE_OAK+Vector3(12.9,-4.6,46.6),atan2(42.6,.5),165,Vector3(-31,-23,46))
	for pan in [true,false]:
		for perch in [0,11]:
			await overhead(perch,4,pan)
			await overhead(perch,16,pan)
		await overhead_cast(pan)
	await crossing(false)
	await crossing(true)
	await reordered_crossing()
	graze_high_limb()
	await swing_around_limb()
	await wrapped_prediction()
	await climb_prediction()
	await thread_hollow()
	await uphill_landing()
	await return_swing()
	await hollow_rim()
	await running_surfaces()
	await upper_forks()
	await turn_under_limb()
	await rising_fork(47.5)
	await rising_fork(47.5,true)
	await rising_fork(52.)
	await low_transfer()
	await narrow_transfer()
	await wrapped_view()
	await rising_impact()
	await manual_turn(false)
	await manual_turn(true)
	await gentle_climb()
	world._action("home")
	world._action("canyon")
	for i in 10:
		await physics_frame
	expect(not world.arena.solo and not hero.solo,"return to High Canyon")
	for runner in world.session.actors:
		expect(runner.visible,"restore arena rivals")
	print("Sunreach ",failures," failures")
	world.shutdown(1 if failures else 0)
