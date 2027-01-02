extends "./gameplay.gd"

var pickups := 0
var file := "user://trial-%d.cfg"%OS.get_process_id()


func choose(item: String):
	var hud := world.hud
	expect(item in hud._items,"menu offers "+item)
	for i in hud._items.size():
		if hud._items[hud._selected]==item:
			pad.press(KEY_ENTER)
			return
		pad.press(KEY_DOWN)


func enter(activity: String, arena: String):
	choose(activity)
	expect(world.hud.page==Page.MAPS and world.hud._items==["sunreach","canyon","back"],"both maps in "+activity)
	choose(arena)
	await ticks(6)
	expect(world.hud.page==Page.PLAY and not run.player.kit.enabled,"unarmed "+activity)
	for i in range(1,run.actors.size()):
		expect(not run.actors[i].visible,"no rival in "+activity)


func pause_clock():
	var trial := run.trial
	var count := trial.countdown
	var time := trial.elapsed
	pad.press(KEY_ESCAPE)
	await ticks(12)
	expect(paused and trial.countdown==count and trial.elapsed==time,"pause freezes trial")
	choose("resume")
	await ticks(2)
	expect(not paused and (trial.countdown<count or trial.elapsed>time),"resume advances clock")


func collect(point: Vector3):
	run.player.spawn(point-run.player.CHEST_OFFSET)
	await ticks(1)


func finish_course():
	var trial := run.trial
	var left := trial.remaining.duplicate()
	for i in range(left.size()-1,-1,-1):
		if left[i] in trial.remaining:
			await collect(left[i])
	expect(world.hud.page==Page.FINISH and trial.remaining.is_empty(),"last pickup finishes")
	var time := trial.elapsed
	await ticks(40)
	expect(time==trial.elapsed,"results freeze time")


func attempt(arena: String):
	await enter("trial",arena)
	var trial := run.trial
	var title := world.arena.title
	var start := run.player.position
	var coins := trial.remaining.duplicate()
	var total := coins.size()
	pad.key(KEY_W,true)
	pad.press(KEY_SPACE)
	await ticks(65)
	expect(ceili(trial.countdown)==2 and trial.elapsed==.0 and run.player.position==start,"countdown locks movement")
	await pause_clock()
	await ticks(60)
	expect(ceili(trial.countdown)==1,"last countdown second")
	pad.key(KEY_W,true)
	await ticks(60)
	expect(trial.countdown==.0 and trial.elapsed>.0 and run.player.position!=start,"movement and clock unlock")
	pad.key(KEY_W,false)
	await pause_clock()
	var camera := world.camera
	var pose := camera.transform
	var near := trial.nearest(run.player.chest())
	camera.look_at(near)
	expect(world.hud.Hud.coin_direction(world.hud)==Vector2.ZERO,"visible coin needs no arrow")
	camera.rotate_y(PI)
	expect(world.hud.Hud.coin_direction(world.hud).is_normalized(),"arrow guides back to missed coin")
	camera.transform = pose
	var calls := pickups
	var edge := Duel.TimeTrial.RADIUS-.005
	run.player.spawn(coins[-1]-run.player.CHEST_OFFSET+Vector3(edge,.24,0))
	expect(run.player.chest().distance_to(coins[-1])>Duel.TimeTrial.RADIUS,"begin outside pickup radius")
	run.player.velocity = Vector3.DOWN*32.
	await ticks(1)
	expect(run.player.chest().distance_to(coins[-1])>Duel.TimeTrial.RADIUS,"end outside pickup radius")
	expect(run.player.velocity.y< -30.,"pickup preserves fast descent")
	expect(pickups==calls+1 and trial.remaining.size()==total-1,"skip first coin")
	await collect(coins[-1])
	expect(pickups==calls+1,"no duplicate pickup")
	var before := trial.elapsed
	run.player.position = Vector3.DOWN*180.
	await ticks(2)
	if arena=="canyon":
		expect(run.player.dead,"canyon fall is fatal")
	await ticks(200)
	expect(not run.player.dead and run.player.position.y> -100.,"automatic return")
	expect(trial.elapsed>before+3. and trial.remaining.size()==total-1,"keep clock and progress through fall")
	expect(not title in world.book.records,"no record yet")
	await finish_course()
	var first := trial.elapsed
	expect(world.book.records.get(title)==first,"first record")
	var saved := ConfigFile.new()
	expect(saved.load(file)==OK and is_equal_approx(Canopy.Logbook.new(saved).records.get(title,-1.),first),"save on finish")
	choose("retry")
	await ticks(3)
	expect(run.trial.remaining==coins and run.trial.countdown>2.,"retry restores course")
	await ticks(540)
	await finish_course()
	expect(world.book.records.get(title)==first,"slower time retained previous best")
	choose("retry")
	await ticks(185 if arena=="canyon" else 190)
	await finish_course()
	expect(world.book.records[title]==run.trial.elapsed and run.trial.elapsed<first,"faster record")
	choose("home")
	await ticks(6)
	expect(world.hud.page==Page.TITLE and not run.trial,"leave results")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.book.save_path = file
	world.book.active = true
	run = world.session
	pad = Controls.new(root,world)
	run.coin_collected.connect(func(): pickups += 1)
	await ticks(12)
	for arena: String in ["sunreach","canyon"]:
		await enter("explore",arena)
		expect(not run.trial,"explore has no coins")
		pad.press(KEY_ESCAPE)
		choose("home")
		await ticks(6)
		await attempt(arena)
	var records := world.book.records.duplicate()
	await enter("trial","canyon")
	await ticks(7410)
	expect(run.trial.elapsed>120. and world.hud.page==Page.PLAY,"no timeout")
	pad.press(KEY_ESCAPE)
	choose("home")
	await ticks(4)
	var config := ConfigFile.new()
	expect(config.load(file)==OK,"reload save")
	var loaded := Canopy.Logbook.new(config)
	expect(records.size()==2 and loaded.records.size()==2 and loaded.matches==0,"records separate from combat")
	for title in records:
		expect(is_equal_approx(records[title],loaded.records.get(title,-1.)),"reload %s after abandoning %s %s"%[title,records,loaded.records])
	choose_combat()
	await ticks(8)
	expect(not run.trial and run.player.kit.enabled and run.actors[1].visible,"combat after trial")
	world.book.active = false
	DirAccess.remove_absolute(file)
	print("Time Trial  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
