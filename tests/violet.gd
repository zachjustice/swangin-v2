extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Giant := preload("res://scripts/violet_giant.gd")
const Pad := preload("res://scripts/violet_pass.gd")
const Grove := Canopy.Grove
const Duel := Canopy.Duel
const Climber := Duel.Climber
const Page := Canopy.Interface.Page
var world: Canopy
var session: Duel
var hero: Climber
var pad: Pad
var checks := 0
var failures := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, detail: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Violet Reach at %s: %s"%[hero.position,detail])


func ticks(count: int):
	for f in count:
		await physics_frame


func perched(index: int) -> bool:
	return hero.grounded and hero.position.distance_to(world.arena.spawn_points[index])<2.5


func layout():
	var points := world.arena.spawn_points
	expect(points.size()==14 and points[0].distance_to(points[1])>52.,"open crossing with side routes")
	for i in Giant.PARENTS.size():
		var tree := world.arena.forest.get_node_or_null("Giant%02d"%i)
		expect(tree is StaticBody3D and tree.has_meta(&"bark") and tree.get_shape_owners().size()==1,
				"giant trunk %d has a solid bark surface"%i)
		var spec: Vector3 = Giant.PARENTS[i]
		var center := spec.slide(Vector3.UP)
		var eye := center-center.normalized()*(spec.y+30.)+Vector3.UP*4.
		var bark := session._ray(eye,center+Vector3.UP*16.)
		expect(not Grove.out_of_bounds(eye) and bark and bark.collider==tree
				and session.bark_anchor(eye,bark.position).distance_to(bark.position)<.1,
				"giant trunk %d takes a cast from inside the arena"%i)
	var reached := [0]
	var cursor := 0
	while cursor<reached.size():
		var at: Vector3 = points[reached[cursor]]
		cursor += 1
		for i in points.size():
			if i not in reached and at.distance_to(points[i])<=Duel.Bots.LANDING_REACH:
				reached.append(i)
	expect(reached.size()==points.size(),"bot landing graph covers all perches")
	for point in points:
		var hit := session._ray(point+Vector3.UP*1.8,point-Vector3.UP*.22)
		expect(hit and hit.shape==0 and hit.collider.has_meta(&"bark") and hit.normal.y>.78
				and point.distance_to(hit.position)<.04,"stand directly on the swept wood at "+str(point))
	for offset in [-2.,-1.,.0,1.,2.]:
		for height in [-3.,-1.,.0,1.,2.,4.,6.,9.,12.]:
			var a := Vector3(offset,height,-21.5)
			expect(session._ray(a,a+Vector3.BACK*43.).is_empty(),"room below the two central holds")
	for i in Canopy.Violet.ANCHOR_HINTS.size():
		var anchor_hint: Vector3 = Canopy.Violet.ANCHOR_HINTS[i][1]
		var hint := Vector3.INF
		for anchor in world.arena.anchors:
			if anchor.distance_to(anchor_hint)<hint.distance_to(anchor_hint):
				hint = anchor
		expect(hint.distance_to(anchor_hint)<.1,"anchor %d has a local hint"%i)
		var below := session.bark_anchor(anchor_hint+Vector3.DOWN*8.,hint)
		var side_cast := session.bark_anchor(anchor_hint+Vector3(-2.,-2.,.0),hint)
		expect(minf(below.distance_to(anchor_hint),side_cast.distance_to(anchor_hint))<.1,
				"anchor %d has an exposed bark contact"%i)
		if i>=2:
			continue
		for dir in [-1.,1.]:
			for side in [-.13,.0,.13]:
				var eye := Vector3(side,anchor_hint.y-10.,anchor_hint.z+dir*19.)
				expect(session.bark_anchor(eye,hint).distance_to(anchor_hint)<.1,
						"reach a central anchor from both sides")


func loaded_line():
	var rig := world.rigs[0]
	var hand := rig._frames[rig._bones.HandR]*Vector3(-.037,-.078,.004)
	var gear := rig.armed.gear
	expect(hero.hooked and world.lines[0].rope.visible,"rope is visible under load")
	expect(hand.distance_to(gear._tool*gear.TRIGGER)<.025,"keep the trigger hand planted")
	expect(gear.outlet().distance_to(hero.chest())<1.1,"harness stays on the torso")


func crossing():
	var catches: Array[Vector3] = []
	var hits: Array[int] = []
	var returns: Array[int] = []
	var cast := func(at: Vector3): catches.append(at)
	var scored := func(winner: int,victim: int,_at: Vector3):
		if winner==0:
			hits.append(victim)
	var restored := func(i: int):
		if i in hits:
			returns.append(i)
	session.grappled.connect(cast)
	session.scored.connect(scored)
	session.restored.connect(restored)
	var brush: Array[TriangleMesh] = []
	for mesh in world.arena.forest.find_children("*","MeshInstance3D",true,false):
		if mesh.name in [&"Twigs",&"Lianas"]:
			brush.append(mesh.mesh.generate_triangle_mesh())
	expect(brush.size()==Canopy.Violet.STEMS.size()+1,"include the twigs and vines in camera checks")
	var eye := world.camera
	var nearest := INF
	var closest_aim := INF
	var blocked := 0
	var low := INF
	var fast_rivals := 0
	var moving := [false,false,false,false]
	expect(session.can_grapple and eye.is_position_in_frustum(session.target_anchor),"visible opening target anchor")
	for f in Pad.FRAMES:
		var count := catches.size()
		pad.crossing(f)
		await physics_frame
		if catches.size()>count:
			var actual_anchor := session.bark_anchor(hero.chest(),catches[-1])
			expect(hero.hooked and actual_anchor.distance_to(hero.swing_pivot)<.08,"cast ends on real bark")
		var distance := eye.position.distance_to(hero.chest())
		if eye._shoulder>.0:
			closest_aim = minf(closest_aim,distance)
		else:
			nearest = minf(nearest,distance)
		if eye.hero_occlusion>.01 or not session._view_ray(eye.position,hero.chest()).is_empty():
			blocked += 1
		for shape in brush:
			if shape.intersect_segment(eye.position,hero.chest()):
				blocked += 1
		if f in [69,89,179,199,435,464,561,584]:
			loaded_line()
		if f==262:
			expect(perched(1),"far landing after the low pass")
		if f==348:
			expect(eye.is_position_in_frustum(world.arena.spawn_points[0]),"launch in view after the turn")
		if f>150 and f<210:
			low = minf(low,hero.position.y)
		for i in range(1,4):
			var rival := session.actors[i]
			moving[i] = moving[i] or rival.hooked
			if not rival.dead and hero.velocity.length()>14. and session.clear_view[i] and eye.is_position_in_frustum(rival.chest()):
				fast_rivals += 1
	session.grappled.disconnect(cast)
	session.scored.disconnect(scored)
	session.restored.disconnect(restored)
	expect(catches.size()==4 and catches[0].distance_to(catches[3])<.13
			and catches[1].distance_to(catches[2])<.13,"use the same two branches out and back")
	expect(session.peak_speed>20. and low<1.,"carry momentum beneath the far bough")
	expect(closest_aim>2. and closest_aim<3.,"close shoulder view while aiming")
	expect(nearest>4.5 and blocked==0,"clear chase camera throughout the crossing")
	expect(fast_rivals>30 and moving.slice(1).all(func(v):return v),"all three bots swing and rivals remain visible at speed")
	expect(perched(0) and session.falls[0]==0,"grounded return on the launch")
	expect(session.scores[0]>0 and 1 in returns,"return strike and opponent respawn")
	var valley := world.arena.valley
	expect(not world.arena.changes_sky and world.arena.phase==0 and valley.mood==0
			and valley.sun.basis.z.dot(Canopy.Violet.Dawn.AXIS.normalized())>.999,
			"morning sun persists across the center")
	print("Crossing  %d casts  %.2f m/s  low %.2f m  camera %.2f m  %d blocked  %d visible rival samples at speed"%[
			catches.size(),session.peak_speed,low,nearest,blocked,fast_rivals])


func perches():
	var directions := [0,1,1,6,0,1,7,6,2,3,14,15,14,15]
	var points := world.arena.spawn_points
	for i in points.size():
		session.bot_random.seed = 16
		world.start(false)
		if i>0 and i<session.actors.size():
			session.actors[i].spawn(points[0]+Vector3.UP*.04)
		hero.spawn(points[i]+Vector3.UP*.04)
		var target: Vector3 = Canopy.Violet.ANCHOR_HINTS[directions[i]][1]
		var approach := target-points[i]
		var heading := atan2(-approach.x,-approach.z)
		world.camera.start(false)
		await physics_frame
		pad.move(Vector2(wrapf(world.camera.control_heading()-heading,-PI,PI)/.00244,.0))
		for t in 34:
			pad.aim(heading,.205)
			await physics_frame
		expect(hero.grounded and session.can_grapple and world.camera.is_position_in_frustum(target),
				"read the target anchor from perch %d"%i)
		pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
		pad.press(KEY_W)
		await ticks(2)
		expect(hero.hooked and session.bark_anchor(hero.chest(),hero.swing_pivot).distance_to(hero.swing_pivot)<.08,
				"reach real wood from perch %d"%i)
		var clear := true
		for frame in 95:
			await physics_frame
			var eye := world.camera
			if eye.hero_occlusion>.01 or eye.position.distance_to(hero.chest())<4.5 or session._view_ray(eye.position,hero.chest()):
				clear = false
		expect(clear and hero.position.distance_to(points[i])>16.,"open swing from perch %d"%i)
		pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)


func alternatives():
	world.start(false)
	await ticks(33)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(82)
	var pivot := hero.swing_pivot
	expect(hero.hooked and hero.velocity.z< -12.,"opening mouse cast")
	await ticks(128)
	expect(hero.hooked and hero.swing_pivot==pivot and hero.velocity.z>14.,"backswing on the same rope")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	await ticks(2)
	expect(not hero.hooked,"mouse release")
	world.start(false)
	session.aim_help = false
	await ticks(32)
	for f in 134:
		pad.crossing(f)
		await physics_frame
	expect(hero.hooked and hero.swing_pivot.distance_to(Canopy.Violet.ANCHOR_HINTS[1][1])<.1,"transfer without aim assist")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)


func descent():
	world.start(false)
	hero.spawn(Vector3(0,-25,4))
	await ticks(4)
	pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
	pad.press(KEY_F)
	await ticks(7)
	expect(hero.hooked and hero.swing_pivot.y>hero.position.y+3.,"recover below the arena")
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	await ticks(2)
	world.start(false)
	hero.spawn(Vector3(0,Grove.FALL_LIMIT+32.,0))
	hero.velocity = Vector3.DOWN*20.
	await ticks(25)
	expect(Grove.FALL_LIMIT< -120. and not hero.dead and hero.position.y< -118.,"survive the deep drop")
	for f in 125:
		await physics_frame
		if hero.dead:
			break
	expect(hero.dead and hero.position.y<Grove.FALL_LIMIT and session.falls[0]==1,"fall beyond the jungle limit")
	await ticks(200)
	expect(not hero.dead and hero.grounded and hero.position.y> -1.,"return to a safe high perch")


func rounds():
	world._action("retry")
	await ticks(20)
	expect(perched(0) and session.scores==[0,0,0,0],"retry stays in Violet Reach")
	session.scores[0] = session.target-1
	session._eliminate(session.actors[1],hero)
	await ticks(96)
	expect(session.state==Duel.WON and world.hud.page==Page.FINISH and session.winner==0,"arena victory")
	world._action("home")
	await ticks(24)
	expect(world.arena.title=="Three Oaks" and world.hud.page==Page.TITLE,"return to Three Oaks")
	expect(world.arena.valley.mood==0 and not world.lines[0].rope.get_instance_shader_parameter("moonlit"),
			"restore normal lighting and rope")
	world._action("canyon")
	await ticks(24)
	expect(world.arena.practice and session.target==0 and hero.grounded,"High Canyon still opens in practice")
	world._action("home")
	world._action("violet")
	await ticks(24)
	expect(world.arena is Canopy.Violet and not world.arena.practice and perched(0),"reopen Violet Reach")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(preload("./capture_input.gd").new())
	session = world.session
	hero = session.player
	pad = Pad.new(root,world)
	session.bot_random.seed = 16
	if not Engine.get_write_movie_path().is_empty():
		world.sounds.set_music(false)
	await pad.overlook()
	expect(world.arena is Canopy.Violet and session.state==Duel.ACTIVE and perched(0),"launch into Violet Reach")
	expect(session.actors.size()==4 and session.target==Duel.ROUND_TARGETS[world.book.goal],"one player and three rivals")
	layout()
	await crossing()
	if Engine.get_write_movie_path().is_empty():
		session.bot_random.seed = 16
		world.start(false)
		await pad.overlook()
		await crossing()
		await perches()
		await alternatives()
		await descent()
		await rounds()
	print("Violet Reach  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
