extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Pad := preload("res://scripts/playback.gd")
const Duel := Canopy.Duel
const Kit := Duel.Arsenal
const Gear := preload("res://scripts/explorer_gear.gd")
const RUNWAY := Vector3(60,44,53)
var world: Canopy
var session: Duel
var hero: Duel.Climber
var pad: Pad
var checks := 0
var failures := 0
var cues: Array[String] = []
var cuts: Array[String] = []


func _initialize():
	play.call_deferred()


func expect(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(why)


func ticks(n: int):
	for tick in n:
		await physics_frame


func reset(loaded: int, track := false):
	world.start(false)
	for brain in session._brains:
		brain.wait = 100.
	if track:
		hero.spawn(RUNWAY+Vector3(0,.02,22))
		world.camera.start(false)
	await ticks(9)
	hero.kit.loaded = loaded
	hero.kit.reserve = 10
	cues.clear()
	expect(hero.grounded and not hero.hooked,"supported start")


func runway():
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var surface := BoxShape3D.new()
	surface.size = Vector3(16.,1.,60.)
	collider.shape = surface
	floor_body.add_child(collider)
	floor_body.position = RUNWAY+Vector3.DOWN*.5
	world.add_child(floor_body)


func interrupt(loaded: int, frame: int, action: String):
	await reset(loaded,action=="edge")
	var kit := hero.kit
	var label := "%s at tick %d with %d/10"%[action,frame,loaded]
	var gear := world.rigs[0].armed.gear
	var original := gear._mag
	pad.press(KEY_R)
	await ticks(frame)
	expect(kit.loaded==loaded and kit.reserve==10 and kit.reload_left>.0,"no early transfer before "+label)
	match action:
		"cast": pad.key(KEY_F,true)
		"jump": pad.press(KEY_SPACE)
		"edge":
			hero.position.x = RUNWAY.x+8.34
			hero.velocity = Vector3.RIGHT*12.
			pad.key(KEY_D,true)
		"swap": pad.press(KEY_2)
		"fire": pad.mouse(MOUSE_BUTTON_LEFT,true)
	await physics_frame
	match action:
		"cast":
			expect(hero.hooked,"grapple cast wins over reload")
			pad.key(KEY_F,false)
		"jump": expect(not hero.grounded and hero.velocity.y>5.,"jump wins over reload")
		"edge":
			expect(not hero.grounded,"step across a real deck edge")
			pad.key(KEY_D,false)
		"swap": expect(kit.switch_left>.0,"draw laser")
		"fire":
			expect(kit.fired==(loaded>0),"fire remaining round immediately")
			pad.mouse(MOUSE_BUTTON_LEFT,false)
	var remaining := maxi(0,loaded-int(action=="fire"))
	expect(kit.reload_left==.0 and kit.loaded==remaining and kit.reserve==10,"cancel "+label)
	expect(gear._mag==original and gear._mag.transform.is_equal_approx(gear._tools[0].transform),"restore original magazine on "+label)
	hero.position = world.arena.spawn_points[0]+Vector3.UP*.04
	hero.velocity = Vector3.ZERO
	await ticks(12)
	expect(hero.grounded and not hero.hooked and kit.reload_left==.0 and kit.loaded==remaining and kit.reserve==10,"no resume after "+label)
	for n in Kit.RELOAD_CUES.size():
		var heard: bool = frame/60.>=Kit.RELOAD_TIMES[n] and (n<3 or loaded==0)
		expect(cues.count(Kit.RELOAD_CUES[n])==int(heard),"only completed contacts play on "+label)


func reloads():
	for loaded in [7,0]:
		var duration := 108 if loaded else 138
		var stages := [7,25,49,68,88,duration-1]
		if loaded==0:
			stages.insert(5,110)
		for frame in stages:
			for action in ["jump","cast","edge","swap","fire"]:
				await interrupt(loaded,frame,action)
		await reset(loaded,true)
		var kit := hero.kit
		hero.dash_cooldown = .4
		pad.key(KEY_W,true)
		pad.key(KEY_SHIFT,true)
		pad.press(KEY_R)
		var uninterrupted := true
		var gear := world.rigs[0].armed.gear
		var rearward := .0
		var reopened := .0
		for tick in duration:
			await physics_frame
			uninterrupted = uninterrupted and hero.grounded and hero.run_speed>14.
			if tick<duration-1:
				uninterrupted = uninterrupted and kit.loaded==loaded and kit.reserve==10 and kit.reload_left>.0
			if loaded==0:
				var gap := gear._bolt.position.distance_to(gear._tools[0].position)
				if tick==108:
					rearward = gap
				if tick>=114:
					reopened = maxf(reopened,gap)
		pad.key(KEY_W,false)
		pad.key(KEY_SHIFT,false)
		print("Sprint reload ",loaded,"/10 to ",kit.loaded,"/",kit.reserve," speed ",hero.velocity.length()," cues ",cues)
		expect(uninterrupted and hero.velocity.length()>14. and kit.loaded==loaded+10 and kit.reserve==0,"finish at sprint speed")
		expect(cues==Kit.RELOAD_CUES.slice(0,3 if loaded else 4),"magazine contacts and bolt release")
		if loaded==0:
			print("Bolt held open ",rearward," m, travel after release ",reopened," m")
			expect(rearward>.055 and reopened<.001,"bolt stays closed through the empty reload transfer")
		await ticks(2)


func transitions(laser: bool):
	await reset(30,true)
	if laser:
		pad.press(KEY_2)
		await ticks(24)
	var kit := hero.kit
	var rising := 0
	var falling := 0
	var diving := 0
	var landing := -1
	var continuity := true
	var longest_gap := .0
	var rig := world.rigs[0]
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	for tick in 124:
		match tick:
			6: pad.key(KEY_W,true)
			24:
				hero.dash_cooldown = .42
				pad.key(KEY_SHIFT,true)
			40: pad.key(KEY_SPACE,true)
			51: pad.key(KEY_SPACE,false)
		if falling==6 and diving==0:
			pad.key(KEY_X,true)
		await physics_frame
		if tick==39:
			expect(hero.grounded and hero.velocity.length()>14.,"sprint while firing")
		if not hero.grounded:
			if hero.diving:
				diving += 1
			elif hero.velocity.y>.0:
				rising += 1
			else:
				falling += 1
		elif diving>0 and landing<0:
			landing = tick
		if laser:
			continuity = continuity and kit.beam and kit.recoil==Vector2.ZERO and is_equal_approx(kit.charge,1.-(tick+1)/240.)
		else:
			continuity = continuity and kit.firing and kit.fired==(tick%6==0) and kit.loaded==29-floori(tick/6.)
		var hand := rig._frames[rig._bones.HandR]*Vector3(-.037,-.078,.004)
		longest_gap = maxf(longest_gap,hand.distance_to(rig.armed.gear._tool*Gear.TRIGGER))
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	for code in [KEY_SHIFT,KEY_X,KEY_W]:
		pad.key(code,false)
	await physics_frame
	print("Weapon ",kit.weapon," rise ",rising," fall ",falling," dive ",diving," landed ",landing," grip ",longest_gap," m")
	expect(rising>6 and falling==6 and diving>2 and landing<116 and landing>50,"fire through jump, fall, dive and landing")
	expect(continuity and longest_gap<.01,"fire cadence and grip through transitions")
	expect(not kit.firing and not kit.beam and not kit.fired,"stop on release")


func protection():
	await reset(7)
	pad.press(KEY_R)
	await ticks(30)
	var victim := hero.kit
	session._eliminate(hero,session.actors[1])
	expect(victim.reload_left==.0 and victim.loaded==7 and victim.reserve==10,"death cancels without transferring")
	await ticks(179)
	expect(hero.dead,"stay down for three seconds")
	await physics_frame
	expect(not hero.dead and hero.protection>1.98 and hero.kit.hp==100. and hero.kit.loaded==30 and hero.kit.reserve==90 and hero.kit.charge==1.,"full inventory and protection at the respawn tick")
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await physics_frame
	expect(hero.protection==.0 and hero.kit.loaded==29,"first shot cancels protection")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	await reset(0)
	hero.kit.reserve = 0
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await ticks(15)
	expect(cues.count("empty")==1 and not hero.kit.firing,"one dry click on an exhausted trigger")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	pad.press(KEY_2)
	await ticks(24)
	expect(hero.kit.weapon==1 and hero.kit.charge==1.,"laser still available")
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await ticks(8)
	expect(hero.kit.beam and hero.kit.charge<1. and hero.kit.recoil==Vector2.ZERO,"engage while out of ammo")
	pad.press(KEY_Q)
	await physics_frame
	expect(not hero.kit.beam and hero.kit.switch_left>.0,"swap ends the beam immediately")
	pad.mouse(MOUSE_BUTTON_LEFT,false)


func airborne_draw():
	await reset(7)
	var kit := hero.kit
	pad.key(KEY_F,true)
	await ticks(8)
	pad.press(KEY_R)
	await physics_frame
	expect(hero.hooked and kit.reload_left==.0,"a live cast rejects a reload request")
	pad.press(KEY_3)
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	await ticks(25)
	expect(hero.hooked and kit.weapon==Kit.Weapon.SWORD and kit.guarding,"draw and guard while attached")
	pad.press(KEY_SPACE)
	pad.key(KEY_F,false)
	await physics_frame
	expect(not hero.grounded and not hero.hooked and kit.guarding,"guard through release")
	pad.press(KEY_1)
	await physics_frame
	expect(not kit.guarding and kit.switch_left>.0,"stowing cancels guard")
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	await ticks(23)
	expect(not hero.grounded and kit.weapon==Kit.Weapon.RIFLE and kit.loaded==7 and kit.reserve==10,"complete the draw in flight")
	pad.press(KEY_R)
	await physics_frame
	expect(kit.reload_left==.0,"reject reload during free flight")


func looking_up():
	await reset(30,true)
	var eye := world.camera
	hero.position += Vector3.UP*22.
	hero.velocity = Vector3.UP*16.
	hero.grounded = false
	eye.start(false)
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	await ticks(18)
	var nearest := INF
	var visible := true
	for tick in 42:
		pad.move(Vector2(0.,-18.))
		await physics_frame
		nearest = minf(nearest,eye.position.distance_to(hero.chest()))
		visible = visible and eye.hero_visible and eye.hero_occlusion<.01
	print("Open sky aim ",nearest," m, elevation ",rad_to_deg(eye.rotation.x))
	expect(visible and nearest>2. and nearest<2.6,"keep the rifle shoulder in view when aiming straight up in open air")
	expect(-eye.basis.z.y>.9999 and hero.kit.aim_dir.y>.9999,"retain full vertical aim above the shoulder")
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	await ticks(18)
	expect(-eye.basis.z.y>.9999 and eye.position.distance_to(hero.chest())<.1,"return to the overhead grapple view")


func pursuit():
	session.bot_random.seed = 16
	await reset(30,true)
	var hunter := session.actors[1] as Duel.Climber
	hunter.spawn(hero.position+Vector3.FORWARD*9.5+Vector3.UP*.02)
	hunter.rotation.y = PI
	session._shooters[1].sight = Vector3.BACK
	await ticks(4)
	hero.protection = .0
	hunter.protection = .0
	session._brains[1].wait = .45
	session._active = true
	cuts.clear()
	var nearest := INF
	var light := false
	for tick in 195:
		await physics_frame
		nearest = minf(nearest,hero.position.distance_to(hunter.position))
		light = light or hero.kit.hp==60.
		if hero.dead:
			break
	print("Sword pursuit ",cuts," nearest ",nearest," m, damage ",session.damage[1])
	expect(nearest>1.08 and nearest<Kit.REACH and light and cuts==["light","heavy"],"close from nine metres and leave space for both cuts")
	expect(hero.dead and session.scores[1]==1 and session.damage[1]==100.,"finish with the same blade damage as the player")


func brace():
	await reset(30,true)
	hero.protection = .0
	var rig := world.rigs[0]
	var chest: int = rig._bones.Chest
	for side: float in [-1.,1.]:
		var start := rig._frames[chest].basis.x.y
		var lean := .0
		for tick in 32:
			var across := side*(1.-tick/15.5)
			var point := rig.to_global(rig._frames[chest]*Vector3(across*.09,.0,-.13))
			var hit := {"victim":0,"position":point,"zone":"torso","side":signf(across)}
			session._gun_contact(1,hit,rig.global_basis.z,50./60.,"laser",.5)
			await physics_frame
			if tick==15:
				lean = rig._frames[chest].basis.x.y-start
		var finish := rig._frames[chest].basis.x.y-start
		expect(lean*side<-.025 and finish*lean>.0,"hold the brace as the beam crosses the chest")
		await ticks(26)


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(preload("./capture_input.gd").new())
	world.arena.practice = false
	session = world.session
	hero = session.player
	pad = Pad.new(root,world)
	session.cue.connect(func(i,kind,_at,_dir):
		if i==0: cues.append(kind)
		if i==1 and kind in ["light","heavy"]: cuts.append(kind))
	runway()
	await reloads()
	await transitions(false)
	await transitions(true)
	await protection()
	await airborne_draw()
	await looking_up()
	await pursuit()
	await brace()
	print("Live combat actions  %d checks  %d failures"%[checks,failures])
	world.shutdown(int(failures>0))
