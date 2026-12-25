extends SceneTree
## Replay directional casts in the live arena. --sweep prints the full matrix
## for a before/after comparison, --sides tests lateral transfers, --live
## enables opponents and --cost times switches.

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const STATIONS := Canopy.Grove.STATIONS
const ANGLES := [-20,-10,-5,0,5,10,20]
const PIXEL := .00244
var world: Canopy
var run: Canopy.Duel
var hero: Canopy.Duel.Climber
var pad: Playback
var args := OS.get_cmdline_user_args()
var failures := 0


func _initialize():
	_play.call_deferred()


func _expect(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error("Quick Cast failed: "+label)


func _ticks(n: int):
	for f in n:
		await physics_frame


func _start(site: int, yaw: float):
	run.bot_random.seed = 16
	world.start(false)
	world.camera.auto_pan = false
	if "--live" not in args:
		for brain in run._brains:
			brain.wait = 100.
		run.actors[1].spawn(STATIONS[5])
		run.actors[2].spawn(STATIONS[4])
	elif site!=0:
		run.actors[site].spawn(STATIONS[0])
		run.actors[site].protection = .0
	if site!=0:
		hero.spawn(STATIONS[site])
		hero.protection = .0
		run.nearest_pad = site
		world.camera.start(false)
	await _ticks(12)
	pad.move(Vector2(wrapf(world.camera.yaw-yaw,-PI,PI)/PIXEL,.0))
	await _ticks(2)


func _cast(site: int, angle: int, key: Key, hold := 7, speed := .0, switch := 0,
		dash := false, footing := -1) -> Vector3:
	var yaw := PI if site==1 else .0
	await _start(site,yaw if switch else yaw+deg_to_rad(angle))
	pad.key(KEY_ALT,true)
	if switch:
		pad.key(KEY_W,true)
		for tick in switch:
			if tick==12 and dash:
				pad.press(KEY_SHIFT)
			if tick==switch-2:
				pad.key(KEY_W,false)
			await physics_frame
		pad.move(Vector2(-deg_to_rad(angle)/PIXEL,.0))
	elif speed:
		# Controlled approach velocity before casting. Transfers above use
		# only the momentum earned by the running swing and dash.
		hero.velocity = Basis(Vector3.UP,yaw)*Vector3.FORWARD*speed
	var entering := hero.velocity.length()
	var from := hero.chest()
	var bearing: Vector3 = Basis(Vector3.UP,run._heading())*run._high.DIRECTIONS[key].normalized()
	var previous := hero.anchor if hero.hooked else Vector3.INF
	var first := 0
	var rise := 0
	var floor_hit := false
	var planted := 0
	var caught := false
	var lost := hero.dead
	pad.key(key,true)
	for tick in range(1,91):
		await physics_frame
		if tick==1:
			caught = hero.hooked and hero.anchor!=previous
			if previous.is_finite() and run.quick_miss>.0 and not hero.dead:
				_expect(hero.hooked and hero.anchor==previous,"an empty recast keeps the old line")
		if tick==hold:
			pad.key(key,false)
		if not first and hero.get_slide_collision_count():
			first = tick
			floor_hit = hero.get_slide_collision(0).get_normal().y>=cos(hero.floor_max_angle)
		if first and hero.grounded and not hero.dead and tick-first==planted:
			planted += 1
		if not rise and hero.in_window():
			rise = tick
		lost = lost or hero.dead
	pad.key(KEY_ALT,false)
	var travel := hero.chest()-from
	var advance := travel.dot(bearing)
	var drift := absf(travel.dot(bearing.cross(Vector3.UP)))
	var blocked := first>0 and not floor_hit and (not rise or first<=rise)
	var label := "%d,%d,%s,%d,%d,%d,%d"%[site,angle,OS.get_keycode_string(key),hold,speed,switch,int(dash)]
	print("CAST,",label,",%.2f,%d,%d,%d,%d,%d,%d,%.2f,%.2f"%[entering,int(caught),int(lost),
			first,int(floor_hit),rise,int(blocked),advance,drift])
	if footing>=0:
		_expect(caught and not lost and floor_hit,"side transfer reaches walkable wood "+label)
		if footing>0:
			_expect(planted>=footing,"keep footing after the side transfer "+label)
	elif "--sweep" not in args and "--sides" not in args:
		_expect(caught and not lost and not blocked,"clear the dip "+label)
		_expect(advance>12. and drift<6.,"follow the requested bearing "+label)
		_expect(run.bark_grip(from,hero.anchor).distance_to(hero.anchor)<.1,"catch real bark "+label)
		if dash:
			_expect(entering>20. and rise>0 and drift<advance*.1,"redirect a fast handoff before the lip "+label)
		elif switch:
			_expect(advance>22.,"clear the near branch on the second swing")
		# On the fork a tempting early cue still led into the same wall.
		# A replacement must clear it through the whole comparison.
		if site==2:
			_expect(not first,"keep the fork route clear after the release cue")
			if dash or speed==25.:
				_expect(advance>26. and drift<5.,"carry momentum past the fork on the requested bearing")
	return hero.anchor


func _manual(site: int):
	await _start(site,PI if site==1 else .0)
	run.aim_help = false
	pad.move(Vector2(.0,(world.camera.pitch-.35)/PIXEL))
	await _ticks(2)
	hero.velocity = (Vector3.BACK if site==1 else Vector3.FORWARD)*25.
	var point := run.aim_point
	_expect(run.grip_available(),"manual target visible from station %d"%site)
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await _ticks(1)
	_expect(hero.hooked and hero.anchor.distance_to(point)<.01,"respect the reticle at speed")
	pad.mouse(MOUSE_BUTTON_LEFT,false)


# Interrupt a turning transfer while its pull is still arriving.
func _interrupt(site: int, turn: int, recast: int, delay: int, key: Key):
	await _start(site,.0)
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	await _ticks(recast-2)
	pad.key(KEY_W,false)
	await _ticks(2)
	var opening := hero.anchor
	pad.move(Vector2(-deg_to_rad(turn)/PIXEL,.0))
	pad.press(KEY_W)
	await _ticks(delay)
	var pivot := hero.anchor
	var label := "%d degrees, %s after %d ticks"%[turn,OS.get_keycode_string(key),delay]
	_expect(hero.hooked and pivot!=opening,"turn before interrupting "+label)
	var from := hero.chest()
	var bearing: Vector3 = Basis(Vector3.UP,run._heading())*run._high.DIRECTIONS[key].normalized()
	pad.press(key)
	var first := 0
	for tick in range(1,91):
		await physics_frame
		if not first and hero.get_slide_collision_count():
			first = tick
	var advance := (hero.chest()-from).dot(bearing)
	_expect(hero.hooked and hero.anchor!=pivot and not hero.dead and advance>3.,"redirect "+label)
	_expect(not first,"clear the interrupted transfer %s (hit at %d)"%[label,first])
	pad.key(KEY_ALT,false)


func _sweep():
	for site in 3:
		for angle in ANGLES:
			for speed in [12.,18.,25.]:
				await _cast(site,angle,KEY_W,7,speed)
			for key in [KEY_W,KEY_Q,KEY_E,KEY_A,KEY_D,KEY_S]:
				await _cast(site,angle,key)
			for switch in [24,38,52,65,81,96]:
				await _cast(site,angle,KEY_W,7,.0,switch)
			await _cast(site,angle,KEY_W,7,.0,21,true)
		for hold in [3,12,15,36]:
			await _cast(site,0,KEY_W,hold)


func _sides():
	for site in 3:
		for dash in [false,true]:
			var times := [18,21,24,25,28] if dash else [38,24,52,65,81]
			for switch in times:
				for angle in ANGLES:
					for key in [KEY_A,KEY_D,KEY_Q,KEY_E]:
						await _cast(site,angle,key,7,.0,switch,dash)


func _cost():
	var times: Array[int] = []
	var casts := 0
	for i in 8:
		await _start(i%3,PI if i%3==1 else .0)
		pad.key(KEY_ALT,true)
		pad.press(KEY_W)
		await _ticks(24)
		for tick in 24:
			var previous := hero.anchor
			var clock := Time.get_ticks_usec()
			pad.press(KEY_E if tick%2==0 else KEY_Q)
			await physics_frame
			times.append(Time.get_ticks_usec()-clock)
			casts += int(hero.anchor!=previous)
		pad.key(KEY_ALT,false)
	times.sort()
	print("Switches %d/%d, frame median %d p95 %d worst %d us"%[
			casts,times.size(),times[times.size()/2],times[ceili(times.size()*.95)-1],times[-1]])


func _play():
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	pad = Playback.new(root,world)
	print("CAST,site,angle,key,hold,speed,switch,dash,incoming,caught,lost,contact,floor,rise,blocked,progress,cross_track")
	if "--cost" in args:
		await _cost()
	elif "--sides" in args:
		await _sides()
	elif "--sweep" in args:
		await _sweep()
	else:
		for site in 3:
			await _manual(site)
		var center := await _cast(0,0,KEY_W,7,25.)
		for angle in [-5,5]:
			var grip := await _cast(0,angle,KEY_W,12,25.)
			_expect(grip.distance_to(center)<.1,"stable pivot with small bearing changes")
		await _cast(1,-20,KEY_W,3,18.)
		await _cast(2,20,KEY_W,7,18.)
		await _cast(2,20,KEY_W,7,25.)
		# A clear but sideways catch once cost 13 m for a one-degree turn.
		var previous := Vector3.INF
		for angle in range(10,21):
			await _cast(2,angle,KEY_W,7,.0,21,true)
			var endpoint := hero.chest().slide(Vector3.UP)
			if previous.is_finite():
				_expect(endpoint.distance_to(previous)<4.,"stable fork route at %d degrees"%angle)
			previous = endpoint
		for angle in [14,15,16]:
			await _cast(2,angle,KEY_W,7,.0,18,true)
		await _cast(0,20,KEY_E)
		await _cast(0,20,KEY_W,7,.0,38)
		await _cast(0,-20,KEY_W,7,.0,21,true)
		# The first three routes can slide past the edge. The late yellow
		# transfer stays on top for the contact tick and 30 further ticks.
		await _cast(0,-20,KEY_E,7,.0,38,false,0)
		await _cast(0,20,KEY_D,7,.0,38,false,0)
		await _cast(2,20,KEY_A,7,.0,38,false,0)
		for angle in [10,20]:
			await _cast(1,-angle,KEY_D,7,.0,52,false,0)
			await _cast(0,angle,KEY_A,7,.0,81,false,31)
		for delay in [4,8,12]:
			await _interrupt(2,-90,38,delay,KEY_E)
		for delay in [2,4]:
			await _interrupt(0,90,45,delay,KEY_W)
		await _interrupt(0,90,45,8,KEY_Q)
	print("Quick Cast  ",failures," failures")
	world.shutdown(int(failures>0))
