extends Node3D

const Grove := preload("res://scripts/grove.gd")
const Canyon := preload("res://scripts/canyon.gd")
const Sunreach := preload("res://scripts/sunreach.gd")
const Violet := preload("res://scripts/violet.gd")
const Duel := preload("res://scripts/duel.gd")
const Chase := preload("res://scripts/chase.gd")
const Explorer := preload("res://scripts/explorer.gd")
const Tether := preload("res://scripts/tether.gd")
const SwingTrace := preload("res://scripts/swing_trace.gd")
const Interface := preload("res://scripts/field_ui.gd")
const Controller := preload("res://scripts/controller.gd")
const Display := preload("res://scripts/display.gd")
const Logbook := preload("res://scripts/logbook.gd")
const Audio := preload("res://scripts/soundscape.gd")
const HALF_RANGER := "--half-ranger"
const OPEN_VIEW := [7.,15.,26.,39.,72.,Chase.HORIZON]
const Impacts := preload("res://scripts/impacts.gd")

var arena: Grove = _initial_arena()
var session := Duel.new()
var camera := Chase.new()
var hud := Interface.new()
var controller := Controller.new()
var display := Display.new()
var _main_book := Logbook.new()
var book := _main_book
const CombatEffects := preload("res://scripts/combat_effects.gd")
var combat_effects: CombatEffects
var impacts := Impacts.new()
var rigs: Array[Explorer] = []
var lines: Array[Tether] = []
var trace := SwingTrace.new()
var sounds: Audio
var quitting := false
var _launched: Duel.Actor
var _reveal := 0.
var headless := DisplayServer.get_name()=="headless"
var profiling := OS.get_cmdline_user_args().has("--profile-arena")
var interactive := (not headless and not profiling and not OS.get_cmdline_args().has("--script")
	and Engine.get_write_movie_path().is_empty())
var _fade := [0.,0.,0.,0.]
var _aura := [0.,0.,0.,0.]


func _initial_arena() -> Grove:
	var args := OS.get_cmdline_user_args()
	if "--sunreach" in args:
		return Sunreach.new()
	if "--violet" in args:
		return Violet.new()
	return Canyon.new() if "--canyon" in args else Grove.new()


func _ready():
	process_physics_priority = 16
	process_priority = 16
	set_process(false)
	if interactive:
		var args := OS.get_cmdline_args()
		if args.has("--fullscreen") or args.has("-f"):
			book.fullscreen = true
		if args.has("--windowed") or args.has("-w"):
			book.fullscreen = false
	add_child(display)
	display.setup(interactive,book.fullscreen,camera)
	_mount_arena()
	add_child(camera)
	add_child(session)
	session.setup(arena,camera)
	camera.setup(session)
	for actor in session.actors:
		var rig := Explorer.new()
		actor.add_child(rig)
		rig.setup(actor)
		rig.process_physics_priority = 14
		rig.nearby = session.actors
		for part: MeshInstance3D in rig.skeleton.get_children():
			part.layers = 2
		rigs.append(rig)
		var fx := Tether.new()
		lines.append(fx)
		add_child(fx)
		fx.setup(actor,rig)
	session.rigs = rigs
	if arena is Sunreach and HALF_RANGER in OS.get_cmdline_user_args():
		book.ranger_size = Logbook.MIN_RANGER_SIZE
	_dress_cast()
	trace.rope = lines[0].rope
	add_child(trace)
	if not headless:
		trace.prime(session.player.chest())
		get_tree().process_frame.connect(_clear_foreground)
	add_child(impacts)
	impacts.setup(session,rigs)
	session.practice_reset.connect(impacts.reset)
	session.practice_reset.connect(display.camera_cut)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.setup(session,book,rigs[0],trace)
	add_child(controller)
	if profiling or not Engine.get_write_movie_path().is_empty():
		controller.playback = true
	controller.setup(session,camera,hud)
	hud.action.connect(_action)
	hud.recenter.connect(camera.recenter)
	hud.view_selected.connect(_select_view)
	hud.tuning_changed.connect(_tune)
	hud.ranger_size_changed.connect(_change_ranger_size)
	hud.hover.connect(_rollover)
	session.finished.connect(_finish)
	session.restored.connect(_return)
	session.scored.connect(_scored)
	if not headless:
		get_tree().auto_accept_quit = false
		sounds = Audio.new()
		add_child(sounds)
		sounds.setup(session,camera)
		combat_effects = CombatEffects.new()
		add_child(combat_effects)
		combat_effects.setup(session)
	_capture(false)
	_apply_settings()
	if arena.practice or arena is Violet:
		start(false)
	if profiling:
		add_child(preload("res://scripts/benchmark.gd").new())


func _mount_arena():
	arena.name = "Grove"
	add_child(arena)
	arena.valley.lighting.connect(_light_changed)
	display.environment = arena.valley.environment
	get_window().title = "Canopy Adventure  ·  "+arena.title if arena.practice or arena is Violet else "Canopy Adventure"
	book = Logbook.new(_main_book.snapshot()) if arena.practice else _main_book
	session.bindings = book.bindings
	hud.book = book


func _set_ranger_scale(value: float):
	session.player.set_body_scale(value)
	rigs[0].scale = Vector3.ONE*value
	rigs[0]._first = true
	if arena is Sunreach:
		get_window().title = "Canopy Adventure  ·  Sunreach"
		if book.ranger_size<Logbook.MAX_RANGER_SIZE:
			get_window().title += "  ·  %d%% ranger"%book.ranger_size


func _change_ranger_size(percent: int):
	book.ranger_size = clampi(percent,Logbook.MIN_RANGER_SIZE,Logbook.MAX_RANGER_SIZE)
	_main_book.ranger_size = book.ranger_size
	_main_book.save()


func _ranger_scale() -> float:
	return book.ranger_size/100. if arena is Sunreach else 1.


func _switch_arena(next: Grove):
	if session.player.body_scale!=1.:
		_set_ranger_scale(1.)
	remove_child(arena)
	arena.queue_free()
	arena = next
	_mount_arena()
	session.change_arena(arena)
	camera.refresh_shelters()
	_apply_settings()


func _light_changed(_haze: Color,_energy: float,phase: Vector3):
	var sun := arena.valley.sun.transform.basis.z
	for line in lines:
		line.rope.set_instance_shader_parameter("moonlit",arena is Violet)
		(line.rope.material_override as ShaderMaterial).set_shader_parameter("sunreach",arena.solo)
	for rig in rigs:
		for part: MeshInstance3D in rig.skeleton.get_children():
			part.set_instance_shader_parameter("sunreach",arena.solo)
			part.set_instance_shader_parameter("moon",phase.y)
			part.set_instance_shader_parameter("sun",sun)


func _dress_cast():
	rigs[0].set_species(book.species)
	for i in range(1, rigs.size()):
		var rival := rigs[i]
		var usual: String = Explorer.COSTUMES[rival.actor.name].species
		rival.set_species("panda" if book.species == usual else usual)


func _capture(on: bool):
	if interactive:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _apply_settings():
	var hero := session.player as Duel.Climber
	if arena is Sunreach and not headless:
		arena.rope = lines[0].rope
	hero.tuning = book.tuning
	hero.sync_brake_capacity()
	camera.auto_pan = book.tracking
	camera.swing_view = book.swing_view
	camera.sensitivity = book.sensitivity
	session.aim_help = book.assist
	AudioServer.set_bus_mute(0,book.muted)
	if sounds:
		sounds.set_music(book.music)
	if interactive:
		var full := get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
		if full!=book.fullscreen:
			get_window().mode = Window.MODE_FULLSCREEN if book.fullscreen else Window.MODE_WINDOWED
	display.apply(book.quality)


func _select_view(index: int):
	camera.swing_view = index
	book.swing_view = index
	book.save()


func _tune(key: String, delta: int):
	if key=="reset":
		book.tuning.reset()
	else:
		book.tuning.adjust(key,delta)
	(session.player as Duel.Climber).sync_brake_capacity()


func _action(id: String):
	if sounds:
		sounds.confirmed()
	match id:
		"play","retry":
			start(id=="play")
		"sunreach":
			_switch_arena(Sunreach.new())
			start(false)
		"canyon":
			_switch_arena(Canyon.new())
			start(false)
		"violet":
			_switch_arena(Violet.new())
			start(false)
		"previous_animal","next_animal":
			var choices := Explorer.MODELS.keys()
			var step := -1 if id=="previous_animal" else 1
			book.species = choices[posmod(choices.find(book.species)+step,choices.size())]
			_dress_cast()
			book.save()
		"home":
			display.camera_cut()
			get_tree().paused = false
			impacts.reset()
			if arena.practice or arena is Violet:
				_switch_arena(Grove.new())
			session.present()
			arena.reset_sky()
			camera.title()
			hud.change(Interface.Page.TITLE)
			hud.fade = .94
			_capture(false)
			book.save()
		"pause","resume":
			pause(id=="pause")
		"quit":
			shutdown()
		"save_tuning":
			book.save()
		"bindings":
			session.release_bindings()
			book.save()
		"sound","music","camera","sensitivity","fullscreen","quality","goal","difficulty","assist":
			match id:
				"sound": book.muted = not book.muted
				"music": book.music = not book.music
				"camera": book.tracking = not book.tracking
				"assist": book.assist = not book.assist
				"fullscreen": book.fullscreen = not book.fullscreen
				"quality": book.quality = (book.quality+1)%Display.LABELS.size()
				"goal": book.goal = (book.goal+1)%Duel.ROUND_TARGETS.size()
				"difficulty": book.challenge = (book.challenge+1)%3
				"sensitivity": book.sensitivity = book.sensitivity+.25 if book.sensitivity<2. else .5
			_apply_settings()
			book.save()


func start(animate := true):
	display.camera_cut()
	var size := _ranger_scale()
	if session.player.body_scale!=size:
		_set_ranger_scale(size)
	get_tree().paused = false
	impacts.reset()
	if combat_effects:
		combat_effects.reset()
	arena.reset_sky()
	session.begin(0 if arena.practice else Duel.ROUND_TARGETS[book.goal],book.challenge,book.assist,animate)
	camera.start(animate)
	hud.change(Interface.Page.PLAY)
	_capture(true)
	if not animate:
		_return(0)


func _return(index: int):
	if index==0:
		display.camera_cut()
		_reveal = .0
		camera.far = OPEN_VIEW[0]
		camera.reset_physics_interpolation()
		hud.fade = 1.
		set_process(true)


func _process(dt: float):
	var step := mini(roundi(_reveal*60.),OPEN_VIEW.size()-1)
	camera.far = OPEN_VIEW[step]
	hud.fade = 1.
	_reveal += dt
	if step==OPEN_VIEW.size()-1:
		set_process(false)


func pause(value: bool):
	if session.state not in [Duel.ACTIVE,Duel.SETTLE]:
		return
	if not value and session.player.body_scale!=_ranger_scale():
		start(false)
		return
	display.camera_cut()
	get_tree().paused = value
	if value and is_processing():
		set_process(false)
		hud.fade = .0
		camera.far = OPEN_VIEW[-1]
	if value:
		trace.hide()
	else:
		session.resume_inputs()
	hud.change(Interface.Page.PAUSE if value else Interface.Page.PLAY)
	_capture(not value)


func _finish():
	display.camera_cut()
	impacts.reset()
	if combat_effects:
		combat_effects.reset()
	book.finish(session.winner==0)
	hud.change(Interface.Page.FINISH)
	hud.fade = .93
	_capture(false)


func _rollover():
	if sounds:
		sounds.rollover()


func _scored(winner: int, victim: int, _at: Vector3):
	if winner==0:
		_launched = session.actors[victim]
		book.knockouts += 1
		book.best = maxi(book.best,session.record)


func _clear_foreground():
	if (arena is Violet or arena.solo) and not get_tree().paused:
		var hero := session.player
		var point := hero.get_global_transform_interpolated().origin+hero.chest_offset()
		arena.forest.clear_player_view(camera.get_camera_transform().affine_inverse()*point)


func _physics_process(dt: float):
	var hero := session.player
	if hero.dead:
		camera._fall(hero,dt)
	session.resolve_combat()
	if _launched and (hero.dead or not _launched.dead):
		_launched = null
	var flight := _launched.chest() if _launched else Vector3.INF
	arena.outposts.track_player(camera.position,hero.chest(),flight)
	if session.state==Duel.ACTIVE and session.intro<=.0:
		session._update_aim()
		if arena.solo and hud.visible:
			session.preview_cast()
	trace.update_path(session)
	arena.outposts.stir(session.actors,dt)
	var view := camera.to_local(hero.chest())
	arena.outposts.finish.set_shader_parameter("climber",view)
	if not arena is Violet and not arena.solo:
		arena.forest.groundcover.set_shader_parameter("climber",view)
	arena.valley.portrait(1. if session.state in [Duel.READY,Duel.WON] else smoothstep(.0,.71,session.intro))
	for i in rigs.size():
		var actor := session.actors[i]
		var rig := rigs[i]
		var winner := session.state==Duel.WON and i==session.winner
		var portrait := winner or (session.state==Duel.READY and i==0)
		rig.greeting = portrait and not winner
		rig.celebrating = winner
		rig.visible = actor.visible and (i!=0 or camera.hero_visible)
		rig.set_physics_process(actor.visible or actor.ragdoll_active)
		var aura := smoothstep(.0,.32,actor.protection) if not actor.dead else .0
		if _aura[i]!=aura:
			_aura[i] = aura
			for surface: MeshInstance3D in rig.skeleton.get_children():
				surface.set_instance_shader_parameter("protection",aura)
		rig.tracking = session._kit(i).aiming and not session.free_look
		if portrait:
			rig.focus = camera.position+Vector3(-.06,.05,0.)
		elif i==0 and session.free_look:
			rig.focus = actor.chest()-actor.basis.z*8.
		elif i==0 and not actor.dead:
			rig.focus = actor.chest()+session._kit(i).aim_dir*16. if session._kit(i).enabled else session.aim_point
		else:
			rig.focus = actor.chest()+session._kit(i).aim_dir*16. if session._kit(i).enabled else session.dive_focus(i)
		if i>0 and actor.visible:
			var center := actor.chest()
			var line := Geometry3D.get_closest_point_to_segment(center,camera.position,hero.chest())
			var gap := (line-center).length()
			var depth := (center-camera.position).dot(-camera.basis.z)
			var mask := maxf(1.-smoothstep(.65,1.77,depth),1.-smoothstep(.18,.68,gap))
			var fade := move_toward(_fade[i],mask,dt*(16. if _fade[i]<mask else 8.))
			if portrait:
				fade = 0.
			if _fade[i]!=fade:
				_fade[i] = fade
				lines[i].obscure(fade)
				for surface: MeshInstance3D in rig.skeleton.get_children():
					surface.set_instance_shader_parameter("occlusion",fade)
		elif i==0 and _fade[0]!=camera.hero_occlusion:
			_fade[0] = camera.hero_occlusion
			arena.forest.clear_aim(camera.hero_occlusion)
			lines[0].obscure(camera.hero_occlusion)
			for surface: MeshInstance3D in rig.skeleton.get_children():
				surface.set_instance_shader_parameter("occlusion",camera.hero_occlusion)


func shutdown(code := 0):
	if quitting:
		return
	quitting = true
	book.save()
	_capture(false)
	if sounds:
		get_tree().paused = true
		sounds.stop_all()
		combat_effects.stop_all()
		await get_tree().create_timer(.12,true,false,true).timeout
		if OS.has_feature("macos") and OS.has_feature("release"):
			var pending := WorkerThreadPool.add_task(Time.get_ticks_msec)
			while not WorkerThreadPool.is_task_completed(pending):
				await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(pending)
	get_tree().quit(code)


func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		shutdown()
	elif (what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and interactive
			and not quitting and not get_tree().paused):
		pause(true)
