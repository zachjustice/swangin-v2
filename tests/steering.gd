extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Controls := preload("res://scripts/playback.gd")
const Page := Canopy.Interface.Page
const Keys := Canopy.Duel.ArenaKeys
const PIXEL := Canopy.Controller.RADIANS_PER_PIXEL
var world: Canopy
var run: Canopy.Duel
var hero: Canopy.Duel.Climber
var lens: Canopy.Chase
var controls: Controls
var checks := 0
var failures := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Steering failed: "+label)


func ticks(count: int):
	for tick in count:
		await process_frame


func start():
	world.start(false)
	for brain in run._brains:
		brain.wait = 100.
	await ticks(12)


func select(item: String):
	for i in world.hud._items.size():
		if world.hud._items[world.hud._selected]==item:
			controls.press(KEY_ENTER)
			return
		controls.press(KEY_DOWN)
	expect(false,"menu item "+item)


func bindings():
	var keys := world.book.bindings
	expect(not world.book.active and keys==run.bindings,"live bindings without disk writes")
	expect(keys.free_look==Keys.DEFAULT_LOOK and keys.quick_cast==Keys.DEFAULT_CAST,"default holds")
	select("options")
	select("bindings")
	select("free_look")
	controls.press(KEY_W)
	expect(world.hud._binding=="free_look" and keys.free_look==Keys.DEFAULT_LOOK,
			"movement keys stay reserved")
	controls.press(KEY_ESCAPE)
	expect(world.hud.page==Page.BINDINGS and world.hud._binding=="","cancel key capture")
	select("quick_cast")
	controls.press(KEY_CTRL)
	expect(keys.free_look==Keys.DEFAULT_CAST and keys.quick_cast==Keys.DEFAULT_LOOK,
			"swap held actions without double binding")
	select("free_look")
	controls.press(KEY_V)
	expect(keys.brake==Keys.DEFAULT_CAST,"free look swaps with the new brake")
	select("brake")
	controls.press(KEY_G)
	select("dive")
	controls.press(KEY_H)
	var cfg := ConfigFile.new()
	expect(cfg.parse(world.book.snapshot().encode_to_text())==OK,"encode bindings")
	var copy := Canopy.Logbook.new()
	copy.restore(cfg)
	expect(copy.bindings.free_look.x==KEY_V and copy.bindings.quick_cast==Keys.DEFAULT_LOOK,
			"persist both rebound keys")
	expect(copy.bindings.brake.x==KEY_G,"persist the brake")
	expect(copy.bindings.dive.x==KEY_H,"persist the dive")
	cfg.erase_section_key("bindings","version")
	cfg.erase_section_key("bindings","dive")
	cfg.erase_section_key("bindings","brake")
	var legacy := Canopy.Logbook.new()
	legacy.restore(cfg)
	expect(legacy.bindings.free_look.x==KEY_V and legacy.bindings.quick_cast==Keys.DEFAULT_LOOK
			and legacy.bindings.brake==Keys.DEFAULT_CAST,"keep V assigned in an older save")
	cfg.set_value("bindings","brake",Keys.DEFAULT_DIVE)
	legacy = Canopy.Logbook.new()
	legacy.restore(cfg)
	expect(legacy.bindings.brake==Keys.DEFAULT_DIVE and legacy.bindings.dive==Keys.DEFAULT_CAST,
			"keep old X binding and move dive to the spare key")
	cfg.set_value("bindings","brake",Vector2i(KEY_V,KEY_LOCATION_UNSPECIFIED))
	cfg.set_value("bindings","quick_cast","Ctrl")
	cfg.set_value("bindings","free_look",Vector2i(KEY_R,0))
	copy.restore(cfg)
	expect(copy.bindings.free_look.x==KEY_V and copy.bindings.quick_cast==Keys.DEFAULT_LOOK,
			"ignore invalid and conflicting save data")
	await start()
	controls.key(KEY_CTRL,true,KEY_LOCATION_LEFT)
	controls.press(KEY_W)
	controls.key(KEY_V,true)
	await ticks(2)
	expect(run.quick_hook and hero.hooked and run.free_look and not hero.air_braking,"rebound keys work together")
	controls.key(KEY_G,true)
	await ticks(1)
	expect(run.free_look and hero.hooked and hero.air_braking,"brake works alongside look and cast")
	controls.press(KEY_ESCAPE)
	controls.key(KEY_CTRL,false,KEY_LOCATION_LEFT)
	controls.key(KEY_V,false)
	controls.key(KEY_G,false)
	select("options")
	select("bindings")
	select("reset")
	expect(keys.free_look==Keys.DEFAULT_LOOK and keys.quick_cast==Keys.DEFAULT_CAST,
			"restore just the held controls while paused")
	controls.press(KEY_ESCAPE)
	controls.press(KEY_ESCAPE)
	controls.press(KEY_ESCAPE)
	await ticks(2)
	expect(not paused and not run.free_look and not hero.hooked,"no stuck hold after resume")


func facing():
	await start()
	var start_at := hero.position
	controls.move(Vector2(.77,.0)/PIXEL)
	await ticks(1)
	expect(absf(angle_difference(hero.rotation.y,lens.yaw))<.001,"face a mouse turn on the same tick")
	await ticks(18)
	expect(hero.position.distance_to(start_at)<.01 and not run.started,"looking cannot start a run")
	expect(absf(angle_difference(world.rigs[0].global_rotation.y,lens.yaw))<.02,
			"the visible body follows the reticle at rest")
	controls.key(KEY_D,true)
	await ticks(5)
	expect(hero.velocity.dot(hero.basis.x)>3. and absf(angle_difference(hero.rotation.y,lens.yaw))<.001,
			"strafe while facing forward")
	controls.key(KEY_D,false)
	controls.key(KEY_CTRL,true,KEY_LOCATION_RIGHT)
	expect(not run.free_look,"right Ctrl is distinct")
	controls.key(KEY_CTRL,false,KEY_LOCATION_RIGHT)
	controls.key(KEY_CTRL,true,KEY_LOCATION_LEFT)
	controls.key(KEY_W,true)
	var yaw := hero.rotation.y
	controls.move(Vector2(1.,.0)/PIXEL)
	await ticks(3)
	expect(run.free_look and not hero.hooked and absf(angle_difference(yaw,lens.yaw))>.98,
			"Left Ctrl and W permit a glance without a cast")
	expect(absf(angle_difference(hero.rotation.y,yaw))<.001 and hero._steer.dot(-hero.basis.z)>.999,
			"glancing preserves facing and held movement")
	expect(run.held_movement().is_equal_approx(hero._steer),"trajectory uses the held heading")
	controls.key(KEY_CTRL,false,KEY_LOCATION_LEFT)
	await ticks(1)
	expect(absf(angle_difference(hero.rotation.y,lens.yaw))<.001 and hero._steer.dot(-hero.basis.z)>.999,
			"release returns control to the current view")
	controls.key(KEY_W,false)


func swing():
	await start()
	controls.key(KEY_ALT,true)
	controls.press(KEY_W)
	await ticks(40)
	var anchor := hero.swing_pivot
	var prior := hero.velocity
	expect(hero.hooked and hero._steer==Vector3.ZERO,"swing forward with no direction held")
	controls.move(Vector2(PI*.5,.0)/PIXEL)
	await ticks(1)
	expect(hero.velocity.x>prior.x+.6 and hero.velocity.z< -6.,"a flick starts a turn without snapping")
	await ticks(14)
	expect(hero.velocity.x>7. and hero.swing_pivot==anchor,"turn right without recasting")
	expect(is_zero_approx(hero.swing_turn) and hero.chest().distance_to(anchor)<hero.rope_length+.02,
			"finish the turn within the rope constraint")
	controls.key(KEY_ALT,false)
	await start()
	controls.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(40)
	var path := Canopy.SwingTrace.SwingPath.predict(hero).points
	var yaw := hero.rotation.y
	controls.key(KEY_CTRL,true)
	controls.move(Vector2(PI*.5,.0)/PIXEL)
	await ticks(9)
	expect(hero.chest().distance_to(path[3])<.01 and absf(angle_difference(hero.rotation.y,yaw))<.001,
			"free look follows the unaltered swing")
	controls.move(Vector2(-.48,.0)/PIXEL)
	controls.key(KEY_CTRL,false)
	await ticks(6)
	expect(hero.chest().distance_to(path[5])<.01 and hero.swing_turn==.0,
			"key-up on the last mouse motion cannot steer the rope")
	controls.move(Vector2(.0,-.7)/PIXEL)
	await ticks(3)
	expect(hero.chest().distance_to(path[6])<.01,"looking up cannot add lift or steer")
	controls.mouse(MOUSE_BUTTON_XBUTTON1,false)


func straight_cast():
	lens.auto_pan = false
	for speed in [12.,18.,25.]:
		await start()
		run.actors[1].spawn(Canopy.Grove.STATIONS[5])
		run.actors[2].spawn(Canopy.Grove.STATIONS[4])
		hero.spawn(Canopy.Grove.STATIONS[1])
		run.nearest_pad = 1
		lens.start(false)
		await ticks(12)
		controls.move(Vector2(wrapf(lens.yaw-PI,-PI,PI)/PIXEL,.0))
		await ticks(2)
		var start_at := hero.chest()
		var ahead := Basis(Vector3.UP,run._heading())*Vector3.FORWARD
		hero.velocity = ahead*speed
		controls.key(KEY_ALT,true)
		controls.key(KEY_W,true)
		var clear := true
		for tick in 90:
			await process_frame
			clear = clear and hero.hooked and not hero.get_slide_collision_count()
		var travel := hero.chest()-start_at
		var side := ahead.cross(Vector3.UP)
		expect(absf((hero.swing_pivot-start_at).dot(side))>2.,"off-axis anchor on blue")
		expect(clear and travel.dot(ahead)>21.,"stay clear through the full arc")
		if speed>hero.run_speed:
			expect(absf(travel.dot(side))<3.8,"resist the side pull at %d m/s"%speed)
		controls.key(KEY_W,false)
		controls.key(KEY_ALT,false)
	lens.auto_pan = true


func _stick(value: Vector2):
	for axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.device = 7
		event.axis = axis
		event.axis_value = value.x if axis==JOY_AXIS_LEFT_X else value.y
		root.push_input(event)


func dash_trim():
	lens.auto_pan = false
	var speed := .0
	var travel := .0
	for strength in [.59,.8,.95,.99,.995,.996,1.]:
		await start()
		controls.move(Vector2(wrapf(lens.yaw,-PI,PI)/PIXEL,.0))
		await ticks(2)
		controls.key(KEY_ALT,true)
		controls.key(KEY_W,true)
		await ticks(12)
		controls.press(KEY_SHIFT)
		await ticks(7)
		controls.key(KEY_W,false)
		await ticks(2)
		controls.key(KEY_ALT,false)
		await ticks(23)
		var from := hero.position
		expect(hero.velocity.y< -3. and hero.velocity.z< -23.9,"descending dash approach")
		_stick(Vector2.UP.rotated(deg_to_rad(5.))*strength)
		await ticks(12)
		_stick(Vector2.ZERO)
		var flat := hero.velocity.slide(Vector3.UP)
		expect(absf(rad_to_deg(atan2(flat.x,-flat.z))-5.)<.1,"follow a slight stick turn")
		expect(flat.length()>=speed and from.z-hero.position.z>=travel,"stronger input keeps pace")
		if strength>=.995:
			expect(flat.length()>23.5 and flat.length()-speed<.2,"smooth near full input")
		speed = flat.length()
		travel = from.z-hero.position.z
	lens.auto_pan = true


func camera_modes():
	lens.auto_pan = false
	run.bindings.assign("free_look",Vector2i(KEY_2,KEY_LOCATION_UNSPECIFIED))
	var reference := Vector3.ZERO
	var speed := Vector3.ZERO
	var zoom := .0
	for i in 3:
		await start()
		controls.key(KEY_W,true)
		controls.key(KEY_ALT,true)
		await ticks(38)
		controls.key(KEY_W,false)
		var anchor := hero.swing_pivot
		var heading := lens.yaw
		controls.key(KEY_C,true)
		await ticks(4)
		controls.key(KEY_1+i,true)
		await ticks(3)
		expect(not run.free_look and world.hud._view_held,"camera chord takes priority over held actions")
		controls.key(KEY_C,false)
		controls.key(KEY_1+i,false)
		await ticks(2)
		expect(world.book.swing_view==i and lens.swing_view==i,"switch live view %d"%(i+1))
		expect(not run.recentering and is_equal_approx(heading,lens.yaw) and hero.swing_pivot==anchor,
				"view change leaves the aim and rope alone")
		for tick in 22:
			controls.move(Vector2(-.047/PIXEL,.0))
			await ticks(1)
		var roll := rad_to_deg(lens.rotation.z)
		var lead := rad_to_deg(angle_difference(lens.yaw,lens.rotation.y))
		print("%s   bank %.2f°   look ahead %.2f°   fov %.2f°"%[lens.VIEW_NAMES[i],roll,lead,lens.fov])
		expect(hero.hooked and absf(angle_difference(heading+.047*22,hero.rotation.y))<.001,
				"framing never supplies steering input")
		expect((roll>1.5 and roll<=4.01) if i==1 else absf(roll)<.1,"bank only in Banked")
		expect((lead>2. and lead<=5.51) if i==2 else absf(lead)<.1,"lead only in Look ahead")
		if i==0:
			reference = hero.position
			speed = hero.velocity
			zoom = lens.fov
		else:
			expect(hero.position.distance_to(reference)<.01 and hero.velocity.distance_to(speed)<.01
					and absf(lens.fov-zoom)<.1,"same swing and zoom in every view")
		controls.key(KEY_ALT,false)
	var copy := Canopy.Logbook.new()
	copy.restore(world.book.snapshot())
	expect(copy.swing_view==2,"remember the last camera choice")
	controls.key(KEY_2,true)
	expect(run.free_look,"digit binding without C")
	controls.key(KEY_2,false)
	controls.key(KEY_C,true)
	for digit in [KEY_2,KEY_3,KEY_1]:
		controls.press(digit)
		expect(lens.swing_view==digit-KEY_1,"compare views with C still held")
	controls.key(KEY_C,false)
	expect(not run.recentering,"releasing a chord cannot recenter")
	controls.press(KEY_C)
	expect(run.recentering,"tapping C alone still recenters")
	run.bindings.reset()
	lens.auto_pan = true


func arsenal():
	var keys := run.bindings
	var legacy := ConfigFile.new()
	legacy.set_value("bindings","quick_cast",Vector2i(KEY_2,0))
	legacy.set_value("bindings","free_look",Vector2i(KEY_Z,0))
	legacy.set_value("bindings","brake",Vector2i(KEY_T,0))
	var migrated := Canopy.Logbook.new(legacy)
	var old := migrated.bindings
	expect(old.quick_cast.x==KEY_2 and old.free_look.x==KEY_Z and old.brake.x==KEY_T,
			"keep pre-combat binds on new weapon and swing keys")
	expect(old.keys.laser==Keys.DEFAULT_CAST and old.keys.reel_in==Keys.DEFAULT_LOOK and
			old.keys.high_cast==Keys.DEFAULT_BRAKE,"move displaced shortcuts onto the spare keys")
	for action in old.keys:
		expect(old.action_for(old.keys[action])==action,"unique migrated binding for "+action)
	expect(not keys.assign("fire",Vector2i(-MOUSE_BUTTON_WHEEL_UP,0)),"a wheel tick cannot latch fire")
	expect(not keys.assign("next",Vector2i(KEY_F,0)),"a wheel swap cannot strand grapple")
	expect(keys.assign("fire",Vector2i(KEY_G,0)) and keys.assign("grapple",Vector2i(-MOUSE_BUTTON_LEFT,0)),
			"move trigger to a key and cast to mouse")
	expect(keys.assign("next",Vector2i(KEY_F,0)),"a free letter can cycle")
	var copy := Canopy.Logbook.new(world.book.snapshot())
	expect(copy.bindings.keys==keys.keys,"restore the full permutation without transient swaps")
	await start()
	controls.mouse(MOUSE_BUTTON_LEFT,true)
	controls.key(KEY_G,true)
	await ticks(2)
	expect(hero.hooked and hero.kit.loaded==29,"rebound fire and grapple work together")
	controls.key(KEY_G,false)
	controls.mouse(MOUSE_BUTTON_LEFT,false)
	keys.reset()
	await start()
	controls.key(KEY_ALT,true)
	controls.press(KEY_Q)
	await ticks(25)
	expect(hero.kit.weapon==1 and run.reel_input==.0 and not hero.hooked,
			"quick modifier and Q select the previous weapon only")
	controls.press(KEY_1)
	await ticks(25)
	hero.kit.loaded = 7
	controls.press(KEY_R)
	await ticks(1)
	expect(hero.kit.reload_left>1.7 and not hero.dead and not hero.hooked,
			"quick modifier and R only reload")
	controls.press(KEY_W)
	await ticks(4)
	expect(hero.hooked and run.quick_hook and hero.kit.reload_left==.0,"cast interrupts a reload")
	var old_length := hero.rope_length
	controls.mouse(MOUSE_BUTTON_WHEEL_UP,true)
	controls.mouse(MOUSE_BUTTON_WHEEL_UP,false)
	await ticks(1)
	expect(hero.rope_length<old_length-1.8 and hero.kit.switch_left==.0,"wheel reels during quick cast")
	controls.key(KEY_ALT,false)
	await start()
	controls.key(KEY_F,true)
	await ticks(4)
	controls.key(KEY_Z,true)
	await ticks(2)
	expect(hero.hooked and run.reel_input== -1.,"Z reels on an ordinary grapple")
	controls.key(KEY_Z,false)
	controls.mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
	controls.mouse(MOUSE_BUTTON_WHEEL_DOWN,false)
	await ticks(25)
	expect(hero.hooked and hero.kit.weapon==1 and run.reel_input==.0,"wheel changes weapons on a held line")
	controls.key(KEY_F,false)
	await start()
	controls.mouse(MOUSE_BUTTON_LEFT,true)
	controls.mouse(MOUSE_BUTTON_LEFT,false)
	await ticks(15)
	expect(hero.kit.loaded==29 and not hero.hooked,"tap within one step fires only one bullet")
	controls.mouse(MOUSE_BUTTON_RIGHT,true)
	controls.mouse(MOUSE_BUTTON_LEFT,true)
	controls.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(26)
	var anchor := hero.swing_pivot
	var yaw := hero.rotation.y
	controls.move(Vector2(PI/PIXEL,.0))
	await ticks(1)
	expect(absf(angle_difference(lens.yaw,yaw))>3. and hero.hooked and hero.swing_pivot==anchor and
			hero.kit.firing and hero.kit.aiming and is_zero_approx(hero.swing_turn),
			"mouse can turn to fire behind without steering off the line")
	controls.mouse(MOUSE_BUTTON_LEFT,false)
	controls.mouse(MOUSE_BUTTON_RIGHT,false)
	controls.mouse(MOUSE_BUTTON_XBUTTON1,false)


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	lens = world.camera
	controls = Controls.new(root,world)
	await bindings()
	await facing()
	await swing()
	await camera_modes()
	await straight_cast()
	await dash_trim()
	await arsenal()
	print("Camera steering  ",checks," checks  ",failures," failures")
	world.shutdown(int(failures>0))
