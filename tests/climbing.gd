extends SceneTree
## Fly into real bark and porch edges. Only player inputs drive the climb.

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const Mode := Canopy.Duel.Climber.SurfaceGrip.Mode
const PORCH := Vector3(5.5,-.6,22.7)
const OAK := Vector3(-11.5,7,-1.6)
const BOUGH := Vector3(5.45,-4.7,16)
var world: Canopy
var run: Canopy.Duel
var hero: Canopy.Duel.Climber
var pad: Playback
var checks := 0
var failures := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Climbing check failed: %s at %s, mode %s" % [label,hero.position,Mode.keys()[hero.grip.mode]])


func ticks(n: int):
	for frame in n:
		await physics_frame


func hold(key: Key, count: int):
	pad.key(key,true)
	await ticks(count)
	pad.key(key,false)


func setup_fall(at: Vector3, live := false):
	world.start(false)
	if not live:
		for brain in run._brains:
			brain.wait = 100.
		# Keep the west recovery limb clear of opponents.
		run.actors[2].spawn(Canopy.Grove.STATIONS[5])
	hero.spawn(at)
	hero.velocity = Vector3(-9,-4,0) if at==OAK else Vector3(-8,-3,0)


func approach(at: Vector3):
	setup_fall(at)
	await ticks(25)
	var mode := Mode.WALL if at==OAK else Mode.LEDGE
	expect(hero.grip.mode==mode and not hero.grounded and not hero.hooked,
			"catch in free flight from "+str(at))
	var start := hero.position
	await ticks(24)
	expect(hero.grip.mode==mode and hero.position.distance_to(start)<.12,"stay put with no input")


func takeoff_and_contact():
	var jumps: Array[int] = []
	var impacts: Array[Vector3] = []
	var launch := func(kind: int): jumps.append(kind)
	var strike := func(_at: Vector3, n: Vector3, speed: float): impacts.append(n*speed)
	hero.launched.connect(launch)
	hero.struck.connect(strike)
	setup_fall(Canopy.Grove.STATIONS[0])
	hero.velocity = Vector3.ZERO
	await ticks(18)
	expect(impacts.is_empty(),"placing the player on the deck is silent")
	pad.press(KEY_SPACE)
	await ticks(30)
	pad.key(KEY_SPACE,true)
	await ticks(1)
	expect(hero.velocity.y>10. and jumps==[Canopy.Duel.Climber.Jump.GROUND,Canopy.Duel.Climber.Jump.AIR],
			"air jump starts this tick, before button release")
	pad.key(KEY_SPACE,false)
	await ticks(100)
	expect(hero.grounded and impacts.size()==1 and impacts[0].y>13.,
			"land once with the speed before contact")
	impacts.clear()
	await approach(OAK)
	expect(impacts.size()==1 and impacts[0].x>5.,"resolve one impact into a wall grip")
	pad.press(KEY_SPACE)
	await ticks(1)
	expect(jumps.size()==3 and jumps[-1]==Canopy.Duel.Climber.Jump.WALL,"spring from the wall")
	hero.launched.disconnect(launch)
	hero.struck.disconnect(strike)


# The gloves must beat the hips to the porch and hold it as the body drops.
func lip_catch():
	setup_fall(PORCH)
	world.camera.yaw = PI*.5
	world.camera._look_time = 1.
	var rig := world.rigs[0]
	var contacts := 0
	for tick in 14:
		await physics_frame
		if tick==5:
			expect((hero.position-rig.hand).dot(rig.global_basis.z)>.4,"reach forward before contact")
		if hero.grip.mode!=Mode.LEDGE:
			continue
		contacts += 1
		for i in 2:
			var glove := rig._frames[rig._bones[&"HandL" if i==0 else &"HandR"]]
			var palm := rig.to_global(glove*Vector3(.024 if i==0 else -.024,-.08,0))
			var target := hero.grip.lip+Vector3.UP.cross(hero.grip.normal)*(-.28 if i==0 else .28)
			expect(palm.distance_to(target)<.05,"open palm on the lip at tick %d"%tick)
	expect(contacts==8,"catch on the impact tick and hold through the drop")


func ledges():
	await approach(PORCH)
	var hang := hero.position
	var right := Vector3.UP.cross(hero.grip.normal)
	await hold(KEY_D,22)
	expect(hero.grip.mode==Mode.LEDGE and (hero.position-hang).dot(right)>1.,"scoot to the right")
	await hold(KEY_A,22)
	await ticks(8)
	expect(hero.grip.mode==Mode.LEDGE and hero.position.distance_to(hang)<.25,"scoot back left")
	pad.press(KEY_SPACE)
	await ticks(6)
	expect(hero.grip.mode==Mode.MANTLE and hero.position.y>hang.y,"Space starts a pull-up")
	await ticks(20)
	expect(hero.grip.mode==Mode.FREE and hero.grounded and absf(hero.position.y)<.08,"stand on the porch")
	await approach(BOUGH)
	hang = hero.position
	await hold(KEY_D,18)
	expect(hero.grip.mode==Mode.LEDGE and hero.position.distance_to(hang)>.22,
			"follow the curved rim in both directions")
	await hold(KEY_A,18)
	await ticks(10)
	expect(hero.position.distance_to(hang)<.25,"return along the rounded bough")
	await hold(KEY_W,16)
	await ticks(42)
	expect(hero.grip.mode==Mode.FREE and hero.grounded and hero.position.y> -4.5,"W climbs onto a curved bough")
	await approach(PORCH)
	hang = hero.position
	await hold(KEY_S,18)
	expect(hero.grip.mode==Mode.FREE and hero.position.y<hang.y-.4,"drop clear without immediately regrabbing")
	await approach(PORCH)
	pad.key(KEY_S,true)
	pad.press(KEY_SPACE)
	await ticks(3)
	pad.key(KEY_S,false)
	expect(hero.grip.mode==Mode.FREE and hero.velocity.x>3. and hero.velocity.y>5.,"jump away from the rim")
	await approach(Vector3(5.58,-.9,24.))
	pad.press(KEY_SPACE)
	await ticks(3)
	expect(hero.grip.mode==Mode.LEDGE and hero.grip.blocked,"retain a hold below a rail")
	await hold(KEY_D,54)
	# Ask for a pull while the shimmy still has momentum.
	await hold(KEY_W,1)
	await ticks(44)
	expect(hero.grounded,"shimmy clear before pulling over the rail")
	# The rail spans this part of the porch. A blocked climb must leave the
	# hands on the edge so the player can move sideways to a clear spot.
	await approach(Vector3(5.5,-.6,24.71))
	hang = hero.position
	pad.press(KEY_SPACE)
	await ticks(42)
	expect(hero.grip.mode==Mode.LEDGE and hero.position.distance_to(hang)<.1,"rail blocks the pull-up")


func shimmy_exits():
	for key in [KEY_A,KEY_D]:
		await approach(PORCH)
		var away := hero.grip.normal
		var across := Vector3.UP.cross(away)*(1. if key==KEY_D else -1.)
		pad.key(key,true)
		await ticks(12)
		pad.press(KEY_SPACE)
		await ticks(1)
		pad.key(key,false)
		expect(hero.grip.mode==Mode.FREE and hero.velocity.y>9. and hero.velocity.dot(away)>6.
				and hero.velocity.dot(across)>2. and hero._air_jump,"spring clear and carry a moving shimmy")
		await ticks(24)
		expect(hero.grip.mode==Mode.FREE,"do not magnetize a ledge jump back onto the rim")

		await approach(PORCH)
		pad.key(key,true)
		await ticks(12)
		pad.key(KEY_S,true)
		await ticks(1)
		pad.key(key,false)
		pad.key(KEY_S,false)
		expect(hero.grip.mode==Mode.FREE and hero.velocity.y<.0 and hero.velocity.dot(across)>2.,
				"diagonal down drops in one tick")
		await ticks(5)
		pad.press(KEY_SPACE)
		await ticks(1)
		expect(hero.velocity.dot(away)>6. and hero.velocity.y>9. and hero._air_jump,
				"late jump still pushes from the ledge")
		pad.press(KEY_SPACE)
		await ticks(1)
		expect(not hero._air_jump and hero.velocity.y>11.,"next tap gets a distinct air kick")

	setup_fall(PORCH)
	await ticks(10)
	expect(hero.grip.mode==Mode.LEDGE,"catch before the drop grace expires")
	hero.grip.request_drop()
	await ticks(1)
	expect(hero.grip.mode==Mode.FREE and hero.velocity.y<.0,"latch a short drop on a fresh grip")
	await ticks(10)
	pad.press(KEY_SPACE)
	await ticks(1)
	expect(not hero._air_jump and hero.velocity.y>9.,"ordinary air jump once the hands are out of reach")

	await approach(Vector3(5.58,-.9,24.))
	pad.press(KEY_SPACE)
	await ticks(3)
	expect(hero.grip.blocked,"rail holds on the first pull")
	pad.press(KEY_SPACE)
	await ticks(1)
	expect(hero.grip.mode==Mode.FREE and hero.velocity.y>9.,"a second press under the rail jumps away")


func grip_dash():
	var jumps: Array[int] = []
	var launch := func(kind: int): jumps.append(kind)
	hero.launched.connect(launch)
	for start in ["shimmy","tap back","wall","rest"]:
		await approach(OAK if start=="wall" else PORCH)
		jumps.clear()
		if start=="shimmy":
			pad.key(KEY_D,true)
			await ticks(8)
		elif start=="tap back":
			pad.press(KEY_S)
		pad.press(KEY_SHIFT)
		pad.press(KEY_SPACE)
		await ticks(1)
		if start=="shimmy": pad.key(KEY_D,false)
		expect(hero.grip.mode==Mode.FREE and hero.dash_cooldown>.0 and hero._air_jump,
				"dash leaves the air jump ready from "+start)
		if start=="rest":
			expect(hero.velocity.y<5. and jumps.is_empty(),"dash cancels a resting pull-up")
		else:
			expect(hero.velocity.y>9. and jumps==[hero.Jump.WALL],"jump once with dash from "+start)
	hero.launched.disconnect(launch)


func wall():
	await approach(OAK)
	var start := hero.position
	await hold(KEY_W,24)
	await ticks(8)
	expect(hero.grip.mode==Mode.WALL and hero.position.y>start.y+2.4,"climb up the oak")
	await hold(KEY_S,24)
	await ticks(8)
	expect(hero.grip.mode==Mode.WALL and absf(hero.position.y-start.y)<.35,"climb back down")
	var right := Vector3.UP.cross(hero.grip.normal)
	await hold(KEY_D,32)
	expect(hero.grip.mode==Mode.WALL and (hero.position-start).dot(right)>.45,"move around the trunk")
	var outward := hero.grip.normal
	pad.key(KEY_SPACE,true)
	await ticks(3)
	expect(hero.grip.mode==Mode.FREE and hero.velocity.dot(outward)>4. and hero.velocity.y>6.,"spring from bark")
	await ticks(20)
	expect(hero.air_braking,"hold jump to brake after leaving the trunk")
	pad.key(KEY_SPACE,false)

	# Buffer the spring just before reaching the bark with no air jump left.
	setup_fall(OAK)
	world.camera.start(false)
	world.camera.yaw = PI*.5
	world.camera._look_time = 1.
	hero._air_jump = false
	hero._coyote_time = .0
	pad.key(KEY_W,true)
	await ticks(5)
	expect(hero.grip.mode==Mode.FREE and not hero.is_on_wall(),"buffer before contacting the bark")
	pad.press(KEY_SPACE)
	# Check the spring before steering into the trunk reverses it.
	await ticks(7)
	pad.key(KEY_W,false)
	expect(hero.grip.mode==Mode.FREE and hero.velocity.y>5. and hero.velocity.x>2.,
			"buffered spring takes priority over catching the trunk")


func slow_bumps():
	# Cross both curved faces nearly sideways, hands off the controls.
	setup_fall(Vector3(-12.5,6,-1.6))
	hero.velocity = Vector3(-1,-1,-3)
	await ticks(7)
	expect(hero.grip.mode==Mode.WALL and hero.velocity.is_zero_approx(),"catch a slow brush with the oak")
	var at := Vector3(4.32,-5.4,16)
	for v: Vector3 in [Vector3(-1.1,-1,3.2),Vector3(-2,3,0)]:
		setup_fall(at)
		hero.velocity = v
		await ticks(2)
		expect(hero.grip.mode==Mode.LEDGE,"take the lip on contact from "+str(v))
		await ticks(13)
		expect(hero.grip.mode==Mode.LEDGE,"settle onto the bough from "+str(v))
		await hold(KEY_S,1)
		await ticks(20)
		expect(hero.grip.mode==Mode.FREE and hero.velocity.y<.0,"drop clear of a slow catch")

	setup_fall(at)
	hero.velocity = Vector3(-1.4,-1,8)
	await ticks(2)
	expect(hero.is_on_wall() and hero.grip.mode==Mode.FREE and hero.velocity.z>7.,
			"keep moving through a faster brush with the same bough")
	setup_fall(at)
	world.camera.start(false)
	world.camera.yaw = PI*.5
	world.camera._look_time = 1.
	hero.velocity = Vector3(-3.5,0,0)
	await hold(KEY_S,1)
	expect(hero.is_on_wall() and hero.grip.mode==Mode.FREE,"steering away wins over a slow catch")
	setup_fall(at)
	hero.velocity = Vector3(-2,9,0)
	await ticks(2)
	expect(hero.grip.mode==Mode.FREE and hero.velocity.y>7.,"let a rising jump clear the lip")


func trunk_approach(yaw := PI*.5):
	setup_fall(Vector3(-3,0,-26))
	world.camera.start(false)
	world.camera.yaw = yaw
	world.camera._look_time = 3.
	hero.velocity = Vector3.ZERO
	await ticks(12)


func floor_inputs():
	# Press the same oak with each non-climbing direction. The first
	# impact stops the run, then the low-speed steps keep pressing bark.
	for route in [[KEY_A,.0],[KEY_D,PI],[KEY_S,-PI*.5]]:
		var key: Key = route[0]
		await trunk_approach(route[1])
		var contact := false
		var caught := false
		pad.key(key,true)
		for i in 75:
			await physics_frame
			contact = contact or hero.is_on_wall()
			caught = caught or hero.grip.mode!=Mode.FREE
		pad.key(key,false)
		expect(contact and not caught and hero.grounded,"stay on foot pressing "+OS.get_keycode_string(key)+" into bark")

	# After the radial dead zone these are roughly 21% and 38% forward.
	var stick := InputEventJoypadMotion.new()
	stick.device = 7
	stick.axis = JOY_AXIS_LEFT_Y
	for tilt: float in [.35,.49]:
		await trunk_approach()
		stick.axis_value = -tilt
		root.push_input(stick)
		await ticks(65)
		expect(hero.grip.mode==Mode.WALL and hero.position.y>.3,"climb from a gentle forward tilt at "+str(tilt))
		stick.axis_value = .0
		root.push_input(stick)


func run_up():
	# The same step brushes the trunk with or without a fresh jump.
	for jump in [false,true]:
		setup_fall(Vector3(-4.48,0,-26))
		hero.velocity = Vector3.ZERO
		await ticks(12)
		hero.velocity = Vector3(-4,0,0)
		if jump:
			pad.press(KEY_SPACE)
		await ticks(1)
		expect(hero.is_on_wall(),"touch the trunk on the first stride")
		if jump:
			expect(hero.grip.mode==Mode.FREE and hero.velocity.y>9.,"keep the takeoff beside wood")
		else:
			expect(hero.grip.mode==Mode.WALL and not hero.grounded,"grab a slow bump at deck height")

	await trunk_approach()
	expect(hero.grounded and hero.grip.mode==Mode.FREE,"stand freely on the deck")
	pad.key(KEY_W,true)
	for i in 20:
		await physics_frame
		if hero.is_on_wall():
			break
	expect(hero.grip.mode==Mode.WALL and not hero.grounded,"run straight from deck to trunk")
	await ticks(1)
	expect(hero.velocity.y>5.,"carry the run into the first climbing stride")
	await ticks(16)
	pad.key(KEY_W,false)
	expect(hero.position.y>1.5 and hero.grip.mode==Mode.WALL,"keep climbing without jumping")
	await hold(KEY_S,40)
	expect(hero.grounded and hero.grip.mode==Mode.FREE and hero.position.x> -4.,
			"walk back from the foot of the trunk without catching again")


func swing_contact():
	for delay in [0,4,12]:
		setup_fall(BOUGH)
		var branch := run._ray(hero.chest(),Vector3(7,10.5,20.3))
		hero.launch_hook(branch.position)
		hero.reel(5.)
		hero.velocity = Vector3(-9,-3,0)
		pad.mouse(MOUSE_BUTTON_LEFT,true)
		for frame in 20:
			await physics_frame
			if hero.get_slide_collision_count():
				break
		expect(hero.get_slide_collision_count()>0,"swing makes contact with the rounded bough")
		await ticks(delay)
		expect(hero.hooked and hero.grip.mode==Mode.FREE,"contact leaves a held rope attached")
		pad.mouse(MOUSE_BUTTON_LEFT,false)
		await ticks(16)
		if delay==12:
			expect(hero.grip.mode==Mode.FREE,"no snap back after falling past the bough")
		else:
			expect(hero.grip.mode==Mode.LEDGE,"release on or just after contact catches the rim")
			await ticks(24)
			expect(hero._pull_cooldown==.0,"a hanging climber regains the full grapple")

	# A sideways brush leaves the next sweep parallel to the trunk.
	# After seven more ticks the oak is still close but the catch window has closed.
	for delay in [0,4,7]:
		setup_fall(Vector3(-12.5,6,-1.6))
		var branch := run._ray(hero.chest(),Vector3(-12,18,4))
		hero.launch_hook(branch.position)
		hero.reel(5.)
		hero.velocity = Vector3(-1.1,1.5,-3.2)
		pad.mouse(MOUSE_BUTTON_LEFT,true)
		await impact()
		await ticks(delay)
		expect(hero.hooked and hero.grip.mode==Mode.FREE,"a slow brush leaves the held rope attached")
		pad.mouse(MOUSE_BUTTON_LEFT,false)
		await ticks(1)
		var expected := Mode.FREE if delay==7 else Mode.WALL
		expect(not hero.hooked and hero.grip.mode==expected,"release %d ticks after brushing the oak"%delay)


func setup_spring(at: Vector3, speed: Vector3, live := false):
	setup_fall(at,live)
	world.camera.start(false)
	world.camera.yaw = PI*.5
	world.camera._look_time = 3.
	var branch := run._ray(hero.chest(),Vector3(7,10.5,20.3))
	hero.launch_hook(branch.position)
	hero.reel(5.)
	hero.velocity = speed
	hero._air_jump = false


func impact():
	for frame in 20:
		await physics_frame
		if hero.get_slide_collision_count():
			break
	expect(hero.hooked and hero.get_slide_collision_count()>0,"hit wood while swinging")


func jump_to_bough(aim_for_lip: bool):
	setup_spring(BOUGH,Vector3(-9,-3,0))
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	await impact()
	await ticks(6)
	pad.key(KEY_SPACE,true)
	await ticks(2)
	expect(not hero.hooked and hero.velocity.x>2. and hero.velocity.y>10.,
			"spring clear of wood without needing a double jump")
	if aim_for_lip:
		# Coming back late leaves the feet below the edge. Keep steering
		# into the lip to catch it, pull over and stand on the bough.
		await ticks(68)
		pad.key(KEY_W,true)
		var caught := false
		var climbed := false
		for frame in 75:
			await physics_frame
			caught = caught or hero.grip.mode==Mode.LEDGE
			climbed = climbed or hero.grip.mode==Mode.MANTLE
			if hero.grounded:
				break
		expect(caught and climbed,"jump back to the lip and climb without another button press")
	else:
		await ticks(9)
		pad.key(KEY_W,true)
		await ticks(12)
		pad.key(KEY_W,false)
		# Glide down over the landing ring, then plant on the curved surface.
		await ticks(45)
		pad.key(KEY_SPACE,false)
		await ticks(30)
	pad.key(KEY_W,false)
	pad.key(KEY_SPACE,false)
	expect(not hero.hooked,"the old mouse hold cannot pull the player back into the branch")
	expect(hero.grounded and hero.position.y> -4.6,"steer back to the top of the bough")
	pad.mouse(MOUSE_BUTTON_LEFT,false)


# Keep aiming into the same lip during the jump. Air acceleration should
# bring the player back after clearing the edge, without pinning them to it.
func spring_with_forward():
	for rising in [false,true]:
		setup_spring(BOUGH-Vector3.UP*(2.25 if rising else 1.5),Vector3(-10,8 if rising else -3,0))
		pad.mouse(MOUSE_BUTTON_LEFT,true)
		pad.key(KEY_W,true)
		await impact()
		expect((hero.velocity.y>.0)==rising,"swing into the side of a low bough")
		await ticks(3)
		pad.key(KEY_SPACE,true)
		await ticks(2)
		expect(not hero.hooked and hero.velocity.x>2. and hero.velocity.y>10.,
				"get clear while steering toward the wood")
		var hits := 0
		for frame in 16:
			await physics_frame
			hits += hero.get_slide_collision_count()
		expect(hits==0 and hero.velocity.x<.0,"turn back above the lip without repeated collisions")
		pad.key(KEY_W,false)
		pad.key(KEY_SPACE,false)
		pad.mouse(MOUSE_BUTTON_LEFT,false)


func branch_seam():
	await approach(OAK)
	pad.key(KEY_W,true)
	await ticks(36)
	pad.key(KEY_D,true)
	await ticks(3)
	pad.key(KEY_W,false)
	await ticks(20)
	pad.key(KEY_D,false)
	await ticks(5)
	expect(hero.grip.mode==Mode.WALL and hero.position.y>10.5,"round the high seam on the middle oak")
	await hold(KEY_S,1)
	expect(hero.grounded and hero.grip.mode==Mode.FREE,"step onto the branch instead of vibrating in the seam")


# Enter from outside the yellow porch, catch the rear support and reel
# clear. The old diagonal brace pinned the player below the boards while
# the velocity display still showed full winch speed.
func porch_escape():
	setup_fall(Vector3(-3.718475,-2.605141,29.4077))
	hero.velocity = Vector3(4.334986,2.50915,-14.93324)
	hero._coyote_time = .0
	var prior := hero.global_transform
	var step := hero.velocity.normalized()*7.5
	prior.origin -= step
	expect(not hero.test_move(prior,step),"clear entry from behind the porch")
	await ticks(28)
	expect(hero.grip.mode==Mode.WALL and hero.position.y< -2.3,"catch bark under the rear boards")
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	var anchored := true
	var previous := hero.position
	var longest := .0
	var reached := false
	for i in 96:
		await ticks(1)
		anchored = anchored and hero.hooked and not hero.dead
		longest = maxf(longest,previous.distance_to(hero.position))
		previous = hero.position
		reached = reached or hero.position.y>.5
	pad.key(KEY_ALT,false)
	expect(anchored and reached and longest<=hero.SPEED_LIMIT/60.+.01,"reel out without a warp or a respawn")


func overhang():
	setup_fall(Vector3(-11,-5,-.5))
	hero.velocity = Vector3(-9,-4,0)
	await ticks(22)
	await hold(KEY_W,170)
	var high := hero.position
	expect(hero.grip.mode==Mode.WALL and high.y> -3.,"climb to the underside of a limb")
	await hold(KEY_S,40)
	expect(hero.grip.mode==Mode.WALL and hero.position.y<high.y-1.,"back down from an overhang")
	setup_fall(Vector3(-3,5,-26))
	hero.velocity = Vector3(-9,-4,0)
	await ticks(22)
	expect(hero.grip.mode==Mode.WALL,"catch the blue-side trunk above the deck")
	pad.key(KEY_S,true)
	for i in 92:
		await ticks(1)
		if hero.grounded:
			break
	pad.key(KEY_S,false)
	expect(hero.grip.mode==Mode.FREE and hero.grounded,"step onto the deck at the foot of the trunk")


func exits():
	for start in [OAK,PORCH]:
		await approach(start)
		pad.key(KEY_ALT,true)
		pad.press(KEY_F)
		await ticks(10)
		expect(hero.grip.mode==Mode.FREE and hero.hooked,"swing away from "+str(start))
		pad.key(KEY_ALT,false)
	await approach(OAK)
	pad.press(KEY_R)
	await ticks(2)
	expect(hero.dead and hero.grip.mode==Mode.FREE,"release on a knockout")
	await ticks(115)
	expect(not hero.dead and hero.grip.mode==Mode.FREE and hero.grounded,"respawn detached")


# Keep holding jump after spending the second takeoff. A catch pauses
# that glide and a fresh press can spring from the surface.
func brake_through_grip():
	setup_fall(Vector3(6.5,-.08,22.7))
	hero._coyote_time = .0
	hero._air_jump = false
	pad.key(KEY_SPACE,true)
	await ticks(41)
	expect(hero.grip.mode==Mode.LEDGE and not hero.air_braking,"catch pauses a held brake")
	await hold(KEY_S,6)
	await ticks(40)
	expect(hero.air_braking and absf(hero.velocity.y+5.)<.01,"continue a held glide after dropping")
	pad.key(KEY_SPACE,false)
	setup_fall(OAK)
	hero._coyote_time = .0
	hero._air_jump = false
	pad.key(KEY_SPACE,true)
	await ticks(41)
	pad.key(KEY_SPACE,false)
	pad.key(KEY_SPACE,true)
	await ticks(7)
	expect(not hero.air_braking and hero.velocity.y>7. and hero.grip.mode==Mode.FREE,
			"same-tick repress starts a fresh wall jump before braking")
	pad.key(KEY_SPACE,false)


# A turn at the split in the west oak moves one ray onto a different
# face. Vary the speed so both the free hand and loaded foot cross it.
func fork_turn():
	var rig := world.rigs[0]
	# Speed, turn direction and ticks for turning, releasing W and ending the turn.
	for route in [[1.5,KEY_D,63,66,86],[1.75,KEY_D,63,66,86],[2.25,KEY_D,50,53,73],
			[2.25,KEY_D,58,61,81],[2.25,KEY_D,63,66,86],[3.75,KEY_D,63,66,86],
			[3.5,KEY_A,52,52,78],[3.75,KEY_A,54,66,81],[4.,KEY_A,54,66,81]]:
		var speed: float = route[0]
		var side: Key = route[1]
		var start: int = route[2]
		var release: int = route[3]
		var stop: int = route[4]
		var brake := stop+30
		hero.tuning.climb_speed = speed
		setup_fall(OAK)
		var last := {}
		for tick in brake+3:
			if tick==27: pad.key(KEY_W,true)
			if tick==start: pad.key(side,true)
			if tick==release: pad.key(KEY_W,false)
			if tick==stop: pad.key(side,false)
			if tick==stop+5: pad.key(KEY_S,true)
			if tick==brake: pad.key(KEY_S,false)
			await physics_frame
			if tick==60:
				expect(hero.grip.mode==Mode.WALL,"reach the fork at %.2fx"%speed)
			if tick<33 or hero.grip.mode!=Mode.WALL:
				last.clear()
				continue
			for key: StringName in [&"HandR",&"HandL",&"BootR",&"BootL",&"ElbowR",&"ElbowL",&"KneeR",&"KneeL"]:
				var pose := rig._frames[rig._bones[key]]
				if key in [&"ElbowR",&"KneeR"] and tick>=66:
					var point := rig.to_global(pose.origin)
					var hit := run._ray(point+rig.global_basis.z*.6,point)
					expect(hit.is_empty(),"%s inside bough at %.2fx turn %d tick %d"%[key,speed,start,tick])
				if key in last:
					var prior: Transform3D = last[key]
					var rot := prior.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())
					expect(prior.origin.distance_to(pose.origin)<.35 and rot<PI/3.,
							"%s through fork at %.2fx +%d"%[key,speed,tick])
				last[key] = pose


func speed_range():
	for speed: float in [1.,4.]:
		hero.tuning.climb_speed = speed
		await approach(OAK)
		var start := hero.position
		await hold(KEY_W,18)
		expect(hero.grip.mode==Mode.WALL and absf(hero.position.y-start.y-.71*speed)<.15,
				"scale the vertical climb at %.1fx speed"%speed)
		await approach(PORCH)
		start = hero.position
		await hold(KEY_D,12)
		expect(hero.grip.mode==Mode.LEDGE and absf(hero.position.distance_to(start)-.29*speed)<.10,
				"scale the shimmy at %.1fx speed"%speed)
		await hold(KEY_W,1)
		await ticks(21)
		expect(hero.grounded==(speed>1.),"scale pull-up time at %.1fx speed"%speed)
		await ticks(20)
		expect(hero.grounded and hero.grip.mode==Mode.FREE,"clear the lip at %.1fx speed"%speed)


func setup_world():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	pad = Playback.new(root,world)
	run.bot_random.seed = 17
	await ticks(10)


func play():
	await setup_world()
	await takeoff_and_contact()
	await lip_catch()
	await ledges()
	await shimmy_exits()
	await grip_dash()
	await wall()
	await slow_bumps()
	await floor_inputs()
	await run_up()
	await swing_contact()
	await jump_to_bough(false)
	await jump_to_bough(true)
	await spring_with_forward()
	await branch_seam()
	await porch_escape()
	await overhang()
	await exits()
	await brake_through_grip()
	await fork_turn()
	await speed_range()
	print("Climbing  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
