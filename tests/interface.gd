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
	click(game.hud._items.find("canyon"))
	await shot("high-canyon",Page.PLAY,34)
	check(game.arena.practice and game.session.target==0,"start in High Canyon practice")
	pad.press(KEY_ESCAPE)
	await shot("canyon-pause",Page.PAUSE)
	click(game.hud._items.find("home"))
	await shot("return-to-oaks",Page.TITLE,28)
	check(not game.arena.practice and not paused,"return from practice")


func violet():
	var quality := game.book.quality
	var ssr := game.display.environment.ssr_enabled
	click(game.hud._items.find("violet"))
	await shot("violet-reach",Page.PLAY,38)
	check(game.arena is Canopy.Violet and game.session.target>0,"start a Violet Reach match")
	pad.key(KEY_TAB,true)
	await shot("violet-score",Page.PLAY)
	pad.key(KEY_TAB,false)
	pad.press(KEY_ESCAPE)
	await shot("violet-pause",Page.PAUSE)
	click(game.hud._items.find("retry"))
	await shot("violet-retry",Page.PLAY,35)
	check(game.arena is Canopy.Violet and game.session.player.grounded,"restart on the same bough")
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("home"))
	await shot("violet-return",Page.TITLE,28)
	check(game.arena.title=="Three Oaks" and not paused,"return from Violet Reach")
	check(ssr==game.display.environment.ssr_enabled and quality==game.book.quality,"restore the graphics profile")


func sunreach():
	click(game.hud._items.find("sunreach"))
	await shot("sunreach",Page.PLAY,38)
	check(game.arena is Canopy.Sunreach and not game.session.actors[1].visible,"start alone on the south limb")
	pad.key(KEY_ALT,true,KEY_LOCATION_LEFT)
	pad.press(KEY_W)
	await shot("sunreach-transfer",Page.PLAY,96)
	check(game.session.player.hooked and game.session.next_grip.is_finite(),"show the second grip")
	pad.press(KEY_ESCAPE)
	pad.key(KEY_ALT,false,KEY_LOCATION_LEFT)
	await shot("sunreach-pause",Page.PAUSE)
	click(game.hud._items.find("guide"))
	await shot("sunreach-guide",Page.GUIDE)
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("options"))
	await shot("sunreach-settings",Page.OPTIONS)
	var index := game.hud._items.find("ranger_size")
	check(index>=0,"show the ranger slider")
	var center := game.hud.size.x*.5-game.hud._boxes[index].get_center().x
	settings("ranger_size",center+(game.hud.SLIDER_START+game.hud.SLIDER_END)*.5)
	check(game.book.ranger_size==75,"select 75% with the slider")
	pad.press(KEY_LEFT)
	check(game.book.ranger_size==70,"adjust ranger size with the keyboard")
	await shot("sunreach-ranger-size",Page.OPTIONS)
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("resume"))
	await shot("sunreach-smaller-ranger",Page.PLAY,38)
	check(is_equal_approx(game.session.player.body_scale,.70),"resume with a smaller ranger")
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("options"))
	await process_frame
	await process_frame
	settings("ranger_size",center+game.hud.SLIDER_END)
	check(game.book.ranger_size==100,"restore the ranger size")
	pad.press(KEY_ESCAPE)
	await process_frame
	click(game.hud._items.find("home"))
	await shot("sunreach-return",Page.TITLE,28)
	check(not game.arena.solo and not paused,"return from Sunreach")


func combat():
	game.start(false)
	for pilot in game.session._brains:
		pilot.wait = 90.
	for i in 25:
		await process_frame
	var kit := game.session._kit(0)
	kit.loaded = 7
	kit.reserve = 10
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	await shot("rifle-low",Page.PLAY,4)
	check(kit.loaded==6 and kit.aiming,"aimed tap consumes one round")
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	pad.press(KEY_R)
	await shot("rifle-reload",Page.PLAY,54)
	check(kit.reload_left>.0 and kit.loaded==6,"reload stays provisional")
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	await shot("rifle-interrupted",Page.PLAY,2)
	check(kit.reload_left==.0 and kit.loaded==5,"firing clears progress")
	kit.loaded = 0
	await shot("rifle-empty",Page.PLAY)
	kit.reserve = 0
	await shot("out-of-ammo",Page.PLAY)
	pad.press(KEY_2)
	await shot("draw",Page.PLAY,12)
	await shot("laser",Page.PLAY,14)
	check(kit.weapon==1 and kit.charge==1.,"laser available with the rifle exhausted")
	kit.charge = .11
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await shot("laser-low",Page.PLAY)
	await shot("laser-locked",Page.PLAY,31)
	check(kit.locked and kit.charge==.0,"empty cell locks")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	pad.press(KEY_3)
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	await shot("guard",Page.PLAY,34)
	check(kit.guarding,"sword guard")
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await shot("heavy-ready",Page.PLAY,16)
	await shot("heavy-strike",Page.PLAY,10)
	check(kit.heavy,"holding commits to heavy strike")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	await shot("heavy-recover",Page.PLAY,18)
	pad.press(KEY_1)
	kit.hp = 22.
	kit.loaded = 17
	await shot("last-magazine",Page.PLAY,28)
	kit.hit_dir = -game.camera.basis.x
	kit.hit_left = .28
	kit.hit_power = .78
	kit.headshot = true
	kit.confirmed_left = .18
	await shot("incoming-and-headshot",Page.PLAY,2)
	game.start(false)
	for i in 25:
		await process_frame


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
	await process_frame
	click(0)
	await shot("start",Page.PLAY,60)
	check(game.session.can_grapple,"opening bark catch")
	check(not game.trace.visible,"aiming from the porch leaves the path hidden")
	await combat()
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	for tick in 7:
		await process_frame
	pad.key(KEY_W,false)
	await shot("quick",Page.PLAY,19)
	check(game.session.quick_hook and game.session.player.hooked,"Alt+W launch")
	check(game.trace.visible and game.trace.segment_count>0,"show the first swing")
	check(game.hud._jump_ready and game.hud._jump_visible==1.,"jump restored on a live cast")
	await shot("transfer",Page.PLAY,56)
	var first := game.session.player.anchor
	pad.key(KEY_W,true)
	for tick in 7:
		await process_frame
	pad.key(KEY_W,false)
	await shot("chain",Page.PLAY,15)
	check(game.session.player.hooked and first.distance_to(game.session.player.anchor)>6.,"follow the switch cue")
	check(game.hud._learned_switch and game.hud._quick_casts==2,"switch leaves the second release cue")
	for tick in 146:
		if game.session.player.in_window():
			break
		await process_frame
	check(game.session.player.in_window(),"reach the second upswing")
	await shot("coast",Page.PLAY,4)
	pad.key(KEY_ALT,false)
	game.start(false)
	game.session.player.spawn(Canopy.Grove.STATIONS[5]+Vector3.UP*.1)
	game.session.nearest_pad = 5
	game.camera.recenter()
	await shot("recover",Page.PLAY,46)
	check(game.hud._recover_time>.0,"recovery hint below the porch")
	pad.key(KEY_ALT,true)
	pad.key(KEY_F,true)
	await shot("climb",Page.PLAY,12)
	check(game.session.quick_hook and game.session.player.velocity.y>.0,"Alt+F climbs")
	pad.key(KEY_F,false)
	pad.press(KEY_SPACE)
	await shot("release-cast",Page.PLAY,2)
	check(game.session.quick_cast_needs_release() and game.hud._recover_time>.0,"release Alt before another recovery")
	pad.press(KEY_F)
	await process_frame
	check(not game.session.player.hooked,"F cannot undo a rope jump with Alt still down")
	pad.key(KEY_ALT,false)
	await shot("recover-again",Page.PLAY,1)
	check(not game.session.quick_cast_needs_release(),"Alt release restores the recovery chord")
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	await process_frame
	check(game.session.quick_hook and game.session.player.hooked,"fresh Alt+F catches again")
	pad.key(KEY_ALT,false)
	game.start(false)
	await shot("manual-start",Page.PLAY,32)
	pad.press(KEY_SPACE)
	await shot("first-jump",Page.PLAY,21)
	pad.press(KEY_SPACE)
	await shot("spent-jump",Page.PLAY,6)
	check(not game.hud._jump_ready,"spent jump shows an empty leaf")
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await shot("restored-jump",Page.PLAY,6)
	check(game.hud._jump_ready and game.hud._jump_flash>0.,"grapple refills the leaf")
	pad.key(KEY_ALT,false)
	game.start(false)
	for tick in 32:
		await process_frame
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await shot("swing",Page.PLAY,62)
	pad.key(KEY_C,true)
	pad.press(KEY_2)
	await shot("camera-modes",Page.PLAY)
	check(game.camera.swing_view==Canopy.Chase.SwingView.BANKED,"show selected swing camera")
	pad.press(KEY_3)
	pad.key(KEY_C,false)
	await shot("look-ahead",Page.PLAY)
	check(game.camera.swing_view==Canopy.Chase.SwingView.LOOK_AHEAD,"keep mode after letting go")
	pad.key(KEY_C,true)
	pad.press(KEY_1)
	pad.key(KEY_C,false)
	pad.key(KEY_CTRL,true,KEY_LOCATION_LEFT)
	pad.move(Vector2(120.,0.))
	await shot("free-look",Page.PLAY)
	check(game.session.free_look and game.session.player.hooked,"look around on a held line")
	pad.key(KEY_CTRL,false,KEY_LOCATION_LEFT)
	pad.key(KEY_TAB,true)
	await shot("scores",Page.PLAY)
	pad.key(KEY_TAB,false)
	pad.press(KEY_ESCAPE)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	await shot("pause",Page.PAUSE)
	click(3)
	await shot("edit",Page.OPTIONS)
	settings("movement")
	await shot("pause-movement",Page.MOVEMENT)
	pad.press(KEY_DOWN)
	var accel := tuning.air_accel
	pad.press(KEY_LEFT)
	check(paused and tuning.air_accel<accel,"adjust while paused")
	pad.press(KEY_RIGHT)
	check(is_equal_approx(tuning.air_accel,accel),"undo paused adjustment")
	pad.press(KEY_ESCAPE)
	check(paused and game.hud.page==Page.OPTIONS,"back to paused settings")
	pad.press(KEY_ESCAPE)
	await process_frame
	await process_frame
	click(1)
	await shot("restart",Page.PLAY,30)
	check(game.session.target==20,"default round target")
	game.session.target = 100
	game.session.scores.assign([98,99,91,93])
	game.session.falls.assign([100,106,98,105])
	game.session.scores[1] = game.session.target-1
	game.session._eliminate(game.session.player,game.session.actors[1])
	await shot("hundred",Page.PLAY)
	await shot("defeat",Page.FINISH,110)
	click(0)
	await shot("rematch",Page.PLAY,30)
	await victory()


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


func victory():
	game.session.scores[0] = game.session.target-1
	game.session._eliminate(game.session.actors[1],game.session.player)
	await shot("victory",Page.FINISH,116)
	var face := game.camera.unproject_position(game.rigs[0].interpolated_face())
	check(face.x<game.hud.size.x*.86,"winner has no room for ears and cheeks")
	click(1)
	await shot("records",Page.TITLE,28)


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
		await violet()
		await sunreach()
		if current or size in SIZES:
			await tour(size==sizes[0])
		else:
			pad.press(KEY_LEFT)
			check(game.rigs[0].species=="fox","fox portrait")
			game.start(false)
			await victory()
			pad.press(KEY_RIGHT)
		if failed:
			break
	print("Interface review  ",shots," views  ", "failed" if failed else "passed")
	game.shutdown(int(failed))
