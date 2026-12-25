extends "./climbing.gd"
## --sweep varies keyboard timing. Add --fixed to use the same input durations
## even after touchdown. --stick and --nearby use fixed durations. Add --live for bots.

const LOW := BOUGH-Vector3.UP*1.5
const FORK_EDGE := Vector3(1.733795,2.586259,-2.799149)
const Path := Canopy.SwingTrace.SwingPath
# Tap lengths that left the climber hanging on b76b6bc, by steering delay.
const HANGS := [[10,13],[11,11],[10,10],[7,11],[6,9],[5,9],[5,5],[5,5]]
var live := false
var fixed := false
var unit_scale := false


func axis(control: JoyAxis, value: float):
	var event := InputEventJoypadMotion.new()
	event.axis = control
	event.axis_value = value
	event.device = 7
	root.push_input(event)


func pad_button(button: JoyButton, down: bool):
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	event.device = 7
	root.push_input(event)


func jump(stick: float, down: bool):
	if stick==.0:
		pad.key(KEY_SPACE,down)
	else:
		pad_button(JOY_BUTTON_A,down)


func forward(stick: float, down: bool):
	if stick==.0:
		pad.key(KEY_W,down)
	else:
		axis(JOY_AXIS_LEFT_Y,-stick if down else .0)


# Jump six ticks after a real rope impact. Only viewport inputs from here.
func start_return(at: Vector3, delay: int, stick: float, speed: float, degrees: float):
	run.bot_random.seed = 17
	if speed==.0:
		speed = 10. if at==LOW else 9.
	setup_spring(at,Vector3(-speed,-3,0),live)
	if unit_scale:
		# On b76b6bc, use the fresh capsule size even after many rounds.
		hero.scale = Vector3.ONE
	if live:
		hero.protection = .0
	world.camera.yaw += deg_to_rad(degrees)
	if stick==.0:
		pad.mouse(MOUSE_BUTTON_LEFT,true)
	else:
		axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	if delay<0:
		forward(stick,true)
	await impact()
	await ticks(6)
	jump(stick,true)


# Keep the cast held. Use a fixed 42-tick input for low rim attempts so
# a blocked mantle receives exactly the same input as a successful one.
func recover(at: Vector3, delay: int, stick := .0, speed := .0, degrees := .0,
		tap := 0, resume := false) -> Dictionary:
	await start_return(at,delay,stick,speed,degrees)
	var timed := (at==LOW and delay>=45) or (fixed and tap==0)
	var result := "fall"
	var sides := 0
	var turn := -1
	var landed := -1
	var caught := false
	var climbed := false
	var detached := true
	var arc := PackedVector3Array()
	for frame in 180:
		if frame==delay:
			forward(stick,true)
		if tap and frame==delay+tap:
			forward(stick,false)
		if resume and frame==110 and (fixed or landed<0):
			forward(stick,true)
		# The baseline pull-up plants on tick 133. In the fixed trial,
		# let go on the following tick even if the climb was blocked.
		if resume and frame==(134 if fixed else 152):
			forward(stick,false)
		if timed and frame==delay+42:
			forward(stick,false)
			jump(stick,false)
		await physics_frame
		detached = detached and not hero.hooked
		if turn<0 and hero.velocity.x<.0:
			turn = frame
		if delay==3 and not live:
			if frame==3:
				arc = Path.predict(hero).points
			var sample := mini(6,(tap-1)/3) if tap else 6
			if frame==3+sample*3 and not sides and not hero.get_slide_collision_count():
				expect(arc.size()>sample and arc[sample].distance_to(hero.chest())<.01,"spring forecast within 1 cm")
		caught = caught or hero.grip.mode==Mode.LEDGE
		climbed = climbed or hero.grip.mode==Mode.MANTLE
		if hero.grounded and landed<0:
			landed = frame
			if not timed and not fixed:
				forward(stick,false)
				jump(stick,false)
		if landed>=0:
			if not hero.grounded:
				result = "slip"
				break
			if frame-landed>=30:
				result = "mantle" if caught and climbed else "land"
				break
		elif hero.grip.mode==Mode.FREE and hero.get_slide_collision_count()>0:
			sides += 1
		if hero.dead:
			break
		# A clean pass beyond the far edge with feet above the surface.
		if at!=PORCH and hero.position.x<.0 and hero.position.y> -4. and not hero.grounded:
			result = "exit"
			break
	if hero.grip.mode!=Mode.FREE:
		result = "hang"
	forward(stick,false)
	jump(stick,false)
	if stick==.0:
		pad.mouse(MOUSE_BUTTON_LEFT,false)
	else:
		axis(JOY_AXIS_TRIGGER_RIGHT,.0)
	expect(detached,"one jump releases the line despite a held cast")
	return {"result":result,"sides":sides,"turn":turn,"landed":landed}


func connect_pad():
	for id in Input.get_connected_joypads():
		Input.joy_connection_changed.emit(id,false)
	Input.joy_connection_changed.emit(7,true)


# Coast past the low bough. Compare the same high catch with and without LB.
func escape_below(stick: float, reel := false) -> Vector3:
	await start_return(LOW,1,stick,10.,.0)
	var cast := 104 if stick else 90
	var anchor := Vector3.ZERO
	var clear := true
	var high := false
	for f in cast+91:
		if f in [1,26]: forward(stick,f==1)
		if stick:
			match f:
				90:
					pad_button(JOY_BUTTON_RIGHT_STICK,true)
					pad_button(JOY_BUTTON_RIGHT_STICK,false)
				94:
					axis(JOY_AXIS_TRIGGER_RIGHT,.0)
					jump(stick,false)
				104:
					axis(JOY_AXIS_TRIGGER_RIGHT,1.)
					if reel: pad_button(JOY_BUTTON_LEFT_SHOULDER,true)
				194: pad_button(JOY_BUTTON_LEFT_SHOULDER,false)
		elif f==89:
			pad.mouse(MOUSE_BUTTON_LEFT,false)
			jump(stick,false)
		elif f==90:
			pad.key(KEY_ALT,true)
			pad.press(KEY_F)
		await physics_frame
		clear = clear and not hero.dead and hero.hooked==(f>=cast)
		if f==cast:
			expect(hero.position.y<LOW.y,"start the escape below the bough")
			anchor = hero.anchor
		if f>=cast:
			clear = clear and hero.anchor==anchor and not hero.is_on_wall()
			high = high or hero.position.y>.0
	expect(clear and anchor.y>.0 and hero.hang_time>1.5,"keep one clear high line for 90 more ticks")
	if stick:
		expect(high==reel,"LB reels above deck height, RT alone hangs below")
		axis(JOY_AXIS_TRIGGER_RIGHT,.0)
	else:
		pad.key(KEY_ALT,false)
	return anchor


func stick_sweep():
	connect_pad()
	for strength in [.6,.8,1.]:
		for delay in [0,1,2,4,5,6]:
			for tap in [6,9,10,12,15,18,21,23,24,180]:
				await stick_trial(strength,delay,tap)
		for delay in [30,33,40,45,50,60,65,66,70,74,75]:
			await stick_trial(strength,delay,0)


func stick_trial(strength: float, delay: int, tap: int):
	var t := await recover(LOW,delay,strength,10.,.0,tap)
	print("STICK,",strength,",",delay,",",tap,",",t.result,",",t.turn,",",t.sides,",",t.landed)


func nearby():
	# Test the shoulders of the 10 m/s timing window with identical taps.
	for speed in [9.,9.5,9.75,9.9,10.,10.1,10.25,10.5,11.]:
		for delay in 8:
			for duration in range(5,31):
				var t := await recover(LOW,delay,.0,speed,.0,duration)
				print("REGION,",speed,",",delay,",",duration,",",t.result,",",t.sides,",",t.turn,",",t.landed)


func sweep():
	for start: Vector3 in [BOUGH,LOW,PORCH]:
		for delay in range(-1,76):
			var trial := await recover(start,delay)
			print("Recovery ",start," ",delay," ",trial.result," ",trial.sides," ",trial.turn," ",trial.landed)
	for delay in 8:
		for tap in range(5,31):
			var trial := await recover(LOW,delay,.0,10.,.0,tap)
			print("Tap ",delay," ",tap," ",trial.result," ",trial.sides," ",trial.turn," ",trial.landed)
		for tap in range(HANGS[delay][0],HANGS[delay][1]+1):
			var trial := await recover(LOW,delay,.0,10.,.0,tap,true)
			print("Resume ",delay," ",tap," ",trial.result," ",trial.landed)
	for speed: float in [12.,18.,25.]:
		for heading: float in [-20.,-10.,-5.,.0,5.,10.,20.]:
			for delay in [1,3]:
				var trial := await recover(LOW,delay,.0,speed,heading)
				print("Early ",speed," ",heading," ",delay," ",trial.result," ",trial.sides," ",trial.turn)


# Traverse the open strip by each front edge, then pass below the same deck.
func porches():
	for i in 2:
		var center: Vector3 = Canopy.Grove.STATIONS[i]
		var bearing := Vector3.FORWARD if i==0 else Vector3.BACK
		for speed: float in [12.,18.,25.]:
			for keep_running in [false,true]:
				setup_fall(center+Vector3.RIGHT*1.35+Vector3.UP+bearing*(2.15-speed*.1))
				hero.air_time = .45
				hero.velocity = bearing*speed+Vector3.DOWN*9.
				world.camera.start(false)
				world.camera.yaw = .0 if i==0 else PI
				world.camera._look_time = 3.
				pad.key(KEY_W,true)
				for frame in 12:
					await physics_frame
					if hero.grounded:
						break
				var distance := (hero.position-center).dot(bearing)
				expect(hero.grounded and distance>2. and distance<3.1,"land in the final metre of porch %d"%i)
				var stayed := true
				for frame in 30:
					if frame==9 and not keep_running:
						pad.key(KEY_W,false)
					await physics_frame
					stayed = stayed and hero.grounded
				pad.key(KEY_W,false)
				var clear := (hero.position-center).dot(bearing)>4. and not hero.grounded
				expect((clear if keep_running else stayed) and hero.grip.mode==Mode.FREE,
						"stop or run through at %.0f m/s"%speed)
			setup_fall(center+Vector3(5.5,-3.3,bearing.z*1.3))
			hero.velocity = Vector3(-speed,-2,0)
			var clear := true
			for frame in 20:
				await physics_frame
				clear = clear and hero.get_slide_collision_count()==0
				if hero.position.x-center.x<3.3:
					break
			expect(clear and hero.position.x-center.x<3.3,"dive under porch %d at %.0f m/s"%[i,speed])


func trunk():
	for glance in [true,false]:
		setup_fall(Vector3(-12.48,6.,-1.6))
		hero.velocity = Vector3(-4,-4,-18) if glance else Vector3(-12,-4,0)
		var contacts := 0
		for frame in 20:
			var speed := (hero.velocity+Vector3.DOWN*hero.GRAVITY/60.).length()
			await physics_frame
			if hero.get_slide_collision_count():
				contacts += 1
				if glance:
					expect(hero.velocity.length()<=speed+.01,"a brush cannot build speed")
		if glance:
			expect(contacts>0 and hero.grip.mode==Mode.FREE and hero.velocity.z< -17.,"slide round the trunk")
		else:
			expect(hero.grip.mode==Mode.WALL,"a head-on impact still catches the trunk")


# On a steep lip the capsule can slide past its last support on the
# touchdown tick, before the next neutral step can brake.
func rim_stops():
	for test in [[10.3,4,16],[10.75,2,18]]:
		var speed: float = test[0]
		var delay: int = test[1]
		var tap: int = test[2]
		run.bot_random.seed = 17
		setup_spring(LOW,Vector3(-speed,-3,0))
		pad.mouse(MOUSE_BUTTON_LEFT,true)
		await impact()
		await ticks(6)
		pad.key(KEY_SPACE,true)
		await ticks(delay)
		await hold(KEY_W,tap)
		var planted := false
		for frame in 90:
			var before := hero.global_position
			await physics_frame
			if not hero.grounded or hero.get_slide_collision_count()==0:
				continue
			var hit := hero.get_slide_collision(0)
			var first := before+hit.get_travel()
			expect(hit.get_normal().y>=cos(hero.floor_max_angle) and hero.global_position.distance_to(first)<.001,
					"stop at the first walkable contact")
			var sweep := (hit.get_travel()+hit.get_remainder())*Engine.physics_ticks_per_second
			expect(hero.velocity.distance_to(sweep.slide(Vector3.UP))<.001 and hero.velocity.y<=.0,
					"keep impact speed without adding lift")
			planted = true
			for tick in 30:
				await physics_frame
				planted = planted and hero.grounded
			break
		expect(planted,"hold a neutral landing on the rim at %.2f m/s"%speed)
		pad.key(KEY_SPACE,false)
		pad.mouse(MOUSE_BUTTON_LEFT,false)
		var short_tap := await recover(LOW,delay,.0,speed,.0,tap-1)
		var overshoot := await recover(LOW,delay,.0,speed,.0,tap+1)
		expect(short_tap.result=="land" and overshoot.landed<0,"one tick shorter lands and one longer misses")


# Replay the approach to the middle fork one tick before contact.
# The first triangle is too steep but two neighbours support a foot.
func approach_fork(mode: String, slack := .88532):
	setup_fall(Vector3.UP*35.)
	await ticks(2)
	hero.global_position = FORK_EDGE+Vector3.LEFT*.01 if mode=="outside" else FORK_EDGE
	if mode!="free":
		hero.launch_hook(Vector3(.305579,18.21974,.218018))
		hero.reel(slack)
		pad.mouse(MOUSE_BUTTON_LEFT,true)
	hero.velocity = Vector3(-.395608,-5.864524,.320496)
	hero.air_time = .4


func fork_landing():
	# At .75 m the line is clear at first but inside the one-tick margin on arrival.
	for mode in ["slack","free","outside","taut","near","recast"]:
		await approach_fork(mode,.0 if mode=="taut" else (.75 if mode=="near" else .88532))
		var rope := hero.rope_length
		await physics_frame
		if mode=="outside":
			expect(not hero.grounded,"no foothold past the last walkable face")
		elif mode in ["taut","near"]:
			expect(hero.hooked and hero._landing_downhill==Vector3.ZERO,"no brake near the rope limit")
		elif mode=="recast":
			hero.launch_hook(hero.anchor+Vector3.RIGHT*3.)
			expect(hero._landing_downhill==Vector3.ZERO and hero._landing_left==.0,"fresh casts clear both landing brakes")
		else:
			var hit := hero.get_slide_collision(0) if hero.get_slide_collision_count()>0 else null
			expect(hit and hero.global_position.distance_to(FORK_EDGE+hit.get_travel())<.001,"stop on the first supported sweep")
			var planted := hero.grounded and hero.velocity.length()>.0
			for tick in 30:
				await physics_frame
				planted = planted and hero.grounded and hero.velocity.is_zero_approx()
			expect(planted and hero.hooked==(mode=="slack") and hero.rope_length==rope,"hold the fork without reeling")
		pad.mouse(MOUSE_BUTTON_LEFT,false)

	# Start with enough slack that the wheel cannot pull the line taut.
	for delay in [0,1]:
		for button in [KEY_E,KEY_Q,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var wheel: bool = button in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]
			var direction := -1. if button in [KEY_Q,MOUSE_BUTTON_WHEEL_UP] else 1.
			await approach_fork("slack",2.88532)
			var rope := hero.rope_length
			await ticks(delay)
			if wheel: pad.mouse(button,true)
			else: pad.key(button,true)
			await physics_frame
			expect(hero.hooked and (hero.rope_length-rope)*direction>.0 and hero._landing_downhill==Vector3.ZERO
					and hero.velocity.length()>.0,"manual reel on or after contact keeps control")
			if wheel: pad.mouse(button,false)
			else: pad.key(button,false)
			pad.mouse(MOUSE_BUTTON_LEFT,false)


func repeated_starts():
	# Even sub-millimetre changes to the capsule can change a grazing
	# contact. Retry the same jump after four shorter attempts.
	var first := await recover(LOW,0,.0,9.,.0,25)
	for length in range(5,9):
		await recover(LOW,0,.0,9.,.0,length)
	var retry := await recover(LOW,0,.0,9.,.0,25)
	expect(first==retry,"identical steering and contact after restarting the round")
	# A mid-round respawn can start from any facing, without the usual
	# return to the porch that a fresh round performs before setup.
	var start: Transform3D
	for dx in [.0,1785.]:
		world.start(false)
		pad.move(Vector2(dx,.0))
		await ticks(3)
		hero.spawn(LOW)
		if dx==.0:
			start = hero.global_transform
		else:
			expect(hero.global_transform==start,"same collision transform after turning and respawning")


func play():
	await setup_world()
	var args := OS.get_cmdline_user_args()
	if "--stick" in args or "--sweep" in args or "--nearby" in args:
		live = "--live" in args
		fixed = "--fixed" in args or "--stick" in args or "--nearby" in args
		unit_scale = "--unit-scale" in args
		if "--nearby" in args:
			await nearby()
		elif "--stick" in args:
			await stick_sweep()
		else:
			await sweep()
	else:
		await repeated_starts()
		await rim_stops()
		await fork_landing()
		var seam := await recover(LOW,2,.0,9.75,.0,12)
		expect(seam.result=="land","stand where a second face of the low bough supports the capsule")
		for delay in [-1,0,1,3,6]:
			var early := await recover(LOW,delay)
			expect(early.sides==0 and early.turn in range(1,19) and early.result=="exit",
					"clear the bulge and steer back without repeated impacts at %d"%delay)
		# A brief correction has to turn the player before the stick or key
		# goes neutral. Holding forward for the whole arc hides this failure.
		for pair in [[0,23],[1,12],[1,14],[2,11],[2,12],[3,12],[4,10],[6,6],[6,9],[1,21],[3,21],[5,18]]:
			var tap := await recover(LOW,pair[0],.0,10.,.0,pair[1])
			expect(tap.result=="land" and tap.turn in range(1,pair[0]+pair[1]),
					"steer at +%d for %d ticks, then coast onto the bough"%pair)
		# A slower approach hits a steeper part of the underside.
		for speed in [9.,9.5,10.1,10.5,11.]:
			var coast := await recover(LOW,1,.0,speed,.0,19)
			expect(coast.result=="land","steer and coast after a %.1f m/s approach"%speed)
		# Let the hands settle. A second press should finish the climb.
		for pair in [[0,10],[0,12],[3,7],[4,7],[4,8],[4,9],[5,6]]:
			var retry := await recover(LOW,pair[0],.0,10.,.0,pair[1],true)
			expect(retry.result in ["land","mantle"],"recover after a pause at +%d for %d ticks"%pair)
		var open := await recover(BOUGH,0)
		expect(open.sides==0 and open.turn in range(1,10),"immediate steering past a vertical face")
		var fast := await recover(LOW,3,.0,18.)
		expect(fast.sides==0 and fast.turn in range(1,10) and fast.result=="exit","turn at full speed after clearing wood")
		for delay in [65,66,70,74]:
			var late := await recover(LOW,delay)
			expect(late.result=="mantle" and late.sides==0,"pull over the rounded rim at %d"%delay)
		var miss := await recover(LOW,75)
		expect(miss.result=="fall","too late to reach the rim")
		var deck := await recover(PORCH,48)
		expect(deck.result=="land","steer back to the porch")
		await porches()
		await trunk()
		await escape_below(.0)
		connect_pad()
		var pad_exit := await recover(LOW,3,.8)
		expect(pad_exit.sides==0 and pad_exit.turn in range(1,19),"partial stick steers away from the underside")
		var pad_tap := await recover(LOW,1,1.,10.,.0,12)
		expect(pad_tap.result=="land","a quick full-stick correction lands after releasing the stick")
		for pair in [[.6,2,12],[.8,0,24],[.8,4,10],[.8,5,18]]:
			var partial := await recover(LOW,pair[1],pair[0],10.,.0,pair[2])
			expect(partial.result=="land","coast onto the bough with %.1f stick at +%d for %d ticks"%pair)
		var pad_return := await recover(LOW,70,1.)
		expect(pad_return.result=="mantle","trigger and A give the same ledge recovery")
		live = true
		var held := await escape_below(1.)
		var reeled := await escape_below(1.,true)
		expect(held.is_equal_approx(reeled),"compare RT and RT with LB on the same grip")
	print("Spring recovery  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
