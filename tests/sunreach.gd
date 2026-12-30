extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const SwingPath := preload("res://scripts/swing_path.gd")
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
	expect(arena.anchors.size()==arena.GRIPS.size(),"hold count")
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


func crossing(reverse: bool):
	world.start(false)
	if reverse:
		hero.spawn(arena.spawn_points[1]+Vector3.UP*.07)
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
			var index := int(reverse) if i==2 else 1-int(reverse)
			expect(hero.hooked and hero.anchor.distance_to(arena.anchors[index])<.25,"catch "+str(index))
		if hero.hooked:
			var hit := world.session._ray(hero.chest(),hero.anchor)
			expect(not hit or hit.position.distance_to(hero.anchor)<.13,"rope through wood")
		expect(world.session._view_ray(world.camera.position,hero.chest()).is_empty(),"hidden ranger")
		if i>207 and landed<0 and hero.grounded:
			landed = i
		if landed>=0 and i>=landed+8:
			break
	pad.key(KEY_W,false)
	var distance := hero.position.z*(1. if reverse else -1.)
	expect(landed>=0 and hero.grounded and distance>20. and hero.velocity.length()>9.,
			"running landing "+str(hero.position))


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
			first = hero.anchor
		expect(hero.hooked and hero.bends.grip(hero.anchor)==first,"high grip moved")
		var point := hero.chest()
		var paid := .0
		for j in range(hero.bends.points.size(),-1,-1):
			var target := hero.anchor if j==hero.bends.points.size() else hero.bends.points[j]
			var hit := world.session._ray(point,target)
			expect(not hit or hit.position.distance_to(target)<.12,"rope cuts through limb")
			if j<hero.bends.points.size():
				paid += point.distance_to(target)
			point = target
		expect(is_equal_approx(paid,hero.bends.fixed),"incorrect paid length")
		if paid>.0:
			bent += 1
			expect(hero.holds(first,.8),"lost original grip on wrap")
			expect(world.rigs[0]._handoff==1.,"changed hands on wrap")
			expect(hero.rope_length+paid<=hero.MAX_ROPE+.001,"overextended rope")
	expect(bent>15,"missing wrap")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	await physics_frame
	expect(not hero.hooked and hero.bends.points.is_empty() and hero.bends.fixed==.0,"release wrap")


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
		if hero.grip.mode!=hero.SurfaceGrip.Mode.FREE:
			expect(hero.grip.mode==hero.SurfaceGrip.Mode.WALL and absi(i-expected)<=1,"wall catch timing")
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
			expect(world.session.next_grip.is_finite(),"hidden transfer")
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
	hero.spawn(arena.spawn_points[1]+Vector3.UP*.07)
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
	hero.grip.mode = hero.SurfaceGrip.Mode.WALL
	hero.grip.normal = Vector3(-.109135,0,-.994027).normalized()
	pad.key(KEY_W,true)
	for i in 35:
		await physics_frame
	expect(hero.position.y>4. and hero.grip.mode==hero.SurfaceGrip.Mode.WALL,"lost the curved rim")
	hero.spawn(Vector3(-25.92177,10.14065,-3.623492))
	hero.grip.mode = hero.SurfaceGrip.Mode.WALL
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
	expect(hero.grip.mode==hero.SurfaceGrip.Mode.WALL and hero.position.z-start.z>1.5,"stuck under the arch")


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
	expect(bends>=3 and sweep<PI*.9 and turn<.17,"lost bearing at a wrapped grip")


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
	var target := world.session.aim_point
	expect(world.session.can_grapple and target.distance_to(arena.anchors[0])<1.,"south bough")
	pad.key(KEY_F,true)
	var turn := .0
	for i in 95:
		var before := eye.quaternion
		await physics_frame
		turn = maxf(turn,before.angle_to(eye.quaternion))
		expect(hero.hooked and hero.anchor.distance_to(target)<.1,"manual cast")
		expect(world.session._view_ray(eye.position,hero.chest()).is_empty(),"blocked after cast")
	pad.key(KEY_F,false)
	expect(turn<.1 and hero.position.z<target.z and eye.hero_visible,"swing past bough")
	eye.auto_pan = true


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(preload("./capture_input.gd").new())
	pad = Playback.new(root,world)
	arena = world.arena
	hero = world.session.player
	for i in 30:
		await physics_frame
	expect(arena.practice and arena.solo,"solo practice")
	for runner in world.session.actors:
		expect(runner.visible==(runner==hero),"only the ranger is visible")
	layout()
	for pan in [true,false]:
		for perch in [0,11]:
			await overhead(perch,4,pan)
			await overhead(perch,16,pan)
		await overhead_cast(pan)
	await crossing(false)
	await crossing(true)
	await swing_around_limb()
	await wrapped_prediction()
	await climb_prediction()
	await thread_hollow()
	await uphill_landing()
	await hollow_rim()
	await wrapped_view()
	await rising_impact()
	await manual_turn(false)
	await manual_turn(true)
	world._action("home")
	world._action("play")
	for i in 10:
		await physics_frame
	expect(not world.arena.solo and not hero.solo,"return to Three Oaks")
	for runner in world.session.actors:
		expect(runner.visible,"restore arena rivals")
	print("Sunreach ",failures," failures")
	world.shutdown(1 if failures else 0)
