extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const CaptureInput := preload("./capture_input.gd")
const Page := Canopy.Interface.Page
const Pad := preload("res://scripts/playback.gd")
const FOLDER := "res://../build/gauntlet/screens"
const SIZES := [Vector2i(1280,720), Vector2i(800,450), Vector2i(1024,768), Vector2i(1680,720), Vector2i(1440,900)]
const PORTRAIT_SIZES := [Vector2i(850,850), Vector2i(800,1000)]
var game: Canopy
var pad: Pad
var failed := false
var path: String
var folder := FOLDER
var shots := 0


func _initialize():
	inspect.call_deferred()


func check(ok: bool, note: String):
	if not ok:
		failed = true
		push_error("Interface at "+str(root.size)+" "+note)


func shot(label: String, page: int, delay := 4):
	for i in delay:
		await process_frame
	await RenderingServer.frame_post_draw
	var ui := game.hud
	check(ui.page==page,"wrong view for "+label)
	check(ui.size.is_equal_approx(root.get_visible_rect().size),"canvas mismatch for "+label)
	check(ui._items.size()==ui._boxes.size(),"missing hit area for "+label)
	for area in ui._boxes:
		check(ui.get_rect().encloses(area),"row clipped in "+label)
	var png := root.get_texture().get_image()
	check(png.get_size()==root.size,"window mismatch for "+label)
	check(png.save_png(path.path_join(label+".png"))==OK,"write failed for "+label)
	shots += 1


func click(index: int, offset := .0):
	var ui := game.hud
	if index>=ui._boxes.size():
		check(false,"no action at index "+str(index))
		return
	var corner := ui._boxes[index].get_center()+Vector2.RIGHT*offset
	var at := root.get_final_transform()*corner
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.relative = Vector2(9.,.0)
	motion.device = -7
	root.push_input(motion)
	check(ui._selected==index,"hit area mismatch "+str(at)+" row "+str(index))
	for held in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = held
		event.position = at
		event.device = -7
		root.push_input(event)


func settings(key: String,offset := .0):
	var i := game.hud._items.find(key)
	check(i>=0,"missing setting "+key)
	if i>=0:
		click(i,offset)


func drag_speed():
	var ui := game.hud
	var y := ui._boxes[0].get_center().y
	var start := root.get_final_transform()*Vector2(ui.size.x*.5+ui.SLIDER_START,y)
	var end := root.get_final_transform()*Vector2(ui.size.x*.5+ui.SLIDER_END+50.,y+70.)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = start
	button.pressed = true
	button.device = -7
	root.push_input(button)
	check(game.book.tuning.air_speed==.5,"click left end of slider")
	var move := InputEventMouseMotion.new()
	move.position = end
	move.relative = end-start
	move.device = -7
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move)
	check(game.book.tuning.air_speed==1.75,"drag keeps original slider outside its row")
	button.pressed = false
	button.position = end
	root.push_input(button)
	check(not ui._dragging and ui._choice==-1,"release outside slider")


func title():
	path = ProjectSettings.globalize_path(folder).path_join("%dx%d"%[root.size.x,root.size.y])
	DirAccess.make_dir_recursive_absolute(path)
	game.session.bot_random.seed = Pad.SHOWCASE_SEED
	await shot("title",Page.TITLE,28)
	check(not game.trace.visible,"flight path stays hidden after the opening fade")
	var picker := game.hud._animal_center()
	var half := game.hud.PICKER_HALF
	check(game.hud.get_rect().encloses(Rect2(picker-half,half*2.)),"animal arrows clipped")
	var face := game.camera.unproject_position(game.rigs[0].interpolated_face())
	check(absf(face.x-picker.x)<half.x,"animal portrait outside picker column")
	for direction: int in [1,-1]:
		var center := picker+Vector2.RIGHT*108.*direction
		var event := InputEventMouseButton.new()
		event.position = root.get_final_transform()*center
		event.button_index = MOUSE_BUTTON_LEFT
		event.device = -7
		for down in [true,false]:
			event.pressed = down
			root.push_input(event)
		check(game.rigs[0].species==("panda" if direction==1 else "raccoon"),"animal choice")


func canyon():
	click(game.hud._items.find("combat"))
	await shot("combat-maps",Page.MAPS)
	check(not "sunreach" in game.hud._items,"no combat in Sunreach")
	click(game.hud._items.find("canyon"))
	await shot("high-canyon",Page.PLAY,34)
	check(game.arena.practice and game.session.target==0,"start in High Canyon practice")
	pad.press(KEY_ESCAPE)
	await shot("canyon-pause",Page.PAUSE)
	click(game.hud._items.find("home"))
	await shot("return-to-title",Page.TITLE,28)
	check(game.arena is Canopy.Canyon and not paused,"return from practice")


func sunreach():
	click(game.hud._items.find("explore"))
	await shot("explore-maps",Page.MAPS)
	click(game.hud._items.find("sunreach"))
	await shot("sunreach",Page.PLAY,38)
	check(game.arena is Canopy.Sunreach and not game.session.actors[1].visible,"start alone on the south limb")
	pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
	pad.press(KEY_W)
	await shot("sunreach-transfer",Page.PLAY,96)
	check(game.session.player.hooked and game.session.recast_target_anchor.is_finite(),"show the forward recast target anchor")
	pad.press(KEY_ESCAPE)
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	await shot("sunreach-pause",Page.PAUSE)
	click(game.hud._items.find("guide"))
	await shot("sunreach-guide",Page.GUIDE)
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("home"))
	await shot("sunreach-return",Page.TITLE,28)
	check(not game.arena.solo and not paused,"return from Sunreach")


func trial():
	click(game.hud._items.find("trial"))
	await shot("trial-maps",Page.MAPS)
	click(game.hud._items.find("canyon"))
	await shot("trial-countdown",Page.PLAY,38)
	pad.press(KEY_ESCAPE)
	await shot("trial-pause",Page.PAUSE)
	click(game.hud._items.find("guide"))
	await shot("trial-guide",Page.GUIDE)
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("resume"))
	var trial := game.session.trial
	while trial.countdown>.0:
		await physics_frame
	var hero := game.session.player
	for point in trial.remaining.duplicate():
		if point in trial.remaining:
			hero.spawn(point-hero.CHEST_OFFSET)
			await physics_frame
	await shot("trial-result",Page.FINISH,43)
	click(game.hud._items.find("home"))
	await shot("trial-return",Page.TITLE,28)


func tour(capture_profiles: bool):
	click(game.hud._items.find("guide"))
	await shot("guide",Page.GUIDE)
	game.controller.using_pad = true
	await shot("guide-pad",Page.GUIDE)
	game.controller.using_pad = false
	click(0)
	await process_frame
	await process_frame
	click(game.hud._items.find("options"))
	for i in game.hud._items.find("quality"):
		pad.press(KEY_DOWN)
	await shot("settings",Page.OPTIONS)
	await graphics(capture_profiles)
	settings("bindings")
	await shot("bindings",Page.BINDINGS)
	settings("free_look")
	await shot("choose-key",Page.BINDINGS)
	pad.press(KEY_V)
	var keys := game.session.bindings
	check(keys.free_look.x==KEY_V and keys.brake==keys.DEFAULT_LOOK,"swap Free Look with Air Brake")
	settings("brake")
	pad.press(KEY_S)
	check(keys.brake==keys.DEFAULT_LOOK and game.hud._binding=="brake","backward stays reserved")
	await shot("reserved",Page.BINDINGS)
	pad.press(KEY_G)
	check(keys.brake.x==KEY_G,"rebind Air Brake")
	settings("dive")
	pad.press(KEY_G)
	check(keys.dive.x==KEY_G and keys.brake==keys.DEFAULT_DIVE,"swap Dive with Air Brake")
	await shot("rebound",Page.BINDINGS)
	settings("reset")
	check(keys.free_look==keys.DEFAULT_LOOK and keys.brake==keys.DEFAULT_BRAKE
			and keys.dive==keys.DEFAULT_DIVE,"reset keybindings")
	settings("back")
	await shot("bindings-entry",Page.OPTIONS)
	settings("movement")
	await shot("movement",Page.MOVEMENT)
	var tuning := game.book.tuning
	var speed := tuning.air_speed
	settings("air_speed",game.hud.SLIDER_START-game.hud.STEP_GAP)
	check(tuning.air_speed<speed,"mouse decreases speed")
	settings("air_speed",game.hud.SLIDER_END+game.hud.STEP_GAP)
	check(is_equal_approx(tuning.air_speed,speed),"mouse increases speed")
	drag_speed()
	settings("jump_height",game.hud.SLIDER_END+game.hud.STEP_GAP)
	check(tuning.jump_height==3.5 and tuning.jump_distance==9.,"raise the peak without changing range")
	settings("jump_distance",game.hud.SLIDER_START-game.hud.STEP_GAP)
	check(tuning.jump_height==3.5 and tuning.jump_distance==8.5,"reduce range without changing height")
	settings("current_path")
	check(not tuning.current_path,"mouse toggles the flight path")
	await shot("path-switch",Page.MOVEMENT)
	settings("reset")
	check(tuning.current_path and is_equal_approx(tuning.air_speed,speed),"reset movement")
	check(tuning.jump_height==3.25 and tuning.jump_distance==9.,"reset jump sliders")
	settings("back")
	await shot("paths-entry",Page.OPTIONS)
	settings("back")
	await process_frame


func graphics(capture_profiles: bool):
	if RenderingServer.get_current_rendering_method()!="forward_plus":
		return
	var env := game.arena.valley.environment
	var compositor := game.camera.compositor
	check(compositor!=null and compositor.compositor_effects.size()==1,"camera post processing")
	if not compositor or compositor.compositor_effects.is_empty():
		return
	var blur := compositor.compositor_effects[0]
	var original := game.display.profile
	for i in Canopy.Display.LABELS.size():
		settings("quality")
		await process_frame
		await RenderingServer.frame_post_draw
		var profile := game.display.profile
		var expected := (original+i+1)%Canopy.Display.LABELS.size()
		check(profile==expected,"graphics click %d should select %s"%[i+1,Canopy.Display.LABELS[expected]])
		var full := profile!=Canopy.Display.Profile.PERFORMANCE
		check(root.use_taa and root.msaa_3d==Viewport.MSAA_DISABLED,"temporal AA without MSAA")
		check(env.ssao_enabled==full and env.ssr_enabled==full,"scene effects follow quality")
		check(blur.needs_motion_vectors and blur.enabled==full,"motion vectors follow quality")
		var scale := Canopy.Display.scene_scale(root.size.x*root.size.y,profile)
		check(is_equal_approx(root.scaling_3d_scale,scale),"only scale the 3D scene")
		if capture_profiles:
			match profile:
				Canopy.Display.Profile.PERFORMANCE:
					await shot("settings-performance",Page.OPTIONS)
				Canopy.Display.Profile.NATIVE:
					await shot("settings-native",Page.OPTIONS)
	check(game.display.profile==original,"graphics round trip")


func inspect():
	if DisplayServer.get_name()=="headless":
		push_error("The interface test needs a display")
		quit(1)
		return
	game = load("res://scenes/main.tscn").instantiate()
	game.controller.playback = true
	root.add_child(game)
	current_scene = game
	root.add_child(CaptureInput.new())
	pad = Pad.new(root,game)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	var current := "--current" in OS.get_cmdline_user_args()
	var sizes := [root.size] if current else SIZES+PORTRAIT_SIZES
	for size in sizes:
		if root.size!=size:
			root.size = size
		for i in 18:
			await process_frame
		check(size==root.size,"requested "+str(size))
		await title()
		await canyon()
		await sunreach()
		await trial()
		if current or size in SIZES:
			await tour(size==sizes[0])
		if failed:
			break
	print("Interface review  ",shots," views  ", "failed" if failed else "passed")
	game.shutdown(int(failed))
