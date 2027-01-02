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
	expect(not "goal" in world.hud._items and not "difficulty" in world.hud._items,"only practice options are shown")
	pad.press(KEY_ESCAPE)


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


func choose_combat():
	for i in world.hud._items.find("combat"):
		pad.press(KEY_DOWN)
	pad.press(KEY_ENTER)
	expect(world.hud.page==Page.MAPS and world.hud._items==["canyon","back"],"practice only offers High Canyon")
	pad.press(KEY_ENTER)


func practice():
	var saved := world.book.snapshot().encode_to_text()
	choose_combat()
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
	expect(not paused and world.hud.page==Page.TITLE and world.arena is Canopy.Canyon,"return to the High Canyon title")
	expect(world.book.snapshot().encode_to_text()==saved and AudioServer.is_bus_mute(0)==world.book.muted,
			"discard practice points and settings")
	expect(run.bindings==world.book.bindings and world.hud.book==world.book,"restore arena bindings and settings")
	choose_combat()
	await ticks(60)
	expect(run.target==0 and run.can_grapple,"restart High Canyon after returning home")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	pad = Controls.new(root,world)
	await menu()
	preferences()
	display_profiles()
	await practice()
	print("Canopy Adventure  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
