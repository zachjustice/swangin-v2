extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Controls := preload("res://scripts/playback.gd")
const Duel := Canopy.Duel
const Display := Canopy.Display
const Page := Canopy.Interface.Page
var world: Canopy
var run: Duel
var pad: Controls
var checks := 0
var failures := 0
var shifts := 0
var bounces := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, detail: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Check failed: "+detail)


func ticks(n: int):
	for f in n:
		await physics_frame


func stand():
	for brain in run._brains:
		brain.wait = 100.


func menu():
	await ticks(10)
	expect(world.hud.page==Page.TITLE and run.state==Duel.READY,"arena does not start behind menu")
	expect(run.player.grounded and run.scores==[0,0,0,0],"clean standing start")
	expect(not world.book.active,"test recording should not alter a player's save")
	var uniforms := world.rigs.map(func(rig): return rig.skeleton.get_node("Explorer").mesh)
	var shapes := {}
	for animal in Canopy.Explorer.MODELS:
		var hero := world.rigs[0]
		expect(hero.species==animal and world.book.species==animal, "title preview for "+animal)
		shapes[hero._animal.mesh] = true
		var line_up := {}
		for i in world.rigs.size():
			var rig := world.rigs[i]
			line_up[rig.species] = true
			expect(rig.skeleton.get_node("Explorer").mesh==uniforms[i],"preserve outfit %d"%i)
			expect(rig._face.get_blend_shape_count()==9 and rig._gaze_indices.size()==4,
					"expression bindings for "+rig.species)
		expect(line_up.size()==4,"distinct cast for "+animal)
		pad.press(KEY_RIGHT)
	expect(shapes.size()==5 and world.rigs[0].species=="raccoon","cycle five distinct animals")
	for i in world.hud._items.find("guide"):
		pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	expect(world.hud.page==Page.GUIDE,"control guide")
	pad.press(KEY_ESCAPE)
	for i in world.hud._items.find("options"):
		pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	expect(world.hud.page==Page.OPTIONS,"title settings")
	expect(Duel.ROUND_TARGETS[world.book.goal]==20,"testing rounds default to 20 KOs")
	for step in 3:
		pad.press(KEY_ENTER)
	expect(Duel.ROUND_TARGETS[world.book.goal]==5,"five-KO rounds remain available")
	pad.press(KEY_ENTER)
	expect(world.book.goal==1,"target selector")
	pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	expect(world.book.challenge==2,"opponent selector")
	pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	expect(not run.aim_help,"aim assistance toggle")
	pad.press(KEY_ENTER)
	pad.press(KEY_M)
	expect(world.book.muted and AudioServer.is_bus_mute(0),"mute")
	pad.press(KEY_M)
	pad.press(KEY_ESCAPE)
	var before := run.player.position
	pad.press(KEY_ENTER)
	expect(run.player.grounded and run.player.position==before,"title handoff preserves standing pose")
	await ticks(61)
	expect(run.state==Duel.ACTIVE and not run.started,"entry camera waits for first move")
	expect(run.target==10 and run.difficulty==2,"round options")
	expect(run.target_anchor_index>=0 and run.can_grapple,"automatic opening hook")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(29)
	expect(run.player.hooked and run.player.position.z<Duel.Grove.STATIONS[0].z-4.,"mouse side button swing")
	expect(not run.player.in_window(),"launch kick is not an upswing")
	var start := run.player.position
	pad.press(KEY_ESCAPE)
	await ticks(12)
	expect(paused and world.hud.page==Page.PAUSE and start==run.player.position,"pause freezes physics")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	pad.press(KEY_ESCAPE)
	await ticks(2)
	expect(not paused and not run.player.hooked,"release during pause")
	pad.press(KEY_ESCAPE)
	pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	expect(not run.started and not paused and run.state==Duel.ACTIVE,"restart while paused")
	await ticks(10)
	expect(run.player.grounded,"settle on clean rematch")
	expect(world.camera.far==world.camera.HORIZON,"restore full horizon before fading the deck in")
	expect(world.arena.phase==0,"rematch resets the sky")
	pad.press(KEY_TAB)
	expect(not world.hud._show_scores,"standings released")
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	await ticks(3)
	expect(run._kit(0).aiming,"shoulder aim")
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	await ticks(3)
	expect(not run._kit(0).aiming,"release aim")


func swinging():
	stand()
	shifts = 0
	var p := run.player
	pad.press(KEY_C)
	await ticks(3)
	pad.key(KEY_F,true)
	await ticks(85)
	expect(p.hooked and shifts==0 and world.arena.phase==0,"keyboard grapple keeps daylight on approach")
	expect(p.position.z<7. and p.velocity.length()>10.,"swing momentum")
	expect(p.chest().distance_to(p.swing_pivot)<p.rope_length+.05,"no overstretch")
	expect(p.in_window(),"the upswing cues a clean release")
	var length := p.rope_length
	pad.key(KEY_Z,true)
	await ticks(5)
	pad.key(KEY_Z,false)
	expect(p.rope_length<length,"shorten rope")
	pad.mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
	pad.mouse(MOUSE_BUTTON_WHEEL_DOWN,false)
	await ticks(2)
	expect(run._kit(0).pending==1 and p.hooked,"wheel cycles without dropping the line")
	pad.key(KEY_E,true)
	await ticks(12)
	pad.key(KEY_E,false)
	expect(p.rope_length>length,"pay out rope")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	pad.key(KEY_F,false)
	await ticks(2)
	expect(p.hooked,"multiple bindings share a hold")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	pad.key(KEY_D,true)
	await ticks(7)
	pad.key(KEY_D,false)
	expect(not p.hooked and p.velocity.x>1.,"release and steer")
	pad.press(KEY_BACKSPACE)
	await ticks(4)
	expect(p.dead and p.ragdoll_active and run.falls[0]==1,"manual tumble")
	await ticks(181)
	expect(not p.dead and not p.ragdoll_active and p.protection>1.,"respawn with shield")
	await ticks(121)
	expect(p.protection<=.0,"spawn shield expires")


func opening():
	world.book.goal = 0
	world.book.challenge = 1
	world._action("home")
	run.bot_random.seed = 16
	for i in 10:
		await process_frame
	pad.press(KEY_ENTER)
	stand()
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(6)
	var p := run.player
	expect(p.hooked and p.swing_pivot.y>8. and p.swing_pivot.z<p.position.z-8.,"hold a hook from the first frame of play")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func full_crossing():
	world.start(false)
	stand()
	var p := run.player
	await ticks(45)
	run.actors[2].spawn(Duel.Grove.STATIONS[4])
	shifts = 0
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	await ticks(80)
	var first := p.swing_pivot
	var speed := p.velocity.length()
	expect(p.hooked and run.quick_hook and p.in_window(),"first upswing on the west limb")
	pad.key(KEY_W,false)
	await ticks(2)
	pad.key(KEY_W,true)
	await ticks(2)
	expect(p.hooked and p.swing_pivot.z<first.z-12.,"repeated forward press reaches past the fork")
	expect(p.velocity.length()>speed*.84,"handoff carries speed")
	var high := -INF
	var low := INF
	var covered := 0
	var lens := world.camera
	var worst := .0
	for f in 91:
		var before := lens.quaternion
		await ticks(1)
		if absf(p.position.z)<2.:
			high = maxf(high,p.position.y)
			low = minf(low,p.position.y)
		covered += int(not run._view_ray(lens.position,p.chest()).is_empty())
		worst = maxf(worst,before.angle_to(lens.quaternion))
	expect(high>4. and low>3.8,"cross over the moss without snagging")
	expect(covered==0 and worst<.12,"continuous view past the fork")
	expect(shifts==1 and world.arena.phase==1 and p.position.z< -12.,"one light change after crossing the grove")
	pad.key(KEY_ALT,false)
	pad.key(KEY_W,false)
	await ticks(3)
	expect(not p.hooked and p.velocity.length()>8.,"coast out of the second arc")
	run._respawn(0)
	await ticks(14)
	expect(shifts==1,"no sky change on a respawn")


func handoffs():
	var hero := run.player
	var arm := world.rigs[0]
	var line := world.lines[0]
	for key in [KEY_W,KEY_Z,KEY_E,KEY_A,KEY_S,KEY_D,KEY_T,KEY_F]:
		world.start(false)
		stand()
		await ticks(56)
		pad.key(KEY_ALT,true)
		pad.key(KEY_W,true)
		await ticks(79)
		pad.key(KEY_W,false)
		await ticks(3)
		var previous := arm.hand-hero.chest()
		var start := hero.swing_pivot
		var step := .0
		var slip := .0
		pad.press(key)
		for f in 14:
			await create_timer(0.).timeout
			var reach := arm.hand-hero.chest()
			step = maxf(step,previous.distance_to(reach))
			previous = reach
			var bottom := line.rope.transform*(Vector3.DOWN*.5)
			slip = maxf(slip,bottom.distance_to(arm.armed.gear.outlet()))
		var name := OS.get_keycode_string(key)
		if key==KEY_S:
			expect(hero.hooked and hero.swing_pivot==start,"a back tap keeps the same branch")
		else:
			expect(hero.hooked and hero.swing_pivot!=start,name+" catches a different branch")
		expect(step<.32,name+" continuous hand motion, largest step %.3f m"%step)
		expect(slip<.02,name+" rope stays on harness, largest gap %.3f m"%slip)
		pad.key(KEY_ALT,false)


func catches():
	world.start(false)
	stand()
	await ticks(16)
	for station: Vector3 in Duel.Grove.STATIONS:
		var from := station+Duel.Actor.CHEST_OFFSET
		var count := 0
		var high := 0
		for hint in world.arena.anchors:
			var point := run.bark_anchor(from,hint)
			if not point.is_finite():
				continue
			count += 1
			high += int(point.y>station.y+6.)
			var hit := run._ray(from,point+from.direction_to(point)*.08)
			expect(hit and hit.shape==0 and hit.collider.has_meta(&"bark") and hit.position.distance_to(point)<.1,
					"a grapple must attach at first visible bark from %s to %s"%[station,point])
		expect(count>=5 and high>=3,"multiple usable anchors from %s"%station)
	var origin := run.player.chest()
	var trunk: Vector3 = Duel.Grove.TRUNKS[0]+Duel.Actor.CHEST_OFFSET
	expect(not run.bark_anchor(origin,trunk+(trunk-origin)).is_finite(),"reject anchors hidden inside or behind the tree")
	expect(not run.bark_anchor(origin,origin+Vector3.UP*70.).is_finite(),"reject an anchor beyond rope range")


func steep_aim():
	world.start(false)
	stand()
	var p := run.player
	var lens := world.camera
	p.spawn(Duel.Grove.STATIONS[1]+Vector3.UP*.02)
	lens._dolly = 0.
	lens._focus = p.position
	lens._look_time = 5.
	await ticks(6)
	var closest := INF
	var low := INF
	var lost := 0
	for f in 54:
		var t := f/53.
		lens.pitch = 1.37*sin(t*PI)
		lens.yaw = lerpf(-1.52,-3.04,t)
		await ticks(1)
		if not lens.is_position_in_frustum(p.chest()) or not lens.hero_visible:
			lost += 1
		closest = minf(closest,lens.distance)
		low = minf(low,lens.position.y)
	expect(closest>2.65 and low>.31 and lost==0,"look up on deck without a cut, arm %.2f m, height %.2f m, lost %d"%[closest,low,lost])


func overhead_cast():
	world.start(false)
	stand()
	await ticks(8)
	var p := run.player
	var lens := world.camera
	pad.move(Vector2(0.,-960.))
	await ticks(18)
	expect(p.grounded and -lens.basis.z.y>.9999,"actual sightline reaches the zenith on a deck")
	var target := Vector3(0,12.5,10)
	var line := p.chest().direction_to(target)
	run.aim_help = false
	pad.move(Vector2(lens.yaw-atan2(-line.x,-line.z),lens.pitch-asin(line.y))/.00244)
	await ticks(4)
	expect(run.can_grapple and run.target_anchor_index<0 and run.target_anchor.y>8.,"manual aim hits upper wood from spawn")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	var step := .0
	for tick in 16:
		var eye := lens.position
		await ticks(1)
		step = maxf(step,eye.distance_to(lens.position))
	expect(p.hooked and p.swing_pivot.y>8. and p.position.y>1.,"rise on the high line")
	expect(step<1.6 and lens.hero_visible,"ease back into chase on attachment")
	pad.move(Vector2(120.,-480.))
	await ticks(18)
	expect(not p.grounded and p.hooked and -lens.basis.z.y>.9999,"aim overhead during a swing")
	expect(absf(wrapf(lens.global_rotation.y-lens.yaw,-PI,PI))<.01,"steering yaw survives vertical aim")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	run.aim_help = true


func tree_contact():
	world.start(false)
	stand()
	var p := run.player as Duel.Climber
	var dt := 1./60.
	for tethered in [true,false]:
		p.spawn(Vector3(-12.48,6.,-1.6))
		if tethered:
			p.launch_hook(Vector3(-15.,14.,1.))
		p.velocity = Vector3(-12.,-10.,10.)
		for tick in 12:
			var incoming := p.velocity
			p.step(dt,Vector3.LEFT,false,Vector3.ZERO,.0)
			if p.get_slide_collision_count():
				expect(p.velocity.z>incoming.z and p.velocity.length()<=incoming.length(),"carry speed around the trunk without adding energy")
				break
		expect(p.is_on_wall() and not p.grounded,"meet the side of the middle oak")
		if tethered:
			expect(p.hooked and p.velocity.y< -6. and p.chest().distance_to(p.swing_pivot)<=p.rope_length+.01,"keep swinging through contact")
		else:
			var outward := p._bark_normal
			expect(p.velocity.y> -3. and absf(p.velocity.dot(outward))<1.,"cushion a fall without rebounding")
			for tick in 5:
				p.step(dt,Vector3.LEFT,false,Vector3.ZERO,.0)
			p.step(dt,Vector3.ZERO,true,Vector3.ZERO,.0)
			expect(p.velocity.y>9. and p.velocity.dot(outward)>6.,"jump away from the trunk after the plant")
			p.velocity = Vector3(-12.,-5.,.0)
			for tick in 10:
				p.step(dt,Vector3.LEFT,true,Vector3.ZERO,.0)
				if p.is_on_wall():
					break
			expect(p.is_on_wall() and p.velocity.y< -4.,"only one plant before landing")
	for speed: float in [14.,18.]:
		p.spawn(Vector3(5.,-.86,22.7))
		p.velocity = Vector3(-speed,-4.,.0)
		for tick in 8:
			p.step(dt,Vector3.LEFT,false,Vector3.ZERO,.0)
			if p.is_on_wall():
				break
		expect(p.is_on_wall() and p.get_slide_collision(0).get_collider_shape_index()>0,"contact the landing structure")
		expect(p.velocity.y< -4. and p._plant_left==.0,"only living bark can catch a falling climber")


func buildings():
	world.start(false)
	stand()
	var p := run.player
	for hut in world.arena.outposts.huts:
		var base := Vector3(.828,.046,1.955)
		p.spawn(hut.to_global(base))
		world.camera.yaw = hut.rotation.y
		world.camera.pitch = -.08
		world.camera._look_time = 5.
		await ticks(8)
		pad.key(KEY_W,true)
		await ticks(18)
		pad.key(KEY_W,false)
		var local := hut.to_local(p.position)
		expect(local.z<.407 and local.z>-.451 and p.grounded,"clear path through door "+str(local))
		var other := run.actors[1]
		p.spawn(hut.to_global(Vector3(.65,.02,-.377)))
		other.spawn(hut.to_global(Vector3(.65,.02,-1.367)))
		p.velocity = -hut.basis.z*19.
		other.protection = 0.
		p.protection = 0.
		var previous: Array[Vector3] = []
		for actor in run.actors:
			previous.append(actor.chest())
		expect(p.chest().distance_to(other.chest())<1.08 and not run._ray(p.chest(),other.chest()).is_empty(),"wall within scoring distance")
		run._contacts(previous)
		expect(not other.dead and run.scores[0]==0,"shelter blocks knockout")
		other.spawn(world.arena.spawn_points[1]+Vector3.UP*.06)
		p.spawn(hut.to_global(Vector3(.08,4.04,.37)))
		await ticks(39)
		local = hut.to_local(p.position)
		expect(p.grounded and local.y>2.4 and local.y<3.13,"stand on pitched roof "+str(local))
		expect(p.get_floor_normal().dot(Vector3.UP)>.89,"walkable roof pitch")


func shelter_camera():
	world.start(false)
	stand()
	var lens := world.camera
	var p := run.player
	for hut in world.arena.outposts.huts:
		var posts := world.arena.outposts
		var far := hut.to_global(Vector3(4.,1.02,3.75))
		posts.track_player(far+Vector3.UP*6.,far)
		expect(posts.cutaway==null,"distant shelters retain their roofs at high pitch")
		expect(posts.doorway(hut.to_global(Vector3(.83,-1.45,.34)))==.0,"passing under the floor leaves the swing camera wide")
		for x in [.62,1.14,.83]:
			p.spawn(hut.to_global(Vector3(x,.027,.34)))
			lens.recenter()
			lens.yaw = hut.rotation.y+PI
			lens.pitch = .08
			lens._dolly = .0
			lens._look_time = 5.
			await ticks(15)
			var eye := lens.position
			var behind := run._ray(eye,p.chest())
			var view := run._view_ray(eye,p.chest())
			var line := run._view_ray(eye,eye-lens.basis.z*55.)
			var tag := str(hut.position)+" x="+str(x)
			expect(behind.get("collider")==hut and posts.cutaway==hut and lens.hero_visible,"track through the back of the shelter "+tag)
			expect(view.is_empty(),"see the climber from the cutaway "+tag)
			expect(line.get("collider")!=hut,"unassisted center ray clears the doorway "+tag)
		var to := hut.to_global(Vector3(.81,1.37,-3.))
		expect(run._ray(p.chest(),to).get("collider")==hut,"a wall still stops a cast from inside")
		var closest := INF
		var lost := 0
		var yaw := lens.yaw
		for j in 121:
			lens.yaw = yaw+TAU*j/120.
			lens.pitch = .24*sin(TAU*j/60.)-.061
			await ticks(1)
			closest = minf(closest,lens.distance)
			lost += int(not lens.hero_visible or not lens.is_position_in_frustum(p.chest()))
		expect(lost==0 and closest>2.3,"orbit inside %s, %d lost, closest %.2f m"%[hut.position,lost,closest])


func close_pass():
	var posts := world.arena.outposts
	for post in posts.poles:
		var origin := post.position+Vector3.UP
		var a := origin+post.basis.z*.512
		var b := origin-post.basis.z*.512
		posts.track_player(a,b)
		expect(posts.faded_post==post and posts.pole_fade>.94,"a post clears the shoulder")
		expect(run._ray(a,b).get("collider")==post and run._view_ray(a,b).is_empty(),
				"the camera cut leaves the grapple collider intact")
		posts.track_player(a+post.basis.x*3.,b+post.basis.x*3.)
		expect(posts.pole_fade>.94,"cut persists over the interpolation frame")
		posts.track_player(a+post.basis.x*3.,b+post.basis.x*3.)
		expect(posts.faded_post==null and posts.pole_fade==.0,"the spar returns after the pass")


	var banner := posts.banners[1]
	var p := run.player
	var saved := p.position
	var speed := p.velocity
	var cloth := banner.cloth
	p.position = cloth.to_global(Vector3(.1,-2.3,.21))-Vector3.UP*1.18
	p.velocity = cloth.basis*Vector3(3.,.1,7.)
	for f in 10:
		banner.stir([p],1./60.)
	expect(banner.swing.y>.2 and banner.swing.length()<=.71,"brushing the banner lifts its free corner")
	p.position = saved
	p.velocity = speed
	for f in 164:
		banner.stir([],1./60.)
	expect(banner.swing==Vector2.ZERO and banner.speed==Vector2.ZERO,"banner motion settles after contact")





func preferences():
	var sample := Canopy.Logbook.new()
	var copy := Canopy.Logbook.new()
	expect(not sample.active and not copy.active,"preference test skips disk")
	for i in 3:
		var legacy := ConfigFile.new()
		legacy.set_value("options","goal",i)
		legacy.set_value("arena","knockouts",17)
		sample.restore(legacy)
		expect(Duel.ROUND_TARGETS[sample.goal]==[100,10,0][i] and sample.knockouts==17,
				"legacy round target and records %d"%i)
	for i in Duel.ROUND_TARGETS.size():
		sample.goal = i
		copy.restore(sample.snapshot())
		expect(copy.goal==i,"persist all round targets including short rounds")
	sample.tracking = false
	sample.muted = true
	sample.music = false
	sample.fullscreen = true
	sample.assist = false
	sample.sensitivity = 1.4
	sample.challenge = 2
	sample.quality = 1
	sample.species = "panda"
	sample.goal = 1
	sample.best = 7
	sample.knockouts = 19
	sample.matches = 4
	sample.wins = 3
	sample.tuning.adjust("air_speed",4)
	sample.tuning.adjust("jump_height",1)
	sample.tuning.adjust("jump_distance",-1)
	sample.tuning.adjust("path_time",-1)
	sample.tuning.adjust("current_path",-1)
	var text := sample.snapshot().encode_to_text()
	var config := ConfigFile.new()
	expect(config.parse(text)==OK,"round-trip preference encoding")
	expect(not config.has_section_key("movement","grapple_path"),"the retired preview setting is no longer saved")
	config.set_value("movement","grapple_path",true)
	copy.restore(config)
	expect(copy.tuning.jump_height==3.5 and copy.tuning.jump_distance==8.5,"persist running jump settings")
	expect(copy.snapshot().encode_to_text()==text,"drop retired preview setting and retain flight options and records")
	config.set_value("options","tracking","true")
	config.set_value("options","music",1)
	config.set_value("options","assist",true)
	config.set_value("options","sensitivity",NAN)
	config.set_value("options","round_target","5")
	config.set_value("movement","current_path",1)
	config.set_value("movement","brake_fall",NAN)
	config.set_value("movement","brake_drag",INF)
	config.set_value("movement","climb_speed",900)
	config.set_value("movement","jump_height",-1.)
	config.set_value("movement","jump_distance",900.)
	config.set_value("movement","brake_recharge",-1)
	config.set_value("options","quality",-10)
	config.set_value("options","species","unknown")
	config.set_value("options","challenge",[])
	config.set_value("arena","wins",71)
	config.set_value("arena","knockouts",-2)
	copy.restore(config)
	expect(copy.species=="panda","unknown species preserves the saved choice")
	expect(not copy.tracking and not copy.music and copy.assist and copy.sensitivity==1.4,"keep valid switches and reject invalid types or NaN")
	expect(copy.goal==1 and copy.quality==0 and copy.challenge==2,"invalid choices are ignored and indices are clamped")
	expect(not copy.tuning.current_path and copy.tuning.brake_fall==5. and copy.tuning.brake_drag==2.,
			"ignore non-finite and incorrectly typed tuning values")
	expect(copy.tuning.jump_height==2. and copy.tuning.jump_distance==14.,"bound running jump settings")
	expect(copy.tuning.climb_speed==4. and copy.tuning.brake_recharge==.25,
			"loaded settings stay within the slider ranges")
	expect(copy.wins==4 and copy.knockouts==0 and copy.best==0,"local records cannot exceed totals")
	config.set_value("options","sensitivity",8.)
	copy.restore(config)
	expect(copy.sensitivity==2.,"limit look speed")


func display_profiles():
	var size := 2940*1846
	var retina := Display.scene_scale(size,Display.Profile.AUTOMATIC)
	expect(absf(retina*retina*size-Display.AUTO_PIXELS)<8.,"Retina scene pixel budget")
	var hd := Display.scene_scale(1920*1080,Display.Profile.AUTOMATIC)
	expect(absf(hd*hd*1920*1080-Display.AUTO_PIXELS)<8.,"1080p scene pixel budget")
	expect(Display.scene_scale(1280*720,Display.Profile.AUTOMATIC)==1.,"native 720p")
	expect(Display.scene_scale(size,Display.Profile.NATIVE)==1.,"full quality overrides budget")
	expect(Display.scene_scale(size,Display.Profile.PERFORMANCE)<retina,"manual lower fill rate")
	world._action("quality")
	expect(world.book.quality==Display.Profile.PERFORMANCE and world.display.profile==world.book.quality,"graphics setting applied")


func faceoff(target: int, distance: float):
	run.begin(target,1,true,false)
	world.camera.start(false)
	stand()
	var p := run.player
	var foe := run.actors[1]
	foe.spawn(p.position+Vector3.RIGHT*distance)
	foe.protection = .0
	await ticks(10)


func intercepts():
	await faceoff(5,3.)
	var pilot := run._brains[3]
	pilot.target = 2
	pilot.flying = true
	pilot.interception = true
	expect(run._cast_towards(run.actors[3],pilot,run.player.position,false),"interceptor attaches to real bark")
	run.actors[2].tumble(Vector3.DOWN*4.)
	run._active = true
	await ticks(2)
	expect(pilot.interception and pilot.target in [0,1],"aerial hunt switches to a live opponent")
	run.actors[1].tumble(Vector3.LEFT*7.)
	run.player.tumble(Vector3.UP*3.)
	await ticks(2)
	expect(not pilot.interception and pilot.pad>=0,"last active rival steers back to the platforms")


func glancing_strikes():
	var incoming := Vector3(0.,9.,21.6)
	var glance := Duel.deflect(incoming,Vector3(.54,.8,.72))
	expect(glance.x>4. and glance.z>15.,"off-center hits separate the fighters")
	expect(is_equal_approx(glance.length(),incoming.length()) and glance.y==incoming.y,"no extra kick from deflection")
	expect(Duel.deflect(incoming,Vector3.ZERO)==incoming,"no spurious turn in a dead center hit")
	expect(Duel.deflect(incoming,Vector3(1,0,-1))==incoming,"contact cannot reverse a strike")


func warnings():
	await faceoff(5,3.4)
	var attacker := run.actors[1] as Duel.Climber
	var pilot := run._brains[1]
	pilot.wait = .0
	run._active = true
	await ticks(1)
	expect(run.threat(1)>0. and attacker.warn>0. and pilot.charge==pilot.period,"charge warns from the first frame")
	world.camera.yaw = PI*.5
	await ticks(12)
	expect(run.threat(1)>0. and not world.camera.is_position_in_frustum(attacker.chest()),"offscreen charge is visible on the HUD")
	var left := pilot.charge
	pad.press(KEY_ESCAPE)
	await ticks(6)
	pad.press(KEY_ESCAPE)
	expect(run.threat(1)>0. and is_equal_approx(pilot.charge,left),"pause keeps charge direction and timing")
	run._eliminate(attacker,run.player)
	expect(run.threat(1)==.0,"a defeated attacker stops warning")


func transit():
	await faceoff(5,2.52)
	var p := run.player
	var foe := run.actors[1] as Duel.Climber
	p.protection = .0
	foe.velocity = Vector3.DOWN*7.1
	expect(not run._clear_to_dash(foe,Vector3.LEFT),"wait before boosting into an unshielded player")
	expect(run._clear_to_dash(foe,Vector3.RIGHT),"boost away once the player is behind")
	p.protection = .76
	expect(run._clear_to_dash(foe,Vector3.LEFT),"an active shield allows a transit boost")
	p.protection = .0
	p.velocity = Vector3.LEFT*12.1
	expect(run._clear_to_dash(foe,Vector3.LEFT),"separation removes the immediate hazard")

	var window := Vector2(1280,720)
	var chest := Vector2(650,166)
	for height:float in [144.,94.,56.,-1.]:
		var pin := Canopy.Interface._warning_pin(Vector2(650,height),chest,window)
		expect(pin.x==650. and pin.y>=89. and pin.y<=chest.y,
				"warning follows a visible attacker through the score strip at %.1f"%height)
	var hidden := Canopy.Interface._warning_pin(Vector2(610,-160),Vector2(626,-20),window)
	expect(not hidden.is_finite(),"offscreen attack uses a directional marker")


func crossings():
	await faceoff(5,3.)
	var p := run.player
	var foe := run.actors[1] as Duel.Climber
	var brain := run._brains[1]
	var cues: Array[int] = []
	var heard := func(i: int): cues.append(i)
	run.approaching.connect(heard)
	p.position = Vector3(0.,16.,8.)
	foe.position = p.position+Vector3.RIGHT*8.2
	p.velocity = Vector3.ZERO
	foe.velocity = Vector3.LEFT*20.
	p.grounded = false
	foe.grounded = false
	run._anticipate()
	expect(run.threat(1)==.0 and cues.is_empty(),"a fleeting path crossing does not flicker")
	run._anticipate()
	expect(run.threat(1)>.0 and run.threat(1)<.5 and cues==[1],"two samples give an amber warning from the approaching rival")
	expect(run.incoming==-1 and foe.strike_eta==INF,"an early warning cannot animate a strike or steer the player")
	foe.position.x = 4.
	run._anticipate()
	expect(run.threat(1)==1. and run.incoming==1 and cues==[1],"imminent strike takes over without repeating the warning")
	foe.velocity = Vector3.RIGHT*20.
	run._anticipate()
	expect(run.threat(1)==.0,"the amber marker clears on separation")
	p.protection = .65
	foe.velocity = Vector3.LEFT*20.
	foe.position.x = 8.
	for f in 2:
		run._anticipate()
	expect(run.threat(1)==.0 and cues==[1],"shielded pass has no early warning")
	p.protection = .0
	brain.target = 2
	brain.next_cue = .0
	brain.goal = p.position
	brain.charge = .12
	foe.grounded = true
	foe.velocity = Vector3.ZERO
	foe.position.x = 6.
	p.velocity = Vector3.RIGHT*4.
	p.grounded = true
	for f in 2:
		run._anticipate()
	expect(run.threat(1)>.0 and cues==[1,1],"a committed drive across the player's path gives one warning")
	brain.target = 0
	foe.warn = .75
	brain.next_cue = .0
	for f in 2:
		run._anticipate()
	expect(run.threat(1)==.75 and cues==[1,1],"a targeted windup keeps its own warning")
	run.approaching.disconnect(heard)


func crossfire():
	await faceoff(5,3.)
	var p := run.player
	var left := run.actors[1]
	var right := run.actors[2]
	p.position += Vector3.FORWARD*10.
	left.spawn(p.position+Vector3(-3.85,.0,.0))
	right.spawn(p.position+Vector3(3.25,.0,.0))
	left.protection = 0.
	right.protection = 0.
	left.velocity = Vector3.RIGHT*19.
	right.velocity = Vector3.LEFT*21.
	run._anticipate()
	expect(run.threat(1)==1. and run.threat(2)==1. and run.incoming==2,"both contacts are warned ahead of a simultaneous strike")
	left.velocity = -left.velocity
	run._anticipate()
	expect(run.threat(1)==.0 and run.threat(2)==1.,"a departing rival no longer threatens")
	p.protection = 1.
	run._anticipate()
	expect(run.threat(2)==.0 and run.incoming==-1,"sufficient shield time clears contact warning")


func aerial_attack():
	for dodge in [false,true]:
		await faceoff(5,3.4)
		run.difficulty = 2
		var p := run.player
		var rival := run.actors[1] as Duel.Climber
		var brain := run._brains[1]
		brain.flying = true
		brain.target = 0
		brain.elapsed = .38
		brain.goal = p.position
		brain.pad = 0
		var start := p.position+Vector3(0,2.5,-9.4)
		rival.spawn(start)
		rival.velocity = Vector3.BACK*8.
		rival.protection = 0.
		run._active = true
		await ticks(1)
		var aim := run.dive_focus(1)
		expect(run.threat(1)>0. and aim.is_equal_approx(p.chest()),"air attack aims at a visible target")
		await ticks(9)
		if dodge:
			pad.key(KEY_D,true)
		await ticks(10)
		expect(run.threat(1)>0. and run.dive_focus(1)==aim and rival.dash_cooldown==0.,"dive gives a full warning and doesn't follow an evasion")
		await ticks(5)
		expect(not run.dive_focus(1).is_finite() and rival.dash_cooldown>0.,"air attack spends dash")
		expect(run.threat(1)==1.,"warning continues from windup into committed approach")
		await ticks(19)
		pad.key(KEY_D,false)
		expect((run._kit(0).hp<100.)!=dodge and not p.dead,"evade a damaging but nonlethal dive")
		if p.dead:
			expect(run.last_speeds.x>=Duel.LETHAL_SPEED and run.last_speeds.y<.1,"loss recap contains speeds before knockback")


func passing_oak():
	_throw(Vector3(1.,.12,22.),Vector3(8.,10.,-14.),
			Vector3(1.,2.7,27.),Vector3(-.013,0.,.006))
	_throw(Vector3(-3.,2.,18.),Vector3(-3.,7.,-14.),
			Vector3(-3.,3.9,23.),Vector3(.098,.0,0.),true)


func _throw(start: Vector3, blow: Vector3, eye: Vector3, angles: Vector3, rebound := false):
	world.start(false)
	var lens := world.camera
	var p := run.player
	lens.position = eye
	lens.rotation = angles
	lens.fov = 64.
	p.spawn(start)
	p.velocity = blow
	lens._knock(1,0,p.chest())
	var blocked := 0
	var closest := INF
	var turn := .0
	var step := .0
	for f in range(1,76):
		var dt := 1./60.
		if rebound and f==31:
			start = p.position
			blow = Vector3(-1.59,-1.3,.92)
		var elapsed := (f-30 if rebound and f>30 else f)*dt
		p.position = start+blow*elapsed-Vector3.UP*10.5*elapsed*elapsed
		p.velocity = blow-Vector3.UP*21.*elapsed
		p.death_left = Duel.Arsenal.RESPAWN-f*dt
		var from := lens.position
		var pose := lens.quaternion
		lens._fall(p,dt)
		if run._view_ray(lens.position,p.chest()):
			blocked += 1
		turn = maxf(turn,pose.angle_to(lens.quaternion))
		step = maxf(step,from.distance_to(lens.position))
		closest = minf(closest,lens.position.distance_to(p.chest()))
	expect(blocked==0 and closest>3.,"west oak throw with %d blocked frames, %.1f m nearest"%[blocked,closest])
	expect(turn<deg_to_rad(4.3) and step<.53,"continuous shot around the oak, peak %.1f degrees"%rad_to_deg(turn))


func recoil_after_wait():
	world.start(false)
	var lens := world.camera
	var first := Transform3D.IDENTITY
	for i in 2:
		lens.start(false)
		lens._knock(0,1,run.player.chest())
		lens._physics_process(1./60.)
		if i==0:
			first = lens.transform
	expect(lens.transform.is_equal_approx(first),"identical hits give the same recoil one tick later")


func knockback_camera():
	for toward in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT]:
		await faceoff(5,3.4)
		var p := run.player
		var rival := run.actors[1]
		var lens := world.camera
		var direction: Vector3 = toward
		rival.spawn(p.position-direction*1.4)
		rival.velocity = direction*21.
		rival.protection = 0.
		run._eliminate(p,rival)
		await ticks(1)
		expect(p.dead and p.ragdoll_active and run.last_hit==1,"loss activates a physical throw")
		var clipped := 0
		var nearest := INF
		for j in 65:
			await ticks(1)
			if not lens.is_position_in_frustum(p.chest()):
				clipped += 1
			nearest = minf(nearest,lens.position.distance_to(p.chest()))
		expect(clipped==0 and nearest>3.,"follow %s throw, %d clipped frames, %.2f m nearest"%[direction,clipped,nearest])


func combat():
	bounces = 0
	var p := run.player
	var foe := run.actors[1]
	await faceoff(5,3.)
	run._kit(1).hp = 10.
	var launch := []
	run.scored.connect(func(_w,v,_at): launch.append(run.actors[v].velocity),CONNECT_ONE_SHOT)
	pad.key(KEY_D,true)
	pad.key(KEY_SHIFT,true)
	await ticks(7)
	expect(p.dash_cooldown>0. and p.velocity.x>.0,"dash translates motion")
	await ticks(2)
	expect(foe.dead and launch.size()==1 and launch[0].x>0. and foe.ragdoll_active,"KO transfers impulse into the body")
	expect(run.scores==[1,0,0,0] and run.record==1 and run.chains[0]==1,"single score and streak")
	pad.key(KEY_D,false)
	await ticks(52)
	expect(p.dash_cooldown==0.,"holding Shift does not repeat dash")
	pad.key(KEY_SHIFT,false)
	bounces = 0
	await faceoff(5,1.41)
	foe.protection = 1.
	p.velocity = Vector3.RIGHT*22.
	await ticks(2)
	expect(not foe.dead and foe.velocity.x>0. and bounces==1,"shield converts KO to bounce")
	await faceoff(5,1.50)
	p.protection = .72
	p.velocity = Vector3.RIGHT*21.
	run._anticipate()
	expect(is_inf((p as Duel.Climber).strike_eta),"shielded player has no attack windup")
	await ticks(2)
	expect(not foe.dead and not p.dead and bounces==2 and run.scores[0]==0,"a shielded dash cannot score")
	await faceoff(5,1.51)
	p.velocity = Vector3.RIGHT*21.
	foe.velocity = Vector3.LEFT*21.
	await ticks(2)
	expect(not foe.dead and not p.dead and bounces==3,"tie bounces both fighters")
	await faceoff(0,3.)
	run._kit(1).hp = 10.
	run.scores[0]=12
	pad.key(KEY_D,true)
	pad.press(KEY_SHIFT)
	await ticks(10)
	expect(run.state==Duel.ACTIVE and run.scores[0]==13,"endless play")
	await faceoff(Duel.DEFAULT_TARGET,3.)
	run._kit(1).hp = 10.
	run.scores[0] = 18
	pad.key(KEY_D,true)
	pad.press(KEY_SHIFT)
	await ticks(10)
	expect(run.state==Duel.ACTIVE and run.scores[0]==19,"19 KOs keeps the default round open")
	run._eliminate(run.actors[2],p)
	expect(run.state==Duel.SETTLE and run.winner==0 and run.scores[0]==20,"20 KOs wins the default round")
	await faceoff(5,3.)
	run._kit(1).hp = 10.
	run.scores[0]=4
	pad.key(KEY_D,true)
	pad.press(KEY_SHIFT)
	await ticks(11)
	expect(run.state==Duel.SETTLE and run.winner==0 and run.scores[0]==5,"KO target ends the round")
	await ticks(56)
	expect(p.grounded and p.velocity.length()<.5,"last hit plants the champion during the victory hold")
	await ticks(33)
	expect(run.state==Duel.WON and world.hud.page==Page.FINISH and world.book.wins==1,"victory")
	await ticks(31)
	pad.press(KEY_ENTER)
	await ticks(8)
	expect(run.state==Duel.ACTIVE and run.scores==[0,0,0,0] and run.winner==-1,"scores reset on rematch")
	await faceoff(5,1.34)
	run._kit(0).hp = 10.
	run.scores[1]=4
	foe.velocity = Vector3.LEFT*21.
	await ticks(80)
	expect(run.state==Duel.WON and run.winner==1 and world.book.matches==2 and world.book.wins==1,"rival victory")
	pad.press(KEY_ESCAPE)
	await ticks(3)
	expect(run.state==Duel.READY and world.hud.page==Page.TITLE,"return to menu")


func practice():
	var saved := world.book.snapshot().encode_to_text()
	pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	await ticks(32)
	expect(world.arena is Canopy.Canyon and run.target==0 and run.state==Duel.ACTIVE,"select High Canyon")
	expect(run.player.position.distance_to(Canopy.Canyon.LAUNCH)<.04,"start at the canyon crossing")
	expect(not world.book.active and world.book.snapshot().encode_to_text()==saved,"copy current settings into practice")
	run._eliminate(run.actors[1],run.player)
	pad.press(KEY_M)
	expect(run.scores[0]==1 and world.book.snapshot().encode_to_text()!=saved,"score and mute in practice")
	pad.press(KEY_ESCAPE)
	for i in world.hud._items.find("home"):
		pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	await ticks(12)
	expect(not paused and world.hud.page==Page.TITLE and not world.arena.practice,"return to Three Oaks")
	expect(world.book.snapshot().encode_to_text()==saved and AudioServer.is_bus_mute(0)==world.book.muted,
			"discard practice points and settings")
	expect(run.bindings==world.book.bindings and world.hud.book==world.book,"restore arena bindings and settings")
	pad.press(KEY_ENTER)
	await ticks(60)
	expect(run.target==Duel.ROUND_TARGETS[world.book.goal] and run.can_grapple,"play a match after practice")


func outer_pursuit():
	run.bot_random.seed = 16
	run.begin(100,1,true,false)
	var perch: Vector3 = Canopy.Grove.STATIONS[7]
	run.player.spawn(perch)
	run.player.protection = .0
	run._active = true
	var closest := INF
	for tick in 900:
		await physics_frame
		for i in range(1,run.actors.size()):
			if not run.actors[i].dead:
				closest = minf(closest,run.actors[i].position.distance_to(perch))
		if closest<9.:
			break
	print("Pursuit ",closest," m scores ",run.scores," falls ",run.falls," player ",run.player.position)
	expect(closest<9.,"a rival follows the player to the east oak in a four-player match")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	run.bot_random.seed = 15
	run.shifted.connect(func(): shifts+=1)
	run.bounced.connect(func(_at): bounces+=1)
	pad = Controls.new(root,world)
	await menu()
	await swinging()
	await opening()
	await full_crossing()
	await handoffs()
	await catches()
	await steep_aim()
	await overhead_cast()
	tree_contact()
	await buildings()
	await shelter_camera()
	close_pass()
	preferences()
	display_profiles()
	await intercepts()
	glancing_strikes()
	await transit()
	await warnings()
	await crossfire()
	await crossings()
	await aerial_attack()
	passing_oak()
	recoil_after_wait()
	await knockback_camera()
	await combat()
	await practice()
	await outer_pursuit()
	print("Canopy Adventure  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
