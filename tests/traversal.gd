extends SceneTree
## Fixed input traces for Three Oaks. Run at 60 Hz with --no-save.
## Add --live for three bots, --hidden for no path, --capture for paired frames.
## Crossing also has --early-return to yellow and --late-return onto the fork.
const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const CaptureInput := preload("./capture_input.gd")
const STATIONS := Canopy.Grove.STATIONS
# Recast at this tick after turning the view by the specified degrees.
const RECAST := {"transfer":Vector2i(38,-20),"pivot":Vector2i(38,90),
	"interrupt":Vector2i(38,90),
	"shelf":Vector2i(38,20),"outer":Vector2i(38,-20),
	"fast":Vector2i(21,20),"forkdash":Vector2i(21,-20)}
const SIDE_KEYS := {"shelf":KEY_E,"outer":KEY_A}
const RIM_YAW := {"oblique":deg_to_rad(18.),"drop":PI+deg_to_rad(-5.)}
const JUMP_HOLD := {"recovery":Vector2i(14,140),"lip":Vector2i(15,127),
	"tap":Vector2i(15,140),"skim":Vector2i(15,135),"glance":Vector2i(15,190),"retry":Vector2i(15,190),"rim":Vector2i(14,160)}
const FORK_START := ["forkdash","pivot","outer","interrupt"]
const LENGTHS := {
	"crossing":643,"recovery":175,"attack":600,"lip":200,"tap":150,"skim":135,"fork":88,"west":88,
	"transfer":128,"fast":111,"forkdash":111,"release":166,"low":166,"edge":60,"left":140,"right":140,
	"cut":98,"stop":98,"blue":90,"pivot":128,"shelf":168,"outer":168,
	"oblique":88,"drop":88,"interrupt":136,"glance":190,"retry":190,"loaded":96,"curve":140,"rim":160
}
var world: Canopy
var hero: Canopy.Duel.Climber
var pad: Playback
var lens := Camera3D.new()
var focus := Vector3.ZERO
var offset: Vector3
var args := OS.get_cmdline_user_args()
var live := "--live" in args
var saving := "--capture" in args
var route := "crossing"
var hits := 0
var first_hit := false
var held_anchor := Vector3.INF
var dashes := 0
var failed := false
var folder: String
var returns := 0
var stable := 0
var porch_ticks := 0
var return_shift := 0
var touchdown := -1
var planted := false
var knocked_out := -1
var last_eye: Vector3
var step := 0.
var first_wall := -1
var first_surface := -1
var approach := 18.
var on_rim := false


func _initialize():
	_play.call_deferred()


func _check(ok: bool, reason: String):
	if not ok:
		push_error(route+" "+reason)
		failed = true


# Use the same external view on both builds. Stay clear of the porch
# on takeoff and keep the climber in sight through the fork and return.
func _external_offset() -> Vector3:
	match route:
		"attack": return Vector3(4.94,1.6,-2.85)
		"crossing": return Vector3(-4.94,2.75,-2.85) if return_shift>0 else Vector3(5.7,2.75,0)
		"fork","west","oblique","drop": return Vector3(9,1,1)
		"transfer","fast","cut","stop": return Vector3(4.94,2.75,2.85)
		"blue": return Vector3(5.7,.6,0)
		"low","release","loaded": return Vector3(-5.7,.6,0)
		"left": return Vector3(-5.5,.6,-1.5)
		"pivot": return Vector3(-3,1.6,5)
		"interrupt": return Vector3(2.85,1.6,4.94)
		"outer": return Vector3(1.5,1.6,5.5)
		"shelf": return Vector3(-5,1.5,-3)
		"tap": return Vector3(2.85,.6,-4.94)
		"skim": return Vector3(1,.7,-5)
		"recovery","lip","glance","retry","rim": return Vector3(1,.4,-4)
	return Vector3(6,.6,1)


func _prepare():
	var run := world.session
	offset = _external_offset()
	run.bot_random.seed = 2 if return_shift>0 else 16
	if route=="attack":
		# Enter from the title using the same opening as the match recorder.
		return
	world.start(false)
	if not live:
		for brain in run._brains:
			brain.wait = 100.
		var yellow := route in JUMP_HOLD or route in ["west","drop"]
		run.actors[2].spawn(STATIONS[5 if yellow else 4])
		if route in ["crossing","blue","shelf","outer"]:
			run.actors[1].spawn(STATIONS[5])
	if route in FORK_START or route=="blue":
		var start := 1 if route=="blue" else 2
		if live:
			run.actors[start].spawn(STATIONS[0])
			run.actors[start].protection = .0
		hero.spawn(STATIONS[start])
		hero.protection = .0
		run.nearest_pad = start
		world.camera.start(false)
	var straight := route in RECAST or route in ["cut","stop","blue"]
	if straight:
		world.camera.auto_pan = false
	var settle := 40 if route in ["fork","west","oblique","drop"] else (12 if straight else 62)
	for tick in settle:
		await physics_frame
	match route:
		"fork","west","oblique","drop":
			var yellow := route in ["west","drop"]
			var sign_z := 1. if yellow else -1.
			var yaw := PI if yellow else 0.
			var speed := 18.
			if route in RIM_YAW:
				yaw = RIM_YAW[route]
				speed = 25.
				var view := Basis(Vector3.UP,yaw)
				hero.spawn(STATIONS[4 if yellow else 5]+view*Vector3(sign_z,.15,speed*.75))
				hero.velocity = view*Vector3(-sign_z*5.2,7.75,-speed)
			else:
				hero.spawn(Vector3(sign_z,-3.85,2.5*sign_z))
				hero.velocity = Vector3(5.2,7.75,speed*sign_z)
			hero._coyote_time = 0.
			hero.protection = 0.
			var cam := world.camera
			cam.start(false)
			cam.yaw = yaw
			cam.pitch = -.21
			cam._look_time = 2.
			cam._dolly = 0.
			cam._speed = speed
			cam._focus = hero.position
			cam.rotation = Vector3(cam.pitch,cam.yaw,0)
			cam.position = hero.position+Vector3.UP*2.45+cam.basis.x*.8+cam.basis.z*5.8
			cam.reset_physics_interpolation()
			focus = Vector3.BACK*3.*sign_z
		"blue":
			pad.move(Vector2(wrapf(world.camera.yaw-PI,-PI,PI)/.00244,0))
			await physics_frame
			await physics_frame
			hero.velocity = Basis(Vector3.UP,run._heading())*Vector3.FORWARD*approach
		"transfer","fast","forkdash","pivot","cut","stop","shelf","outer","interrupt":
			pad.move(Vector2(wrapf(world.camera.yaw,-PI,PI)/.00244,0))
			await physics_frame
			await physics_frame
		"recovery","lip","tap","skim","glance","retry","rim":
			hero.spawn(Vector3(5.45,-6.2 if route!="recovery" else -4.7,16))
			world.camera.start(false)
			world.camera.yaw = PI*.5
			world.camera._look_time = 3.
			var wood := run._ray(hero.chest(),Vector3(7,10.5,20.3))
			hero.launch_hook(wood.position)
			hero.reel(5.)
			hero.velocity = Vector3(-10 if route!="recovery" else -9,-3,0)
			if route in ["glance","retry"]:
				hero.velocity.x = -9.9
			elif route=="rim":
				hero.velocity.x = -10.75
			hero._air_jump = false
		"edge":
			hero.spawn(STATIONS[2]+Vector3(2,1,approach*.1))
			hero.air_time = .45
			hero.velocity = Vector3(0,-9,-approach)
			world.camera.start(false)
			world.camera.yaw = 0.
			world.camera._look_time = 3.


func _input_tick(f: int):
	match route:
		"crossing":
			# The two 7-tick taps on each leg are fixed at the baseline
			# rise +12. Never adapt the input to the build being measured.
			f = _crossing_tick(f)
			match f:
				0,325: pad.key(KEY_ALT,true)
				197,523: pad.key(KEY_ALT,false)
				317: pad.press(KEY_C)
			if f in [0,86,325,413]: pad.key(KEY_W,true)
			if f in [7,93,332,420]: pad.key(KEY_W,false)
		"release","low":
			if f==0:
				pad.mouse(MOUSE_BUTTON_LEFT,true)
			if f==(87 if route=="release" else 70):
				pad.mouse(MOUSE_BUTTON_LEFT,false)
		"loaded":
			# Transfer from the two-handed load, then interrupt the new grip.
			match f:
				0: pad.mouse(MOUSE_BUTTON_LEFT,true)
				63:
					pad.key(KEY_ALT,true)
					pad.key(KEY_E,true)
				69: pad.key(KEY_E,false)
				71: pad.press(KEY_W)
		"fork","west","oblique","drop":
			var press := 39 if route in RIM_YAW else (30 if route=="west" else 25)
			if f in [0,1,press,43]: pad.key(KEY_W,f in [0,press])
		"blue":
			if f==0:
				_check(hero.velocity.distance_to(Vector3.BACK*approach)<.01,"requested speed toward the fork")
				pad.key(KEY_ALT,true)
				pad.key(KEY_W,true)
		"cut","stop":
			match f:
				0:
					pad.key(KEY_ALT,true)
					pad.key(KEY_W,true)
				12: pad.press(KEY_SHIFT)
				19: pad.key(KEY_W,false)
				21: pad.key(KEY_ALT,false)
				25: pad.key(KEY_D if route=="cut" else KEY_S,true)
				37: if route=="cut": pad.key(KEY_D,false)
				52: if route=="stop": pad.key(KEY_S,false)
				55:
					pad.key(KEY_ALT,true)
					pad.press(KEY_F)
		"transfer","pivot","fast","forkdash","shelf","outer","interrupt":
			var recast: Vector2i = RECAST[route]
			var key: Key = SIDE_KEYS.get(route,KEY_W)
			if f==0:
				pad.key(KEY_ALT,true)
				pad.key(KEY_W,true)
			if f==12 and recast.x==21:
				pad.press(KEY_SHIFT)
			if f==recast.x-2:
				pad.key(KEY_W,false)
			if f==recast.x:
				pad.move(Vector2(deg_to_rad(recast.y)/.00244,0))
				if route=="interrupt":
					pad.press(key)
				else:
					pad.key(key,true)
			if route=="interrupt" and f==46:
				pad.press(KEY_E)
			if route!="interrupt" and f==recast.x+7:
				pad.key(key,false)
		"recovery","lip","tap","skim","glance","retry","rim":
			var hold: Vector2i = JUMP_HOLD[route]
			if f==0: pad.mouse(MOUSE_BUTTON_LEFT,true)
			if f==hold.x: pad.key(KEY_SPACE,true)
			if f==hold.y: pad.key(KEY_SPACE,false)
			if route=="skim":
				if f in [17,40]: pad.key(KEY_W,f==17)
			elif route=="rim":
				if f in [16,34]: pad.key(KEY_W,f==16)
			elif route in ["glance","retry"]:
				# Try a second press 110 ticks after the jump.
				if f in [17,29]: pad.key(KEY_W,f==17)
				if route=="retry" and f in [125,149]: pad.key(KEY_W,f==125)
			else:
				var steer := hold.x+(1 if route=="tap" else 70)
				if f==steer: pad.key(KEY_W,true)
				if f==(steer+12 if route=="tap" else hold.y): pad.key(KEY_W,false)
		"attack":
			if f<352:
				pad.demo(f)
			# Repeat the baseline mouse sweep in pixels. Aiming at a
			# world angle every frame would hide camera differences.
			if f>=352 and f<413:
				pad.move(Vector2(-19.18137,-1.763827))
			match f:
				352: pad.key(KEY_S,false)
				413: pad.move(Vector2(-6.188377,-.56906))
				417:
					pad.key(KEY_W,true)
					pad.key(KEY_ALT,true)
				470: pad.key(KEY_W,false)
				473:
					pad.key(KEY_ALT,false)
					pad.key(KEY_D,true)
				476: pad.press(KEY_SHIFT)
				489: pad.key(KEY_D,false)
				500:
					pad.key(KEY_ALT,true)
					pad.press(KEY_F)
		"edge":
			if f==0 or f==15: pad.key(KEY_W,f==0)
		"left","right","curve":
			var key := KEY_Q if route=="left" else KEY_E
			match f:
				0:
					pad.key(KEY_ALT,true)
					pad.key(key,true)
				7: pad.key(key,false)
				30: pad.key(KEY_A if route=="left" else KEY_D,true)
				55:
					if route!="curve": pad.key(KEY_A if route=="left" else KEY_D,false)
				95:
					if route!="curve": pad.key(KEY_ALT,false)


# Shift every input on the way back, including the camera turn. The
# player has already released at 197 and will not turn until at least 302.
func _crossing_tick(f: int) -> int:
	return f if f<280 else f-return_shift


func _check_crossing(f: int):
	var tick := _crossing_tick(f)
	var back := tick>=317
	var near := hero.position.distance_to(STATIONS[0 if back else 1])<4.
	porch_ticks = porch_ticks+1 if near and stable>0 else 0
	if tick==316:
		_check(knocked_out<0 and planted and porch_ticks>=31,"blue porch")
	if tick==330:
		_check(hero.hooked and hero.velocity.z>8.,"failed to launch back")
	if return_shift>0 and f==519:
		# Scoring on the way back shortens this leg. The slack rope
		# stays attached while the player settles on the fork at 489.
		_check(knocked_out<0 and hits==1 and stable>=31 and hero.position.distance_to(STATIONS[2])<4.,
				"lost footing on the fork after the hit")
	if not failed and knocked_out<0:
		var holding := tick<197 or (tick>=325 and tick<523)
		var run := world.session
		if tick==317:
			_check(cos(run._heading())< -.99,"face yellow porch")
		var tapping := (tick<7 or (tick>=86 and tick<93) or
				(tick>=325 and tick<332) or (tick>=413 and tick<420))
		var forward := Basis(Vector3.UP,run._heading())*Vector3.FORWARD
		_check(run.held_movement().distance_to(forward if tapping else Vector3.ZERO)<.001,
				"crossing steering at tick %d"%f)
		_check(run.quick_hook==holding and hero.hooked==holding and
				(not holding or run.quick_key==KEY_W),"crossing hold at tick %d"%f)
		if holding and tick not in [0,325]:
			_check((hero.anchor!=held_anchor)==(tick in [86,413]),"crossing grip at tick %d"%f)
		held_anchor = hero.anchor


func _check_recast(f: int):
	if failed:
		return
	var run := world.session
	var turn: Vector2i = RECAST[route]
	var key: Key = SIDE_KEYS.get(route,KEY_W) if f>=turn.x else KEY_W
	var yaw := -deg_to_rad(turn.y) if f>=turn.x else 0.
	var pressing := f<turn.x-2 or (f>=turn.x and f<turn.x+7)
	if route=="interrupt":
		pressing = f<36
		if f>=46:
			key = KEY_E
	# Alt+E selects a grip without movement or reel.
	var axis: Vector3 = Canopy.Duel.KEYS.get(key,Vector3.ZERO) if pressing else Vector3.ZERO
	_check(absf(wrapf(run._heading()-yaw,-PI,PI))<.001,"unexpected heading at tick %d"%f)
	_check(run.held_movement().distance_to(Basis(Vector3.UP,yaw)*axis)<.001,
			"unexpected steering at tick %d"%f)
	_check(hero.hooked and run.quick_hook and run.quick_key==key,"lost Quick Cast at tick %d"%f)
	if f==turn.x or (route=="interrupt" and f==46):
		_check(hero.anchor.distance_to(held_anchor)>1.,"missed recast")
	elif f>0:
		_check(hero.anchor==held_anchor,"unexpected grip change at tick %d"%f)
	held_anchor = hero.anchor
	if (route in SIDE_KEYS or route=="pivot") and f==turn.x-1:
		_check(absf(hero.velocity.length()-14.05)<.1,"unexpected speed into the turn")
	if route in SIDE_KEYS and f>=turn.x and first_surface<0 and hero.get_slide_collision_count():
		first_surface = f
		_check(hero.get_slide_collision(0).get_normal().y>=cos(hero.floor_max_angle),
				"side recast hit the wall below the rim")


func _observe(f: int):
	if not failed:
		# Quick Cast consumes its own Q and E. The scripted reverse inputs
		# come after release. On a rope S brakes without changing held_movement.
		_check(world.session.reel_input==.0,"unexpected reel at tick %d"%f)
		_check(not (hero.hooked and hero.air_braking),"unexpected rope brake at tick %d"%f)
		var expected := int(route in ["fast","forkdash","cut","stop"] and f>=12)
		if route=="attack":
			expected = int(f>=313)+int(f>=476)
		_check(dashes==expected,"unexpected dash count at tick %d"%f)
		_check(not world.session.free_look and (route=="attack" or world.session.lock_index<=0),
				"unexpected camera input at tick %d"%f)
	# Desktop focus changes can clear the jump button even in a covered
	# capture window. Reject that take before it can count as a different arc.
	if not failed and route in JUMP_HOLD:
		var hold: Vector2i = JUMP_HOLD[route]
		_check(world.session._jump_held()==(f>=hold.x and f<hold.y),"jump hold interrupted at tick %d"%f)
		_check(hero.hooked==(f<hold.x) and world.session._hook_held==hero.hooked,"rope release at tick %d"%f)
		var forward := f>=hold.x+70 and f<hold.y
		if route=="tap":
			forward = f>=16 and f<28
		elif route=="skim":
			forward = f>=17 and f<40
		elif route=="rim":
			forward = f>=16 and f<34
		elif route in ["glance","retry"]:
			forward = (f>=17 and f<29) or (route=="retry" and f>=125 and f<149)
		var expected := Vector3.LEFT if forward else Vector3.ZERO
		_check(world.session.held_movement().distance_to(expected)<.001,"steering at tick %d"%f)
	match route:
		"low","release":
			var pulling := f<(70 if route=="low" else 87)
			if not failed:
				_check(world.session._hook_held==pulling and hero.hooked==pulling and
						world.session.held_movement()==Vector3.ZERO,"manual swing at tick %d"%f)
		"loaded":
			var key := KEY_E if f<71 else KEY_W
			var run := world.session
			_check(run._hook_held and hero.hooked and run.quick_hook==(f>=63) and
					(f<63 or run.quick_key==key) and run.held_movement()==Vector3.ZERO,"cast at tick %d"%f)
			if f>0:
				_check((hero.anchor!=held_anchor)==(f in [63,71]),"grip change at tick %d"%f)
			held_anchor = hero.anchor
		"glance","retry":
			if f==15:
				_check(first_wall==8 and not hero.hooked and hero.velocity.y>0.,"jump off the impact")
			if f==124:
				on_rim = hero.grip.mode==Canopy.Duel.Climber.SurfaceGrip.Mode.LEDGE
				_check(on_rim or stable>=31,"neither holding the rim nor standing")
			if f==125 and route=="retry" and on_rim:
				_check(hero.grip.mode==Canopy.Duel.Climber.SurfaceGrip.Mode.MANTLE,"second press starts a climb")
		"blue":
			var run := world.session
			_check(run.quick_hook and run.quick_key==KEY_W and run.held_movement().distance_to(Vector3.BACK)<.01,
					"hold Quick Cast forward for the entire pass")
			_check(hero.hooked and not hero.is_on_wall() and knocked_out<0,"unobstructed swing from blue")
			if f==0:
				_check(hero.velocity.z>10.,"forward grip from blue")
		"cut","stop":
			if f<=20:
				_check(hero.hooked,"keep the opening grip through the dash")
			if f==21:
				_check(not hero.hooked,"release the first line on tick 21")
			if f==24:
				_check(dashes==1 and not hero.hooked and hero.velocity.z< -23.,"release into a fast coast")
			if f==36:
				if route=="cut":
					_check(hero.velocity.x>4. and hero.velocity.z< -10.,"turn in free flight")
				else:
					_check(hero.velocity.z> -14.,"brake in free flight")
			if route=="stop" and f==51:
				_check(hero.velocity.z>=-.1,"stop moving forward before the second catch")
			if f==55:
				_check(hero.hooked,"resume swinging after steering")
		"transfer","pivot","fast","forkdash","shelf","outer","interrupt":
			_check_recast(f)
			if route=="interrupt" and f>=46 and first_surface<0 and hero.get_slide_collision_count():
				first_surface = f
		"oblique","drop":
			var yaw: float = RIM_YAW[route]
			var forward := Basis(Vector3.UP,yaw)*Vector3.FORWARD
			var expected := forward if f==0 or (f>=39 and f<43) else Vector3.ZERO
			if not failed:
				_check(absf(wrapf(world.session._heading()-yaw,-PI,PI))<.001 and
						world.session.held_movement().distance_to(expected)<.001,
						"unexpected aim or correction at tick %d"%f)
		"left","right","curve":
			if f==54:
				var side := -1. if route=="left" else 1.
				_check(hero.hooked and side*hero.velocity.x>10.,"no outward turn")
			if not failed:
				# The extended turn keeps steering through and past first contact.
				var sign_x := -1. if route=="left" else 1.
				var right := Basis(Vector3.UP,world.session._heading()).x
				var steering := f>=30 and (f<55 or route=="curve")
				var expected := right*sign_x if steering else Vector3.ZERO
				var holding := f<95 or route=="curve"
				_check(hero.hooked==holding and world.session.quick_hook==holding and
						world.session.held_movement().distance_to(expected)<.001,
						"side hold at tick %d"%f)
				if f>0 and holding:
					_check((hero.anchor!=held_anchor)==(f==30),"unexpected side grip at tick %d"%f)
				held_anchor = hero.anchor
		"crossing":
			_check_crossing(f)
		"attack":
			if f==370:
				first_hit = hits==1 and dashes==1 and hero.grounded and hero.position.z< -20.
			if f==490:
				_check(hero.position.x< -4. and hero.velocity.x< -12.,"no sideways miss")
		"edge":
			if f==14:
				_check(hero.grounded and hero.velocity.z< -1.,"no steering through contact")


func _capture(tick: int):
	# Render twice without advancing the scene. The camera used for input
	# is restored before the next tick, even in a covered window.
	RenderingServer.force_draw(false)
	var chase := root.get_texture().get_image()
	world.hud.hide()
	var at := hero.get_global_transform_interpolated().origin+hero.CHEST_OFFSET
	if not failed and not hero.dead:
		_check(world.session._ray(at,at+offset).is_empty() and world.session._ray(at+offset,at).is_empty(),
				"wood hides the explorer from the external camera at tick %d"%tick)
	lens.look_at_from_position(at+offset,at+focus)
	lens.force_update_transform()
	lens.make_current()
	RenderingServer.force_draw(false)
	var side := root.get_texture().get_image()
	world.camera.make_current()
	world.hud.show()
	var size := chase.get_size()
	var both := Image.create_empty(size.x*2,size.y,false,chase.get_format())
	both.blit_rect(chase,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
	both.blit_rect(side,Rect2i(Vector2i.ZERO,size),Vector2i(size.x,0))
	_check(both.save_jpg(folder.path_join("%04d.jpg"%tick),.94)==OK,"frame write")


func _play():
	for arg in args:
		if arg in ["--slow","--fast"]:
			approach = 12. if arg=="--slow" else 25.
		if arg in LENGTHS:
			route = arg
	if route=="attack":
		live = true
	if route=="crossing":
		if "--early-return" in args:
			return_shift = -15
		elif "--late-return" in args:
			return_shift = 15
			live = true
	if saving:
		folder = ProjectSettings.globalize_path("res://../build/traversal/"+route)
		_check(DisplayServer.get_name()!="headless" and DirAccess.make_dir_recursive_absolute(folder)==OK,"capture needs a display and writable directory")
		if failed:
			quit(1)
			return
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(CaptureInput.new())
	if world.sounds:
		world.sounds.stop_all()
	world.add_child(lens)
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.fov = 45.
	pad = Playback.new(root,world)
	hero = world.session.player
	world.session.restored.connect(func(i): returns+=int(i==0))
	world.session.scored.connect(func(w,_v,_at): hits+=int(w==0))
	world.session.dashed.connect(func(i): dashes+=int(i==0))
	await _prepare()
	# Seeded starts need the same vulnerability as an ordinary round.
	if route!="attack":
		hero.protection = .0
	hero.tuning.current_path = "--hidden" not in args
	var last_look := Quaternion.IDENTITY
	var rotation_step := .0
	for f in LENGTHS[route]:
		_input_tick(f)
		# Match consumes wheel movement separately from a held reel.
		if not failed:
			_check(world.session._wheel==.0,"unexpected wheel at tick %d"%f)
		# Sample after the previous idle pass updated the rope from the rig.
		await physics_frame
		if hero.dead and knocked_out<0:
			knocked_out = f
		stable = stable+1 if hero.grounded and not hero.dead else 0
		# Do not count the title, an intermediate fork touch, or a respawn.
		var target := route not in ["attack","crossing"] or hero.position.z< -20.
		if stable==1 and touchdown<0 and knocked_out<0 and target:
			touchdown = f
		if touchdown>=0 and f==touchdown+30:
			planted = stable>=31
		_observe(f)
		if hero.is_on_wall() and first_wall<0:
			first_wall = f
		if f>0 and knocked_out<0 and (route!="attack" or f>=160) and (route!="crossing" or f!=317+return_shift):
			step = maxf(step,last_eye.distance_to(world.camera.position))
			if route=="skim":
				rotation_step = maxf(rotation_step,last_look.angle_to(world.camera.quaternion))
		last_eye = world.camera.position
		last_look = world.camera.quaternion
		if f%15==0 or "--trace" in args:
			print(f," ",hero.position," v ",hero.velocity," hook ",hero.hooked," grip ",hero.grip.mode," ground ",stable," hits ",hits," dash ",dashes)
		if saving:
			_capture(f)
	# Keep recording a rival hit after the test. A KO before the intended
	# recovery always fails, even when the player has respawned by the end.
	if live and route in ["cut","stop"]:
		_check(knocked_out<0 or knocked_out>55,"knocked out before recovering")
	elif not live or (route!="edge" and return_shift<=0):
		_check(not hero.dead,"died")
	if route=="attack":
		_check(first_hit and dashes==2 and hits==1 and returns==0 and hero.hooked,"expected one hit then a deliberate miss")
	elif route=="pivot":
		_check(knocked_out<0 and hero.hooked and first_wall<0 and hero.position.x>10.,"swing through the right-angle transfer")
	elif route=="interrupt":
		_check(knocked_out<0 and first_surface<0 and hero.position.x>3.,"blocked or short interrupted transfer")
	elif route in ["glance","retry"]:
		var hanging := route=="glance" and hero.grip.mode==Canopy.Duel.Climber.SurfaceGrip.Mode.LEDGE
		_check(knocked_out<0 and (planted or stable>=31 or hanging),"lost the low bough")
	elif route=="skim":
		_check(first_wall==8 and knocked_out<0 and touchdown<0 and hero.position.y< -6.,"missed the low pass")
		print("Low pass peak turn ",rad_to_deg(rotation_step))
		_check(step<1. and rotation_step<deg_to_rad(6.),"camera cut on the low pass")
	elif route in RIM_YAW:
		var expected := touchdown>39 if route=="oblique" else touchdown<0
		_check(knocked_out<0 and expected and not planted and hero.position.y< -7.,"slide past the lower rim")
		_check(step<1.,"camera jump on a missed landing")
	elif route in SIDE_KEYS:
		_check(first_surface>=38 and (knocked_out<0 or knocked_out>first_surface),"lost the walkable first contact")
	elif route in ["transfer","fast","forkdash"]:
		var side := 1. if route=="fast" else -1.
		_check(first_wall==-1 and hero.hooked and side*hero.position.x>3.,"obstructed or off-course transfer")
	elif route=="crossing":
		# The ordinary live return can be intercepted. The earlier one
		# must actually arrive, without counting the yellow respawn.
		if not live or return_shift<0:
			_check(knocked_out<0 and returns==0 and porch_ticks>=31,"yellow porch")
	else:
		match route:
			"blue": _check(hero.position.z> -6.,"carry the swing to the fork")
			"recovery","lip","tap":
				_check(planted and not hero.hooked and hero.position.y> -4.6,"low bough")
			"left","right":
				_check(hero.position.x*(-1 if route=="left" else 1)>5.,"side cast")
			"loaded": _check(first_wall==84,"unexpected contact after the second grip change")
			"rim": _check(first_wall==7 and touchdown==76 and planted,"slid off the rounded rim")
			"curve": _check(first_wall==100 and hero.hooked,"steered swing lost its contact")
			"edge","fork","west": _check(planted,"footing after first contact")
			"release": _check(touchdown==120 and planted,"late release should plant on the fork")
			"low": _check(first_wall==91,"early release should hit the fork")
	print("Traversal ",route," live ",live," end ",hero.position," stable ",stable," max camera step ",step," hits ",hits," dashes ",dashes," returns ",returns," first wall ",first_wall,
			" touchdown ",touchdown," planted ",planted," KO ",knocked_out)
	world.shutdown(1 if failed else 0)
