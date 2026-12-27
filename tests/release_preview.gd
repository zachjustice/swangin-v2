extends "./traversal.gd"
## Stop immediately before each decision. Repeat the same opening for
## hold and ordinary release. --paired also repeats with Flight Path off.

const Path := Canopy.SwingTrace.SwingPath
# First contact tick for hold and release. Negative means blocked, zero
# means no contact in the next 1.5 seconds. A top touch can still slip.
const CUTS := [
	["low",67,0,-91], ["low",70,0,-91],
	["release",81,0,105], ["release",87,0,120],
	["shelf",51,81,-71], ["shelf",57,81,-72],
	["outer",60,108,0], ["outer",72,108,0],
]
var preview := "--release-preview" in args
var worst_flight := .0
var worst_contact := .0
var interrupted := false
var interruptions := 0


func _axis(axis: JoyAxis, value: float):
	var event := InputEventJoypadMotion.new()
	event.device = 7
	event.axis = axis
	event.axis_value = value
	root.push_input(event)


func _arrive(name: String, cut: int, hidden := false, stick := false):
	route = name
	world.camera.auto_pan = world.book.tracking
	hero.tuning.current_path = not hidden
	await _prepare()
	hero.protection = .0
	for f in cut:
		if stick and f==0:
			_axis(JOY_AXIS_TRIGGER_RIGHT,.95)
		else:
			_input_tick(f)
		await physics_frame
	_check(hero.hooked and not hero.grounded,"need a live swing at decision %d"%cut)


func _marked() -> bool:
	return world.trace.release_marker and world.trace.release_marker.is_visible_in_tree()


func _release() -> Path.Forecast:
	return Path.release(hero,world.session.held_movement(),world.camera)


func _held(follow := true) -> Path.Forecast:
	var run := world.session
	return Path.predict(hero,run.reel_input,run._climb_to,run.held_movement(),run._chase if follow else null)


func _check_mark(path: Path.Forecast):
	if not _marked():
		return
	var marker := world.trace.release_marker
	_check(path.contact_tick>0 and marker.global_position.distance_to(path.points[-1])<.01,
			"diamond at first release contact")
	_check(marker.material_override.get_shader_parameter("blocked")==(path.normal.y<cos(hero.floor_max_angle)),
			"cross only on a blocked exit")


func _compare(path: Path.Forecast, holding: bool, brake_tick := 0) -> PackedVector3Array:
	var motion := PackedVector3Array([hero.position,hero.velocity,world.camera.position])
	interrupted = false
	for tick in range(1,path.steps*Path.TICKS+1):
		var from := hero.chest()
		await physics_frame
		motion.append(hero.position)
		motion.append(hero.velocity)
		motion.append(world.camera.position)
		if tick==1:
			_check(hero.hooked==holding and (holding or not _marked()),"take the selected action immediately")
		if tick<=brake_tick:
			_check(hero.air_braking==(tick==brake_tick),"first brake on tick +%d"%brake_tick)
		# The forecast stops being testable when a rival changes velocity.
		if interrupted:
			_check(live,"unexpected contact with a parked bot")
			if hero.tuning.current_path:
				interruptions += 1
				print(route," hold ",holding," interrupted after ",tick," ticks")
			return motion
		if hero.get_slide_collision_count():
			var hit := hero.get_slide_collision(0)
			_check(tick==path.contact_tick and hit.get_normal().dot(path.normal)>.95,"first surface and tick")
			var floor_y := cos(hero.floor_max_angle)
			_check((hit.get_normal().y>=floor_y)==(path.normal.y>=floor_y),"first contact type")
			var error := (from+hit.get_travel()).distance_to(path.points[-1])
			worst_contact = maxf(worst_contact,error)
			_check(error<.1,"contact within 10 cm")
			return motion
		if tick%Path.TICKS==0 and tick/Path.TICKS<path.points.size():
			var error := hero.chest().distance_to(path.points[tick/Path.TICKS])
			worst_flight = maxf(worst_flight,error)
			_check(error<.01,"flight within 1 cm at tick %d"%tick)
	_check(not path.contact_tick,"clear to the horizon")
	return motion


func _choice(row: Array, holding: bool, hidden := false) -> PackedVector3Array:
	var cut: int = row[1]
	await _arrive(row[0],cut,hidden)
	var held := _held()
	var released := _release()
	_check(world.trace.is_visible_in_tree()!=hidden,"path switch")
	if not hidden:
		var end := world.trace.segment_count
		_check(world.trace.hit_normal==held.normal,"held contact")
		if route in ["low","release"]:
			# Both openings reverse before the horizon. The replay below
			# still follows the entire forecast, including the return leg.
			_check(world.trace.returning and end>0 and end<held.points.size()-1
					and held.points[end].z<=held.points[end-1].z and held.points[end].z<=held.points[end+1].z,
					"held path ends at the farthest reach")
		else:
			_check(not world.trace.returning and end==held.points.size()-1,"held path to contact")
	var show := preview and not hidden and released.contact_tick>0
	_check(_marked()==show,"release cue at decision %d"%cut)
	_check_mark(released)
	var path := held if holding else released
	var expected: int = row[2 if holding else 3]
	var contact := cut+path.contact_tick-1 if path.contact_tick else 0
	_check(contact==absi(expected) and (not contact or (path.normal.y<cos(hero.floor_max_angle))==(expected<0)),
			"expected contact %d after decision %d"%[expected,cut])
	if not holding:
		if route in SIDE_KEYS:
			pad.key(KEY_ALT,false)
		else:
			pad.mouse(MOUSE_BUTTON_LEFT,false)
	return await _compare(path,holding)


func _brake(stick: bool, braking: bool):
	await _arrive("release",66,false,stick)
	world.camera.auto_pan = false
	if stick:
		_axis(JOY_AXIS_LEFT_Y,.67)
	else:
		pad.key(KEY_S,true)
	if braking:
		pad.key(KEY_V,true)
	await physics_frame
	var run := world.session
	var steer := run.held_movement()
	_check(hero.air_braking==braking and hero._steer.is_equal_approx(steer),"steer back with independent brake")
	_check(steer.length()>.25 and (steer.length()<.99)==stick,"keep the full key or partial stick")
	var path := _release()
	_check_mark(path)
	if stick:
		_axis(JOY_AXIS_TRIGGER_RIGHT,.0)
	else:
		pad.mouse(MOUSE_BUTTON_LEFT,false)
	await _compare(path,false,1 if braking else 0)
	_check(hero._steer.is_equal_approx(steer),"keep steering backward on release")
	var flying := not hero.grounded and hero.grip.mode==hero.SurfaceGrip.Mode.FREE
	_check(hero.air_braking==(braking and flying),"brake only while in flight")
	if braking:
		pad.key(KEY_V,false)
	if stick:
		_axis(JOY_AXIS_LEFT_Y,.0)
	else:
		pad.key(KEY_S,false)


func _stick_turn(cut: int, move: Vector2, turn: float, hold: bool, free := false, contact := -1):
	await _arrive("release",cut-1,false,true)
	world.camera.auto_pan = false
	if free:
		pad.key(KEY_CTRL,true)
	_axis(JOY_AXIS_LEFT_X,move.x)
	_axis(JOY_AXIS_LEFT_Y,move.y)
	_axis(JOY_AXIS_RIGHT_X,turn)
	await physics_frame
	var held := _held()
	var released := _release()
	var fixed := free or absf(turn)<=world.controller.LOOK_DEADZONE
	_check((held.points==_held(false).points)==fixed,"stick turn %.2f, Free Look %s"%[turn,free])
	_check_mark(released)
	if contact>=0:
		_check(released.contact_tick==contact and _marked()==(preview and contact>0),"turning contact at +%d"%contact)
	if hold:
		await _compare(held,true)
	else:
		_axis(JOY_AXIS_TRIGGER_RIGHT,.0)
		await _compare(released,false)
	for axis in [JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X]:
		_axis(axis,.0)


func _back_tap(side: Key, cut: int, release := false):
	route = "release"
	await _prepare()
	pad.move(Vector2(wrapf(world.camera.yaw-PI,-PI,PI)/.00244,0))
	await physics_frame
	await physics_frame
	if side!=KEY_NONE:
		pad.key(side,true)
	pad.key(KEY_ALT,true)
	pad.key(KEY_S,true)
	for tick in cut:
		await physics_frame
	_check(hero.hooked and not hero.air_braking,"a backward cast never brakes")
	_check(world.session.held_movement().length()>.99,"retain intent during a tap")
	_check((hero._steer!=Vector3.ZERO)==(side!=KEY_NONE),"delay only the single cast direction")
	var path := _release() if release else _held()
	if release:
		pad.key(KEY_ALT,false)
	await _compare(path,not release)
	_check(not hero.air_braking,"a held S continues as steering")


# On the fork, try an immediate release during the W tap, then seven
# releases around the rise at tick 49 with the direction already up.
func _sweep():
	route = "outer"
	var counts := {"clear":0,"walkable":0,"blocked":0}
	var shown := 0
	var before := interruptions
	hero.tuning.current_path = true
	for speed in [12,18,25]:
		for yaw in [-20,-10,-5,5,10,20]:
			for cut in [3,34,43,46,49,52,55,64]:
				await _prepare()
				pad.move(Vector2(-deg_to_rad(yaw)/.00244,0))
				await physics_frame
				await physics_frame
				hero.velocity = Vector3.FORWARD*speed
				pad.key(KEY_ALT,true)
				pad.key(KEY_W,true)
				for tick in cut:
					if tick==7:
						pad.key(KEY_W,false)
					await physics_frame
				var path := _release()
				_check(path.points.size()>1,"need an airborne catch")
				_check_mark(path)
				var kind := "clear" if not path.contact_tick else (
						"walkable" if path.normal.y>=cos(hero.floor_max_angle) else "blocked")
				counts[kind] += 1
				shown += int(_marked())
				print("Fork ",speed," ",yaw," ",cut," ",kind," ",path.contact_tick," shown ",_marked())
				pad.key(KEY_ALT,false)
				await _compare(path,false)
	print("Release sweep  ",counts,"  shown ",shown,"  interrupted ",interruptions-before)
	interruptions = before


func _camera_steering():
	for row in [["crossing",4],["left",35],["right",35],["right",48]]:
		await _arrive(row[0],row[1])
		var path := _held()
		_check(path.points!=_held(false).points,"follow held steering through the swing")
		_check(world.trace.segment_count==path.points.size()-1,"display the same held outcome")
		world.camera.auto_pan = false
		_check(_held().points==_held(false).points,"fixed aim")
		world.camera.auto_pan = true
		await _compare(path,true)
	await _arrive("left",35)
	pad.key(KEY_CTRL,true)
	await physics_frame
	_check(world.session.free_look and _held().points==_held(false).points,"Free Look holds the bearing")
	await _arrive("release",66)
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	pad.key(KEY_D,true)
	for i in 3:
		await physics_frame
		_check(world.session.lock_index>0 and not _marked(),"no release prediction under changing aim")
		_check(_held().points==_held(false).points,"target lock excludes swing follow")
	pad.mouse(MOUSE_BUTTON_RIGHT,false)
	await physics_frame
	_check(world.camera.tracking_rival() and not _marked(),"lock still easing out")
	# A steep cast gives auto-pan control early enough to turn a held
	# W away from its straight launch axis within the first 1.5 s.
	route = "blue"
	await _prepare()
	world.camera.auto_pan = true
	pad.move(Vector2(0,-300))
	await physics_frame
	await physics_frame
	hero.velocity = Basis(Vector3.UP,world.session._heading())*Vector3.FORWARD*18.
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	for tick in 7:
		await physics_frame
	_check(hero.cast_axis!=Vector3.ZERO,"straight assisted cast")
	await _compare(_held(),true)
	_check(hero.cast_axis==Vector3.ZERO,"leave the launch axis after the pan")


func _transitions():
	# Let the supporting hand cross the predicted contact without
	# flashing a diamond through the cable on frame 75.
	await _arrive("release",65)
	for frame in range(65,87):
		await physics_frame
		_check(_marked()==(preview and (frame<=72 or frame>=77)),"cable clearance at frame %d"%frame)
	await _arrive("release",67)
	pad.press(KEY_ESCAPE)
	await process_frame
	world.hud.tuning_changed.emit("current_path",1)
	_check(paused and not hero.tuning.current_path and not world.trace.visible and not _marked(),"off while paused")
	var stopped := world.session.elapsed
	pad.press(KEY_ESCAPE)
	await physics_frame
	await physics_frame
	_check(not paused and world.session.elapsed>stopped and not world.trace.visible and not _marked(),"resume with path off")
	await _arrive("release",87)
	var run := world.session
	var trace := world.trace
	var normal := _release()
	hero.tuning.path_time = .5
	trace.update_path(run)
	_check(_release().points.size()==11 and not _marked(),"no contact in the first half second")
	hero.tuning.path_time = 3.
	trace.update_path(run)
	_check(_release().points==normal.points and _marked()==preview,"long look-ahead still stops on the fork")
	hero.tuning.reset()
	hero.tuning.current_path = false
	trace.update_path(run)
	_check(not trace.visible and not _marked(),"path switch clears both cues")
	hero.tuning.current_path = true
	var eye := world.camera.global_transform
	var point := normal.points[-1]
	world.camera.look_at_from_position(point+Vector3(2,-7,1),point+Vector3.RIGHT*2.)
	trace.update_path(run)
	_check(world.camera.is_position_in_frustum(point) and run._view_ray(world.camera.position,point)
			and not _marked(),"no release cue through the underside of the fork")
	world.camera.global_transform = eye
	var rival := run.actors[3]
	var start := rival.position
	rival.position = point-hero.CHEST_OFFSET
	trace.update_path(run)
	_check(not _marked(),"a rival takes priority at the projected contact")
	rival.position = start
	hero.grip.mode = hero.SurfaceGrip.Mode.WALL
	trace.update_path(run)
	_check(not trace.visible and not _marked() and _release().points.is_empty(),"hide while gripping")
	hero.grip.reset()
	trace.update_path(run)
	_check(_marked()==preview,"fresh forecast after a grip")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await physics_frame
	_check(hero.hooked and hero.hang_time<.02,"recast between ticks")
	_check_mark(_release())
	pad.key(KEY_SPACE,true)
	await physics_frame
	_check(not hero.hooked and not _marked() and _release().points.is_empty(),"jump cancels the release forecast")
	await _compare(_held(),false,10)
	pad.key(KEY_SPACE,false)
	await _arrive("shelf",39)
	_check(hero._pending_pull>0.,"release during a transfer")
	var handoff := _release()
	pad.key(KEY_ALT,false)
	await _compare(handoff,false)
	await _arrive("release",81)
	pad.press(KEY_R)
	await physics_frame
	_check(hero.dead and not trace.visible and not _marked() and _release().points.is_empty(),"knockout")


func _choices(hidden: bool) -> Array:
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	pad = Playback.new(root,world)
	hero = world.session.player
	world.session.scored.connect(func(w,v,_at): interrupted = interrupted or (w>=0 and 0 in [w,v]))
	world.session.deflected.connect(func(a,b): interrupted = interrupted or hero in [a,b])
	_check((world.trace.release_marker!=null)==preview,"opt-in only")
	var result := []
	for row in CUTS:
		for holding in [true,false]:
			result.append(await _choice(row,holding,hidden))
	return result


func _play():
	lens.free()
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(1280,720)
	var shown := await _choices(false)
	if "--paired" in args:
		# Start from the same fresh physics world for bitwise comparison.
		world.free()
		await process_frame
		var hidden := await _choices(true)
		_check(shown==hidden,"unchanged motion and camera with path off")
	if "--sweep" in args:
		await _sweep()
	live = false
	await _camera_steering()
	await _transitions()
	for braking in [false,true]:
		await _brake(false,braking)
		await _brake(true,braking)
	# Turning and moving together used to show a false top and a false wall.
	await _stick_turn(77,Vector2(.61,0),.45,false,false,29)
	await _stick_turn(67,Vector2.RIGHT,.45,false,false,0)
	await _stick_turn(67,Vector2.ZERO,-.45,true)
	await _stick_turn(67,Vector2(0,.67),.45,true)
	await _stick_turn(77,Vector2(.61,0),.16,false)
	await _stick_turn(77,Vector2.UP,-.45,false,true)
	await _back_tap(KEY_NONE,7)
	await _back_tap(KEY_A,13)
	await _back_tap(KEY_D,7,true)
	if not failed:
		print("Release preview passed  8 decisions  16 actions  interrupted ",interruptions,
				"  max flight ",worst_flight," m  contact ",worst_contact," m")
	world.shutdown(1 if failed else 0)
