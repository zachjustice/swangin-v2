extends "./quick_cast.gd"
## Matched 60 Hz arena sweeps for #5. Run with --no-save and optionally --live.
## Lane launches start aligned to the requested heading. Switches carry in
## the actual swing and dash. Angles are in degrees, time in physics ticks.


func _lane(site: int, angle: int, speed: float, hold: int):
	await _start(site,(PI if site==1 else .0)+deg_to_rad(angle))
	var ahead := Basis(Vector3.UP,run._heading())*Vector3.FORWARD
	var side := ahead.cross(Vector3.UP)
	var start := hero.chest()
	hero.velocity = ahead*speed
	var contact := 0
	var rise := 0
	var drift := .0
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	for tick in range(1,91):
		await physics_frame
		if tick==hold:
			pad.key(KEY_W,false)
		if not contact and hero.get_slide_collision_count():
			contact = tick
		if not rise and hero.in_window():
			rise = tick
		drift = maxf(drift,absf((hero.chest()-start).dot(side)))
	pad.key(KEY_ALT,false)
	var travel := hero.chest()-start
	print("LANE,%d,%d,%d,%d,%d,%.2f,%d,%d,%.2f,%.2f,%.2f"%[
			site,angle,speed,hold,int(hero.hooked),(hero.anchor-start).dot(side),
			contact,rise,travel.dot(ahead),travel.dot(side),drift])


func _switch(site: int, angle: int, moment: int, dash: bool, hold := 7):
	await _start(site,PI if site==1 else .0)
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	for tick in moment:
		if tick==12 and dash:
			pad.press(KEY_SHIFT)
		if tick==moment-2:
			pad.key(KEY_W,false)
		await physics_frame
	var old := hero.anchor
	var entry := hero.velocity
	var release := hero.release_velocity()
	var prior := entry
	var contact := 0
	var caught := Vector3.ZERO
	var peak := .0
	var turn := .0
	var heading := .0
	var change := .0
	pad.move(Vector2(-deg_to_rad(angle)/PIXEL,.0))
	pad.key(KEY_W,true)
	for tick in range(1,41):
		await physics_frame
		if tick==1:
			caught = hero.velocity
		if tick==hold:
			pad.key(KEY_W,false)
		if not contact and hero.get_slide_collision_count():
			contact = tick
		turn = maxf(turn,rad_to_deg(prior.angle_to(hero.velocity)))
		var flat := hero.velocity.slide(Vector3.UP)
		heading = maxf(heading,rad_to_deg(prior.slide(Vector3.UP).angle_to(flat)))
		change = maxf(change,prior.distance_to(hero.velocity))
		peak = maxf(peak,hero.velocity.length())
		prior = hero.velocity
		if tick==12 or tick==40:
			var label := "SWITCH" if tick==12 else "LATE"
			if hold>7:
				label += "_HELD"
			print("%s,%d,%d,%d,%d,%d,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f"%[
					label,site,angle,moment,int(dash),int(hero.hooked and hero.anchor!=old),contact,
					entry.length(),release.length(),caught.length(),prior.length(),peak,
					entry.distance_to(caught),change,rad_to_deg(entry.angle_to(caught)),turn,heading])
	pad.key(KEY_W,false)
	pad.key(KEY_ALT,false)


func _let_go(speed: float, tick: int):
	await _start(0,.0)
	hero.velocity = Vector3.FORWARD*speed
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await _ticks(tick)
	var entry := hero.velocity
	var lift := hero.in_window()
	pad.key(KEY_ALT,false)
	await physics_frame
	var exit := hero.velocity
	var highest := hero.position.y
	var first := 0
	for f in 59:
		await physics_frame
		highest = maxf(highest,hero.position.y)
		if hero.get_slide_collision_count():
			first = f+2
			break
	print("LEAVE,%d,%d,%d,%.2f,%.2f,%.2f,%.2f,%d"%[speed,tick,int(lift),
			entry.length(),exit.slide(Vector3.UP).length(),exit.y,highest,first])


func _play():
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	pad = Playback.new(root,world)
	# Same approach and launch for each triple. Fixed around the first rise.
	for pair in [[12.,65],[18.,52],[25.,41]]:
		for offset in [-6,0,12]:
			await _let_go(pair[0],pair[1]+offset)
	if "--release" not in args:
		for hold in [7,90]:
			for site in 3:
				for angle in ANGLES:
					for speed in [12.,18.,25.]:
						await _lane(site,angle,speed,hold)
		for site in 3:
			for angle in ANGLES+[-90,-45,45,90]:
				for moment in [21,24,38,52,65,81,96]:
					await _switch(site,angle,moment,moment==21)
			# Direction changes near the end of the initial pull can snap
			# several ticks later. Check through both the tap and held arcs.
			for angle in [-90,90]:
				for moment in [25,28,31]:
					for hold in [7,40]:
						await _switch(site,angle,moment,true,hold)
	world.shutdown(0)
