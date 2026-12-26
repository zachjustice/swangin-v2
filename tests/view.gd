extends SceneTree
## Continuous camera and rope checks at 60 Hz using the live Three Oaks collision mesh.

const Canopy := preload("res://scripts/canopy.gd")
const Controls := preload("res://scripts/playback.gd")
const DT := 1./60.
var world: Canopy
var run: Canopy.Duel
var lens: Canopy.Chase
var pad: Controls
var failures := 0


class Sweep:
	var closest := INF
	var shift := .0
	var turn := .0
	var lost := 0
	var blocked := 0
	var last := Transform3D.IDENTITY

	func sample(camera: Canopy.Chase):
		var duel := camera.session
		var at := duel.player.chest()
		var now := camera.transform
		if last!=Transform3D.IDENTITY:
			shift = maxf(shift,last.origin.distance_to(now.origin))
			turn = maxf(turn,rad_to_deg(last.basis.get_rotation_quaternion().angle_to(camera.quaternion)))
		last = now
		closest = minf(closest,camera.distance)
		if not camera.hero_visible or not camera.is_position_in_frustum(at):
			lost += 1
		if duel._view_ray(now.origin,at) and duel._view_ray(now.origin,at+Vector3.UP*.65):
			blocked += 1


func _initialize():
	inspect.call_deferred()


func expect(ok: bool, note: String):
	if not ok:
		failures += 1
		push_error("Camera check failed: "+note)


func check_pass(label: String,sweep: Sweep,arm: float,shift: float,turn: float):
	var log := "%s  closest %.2f m  eye step %.2f m  turn %.2f°  hidden %d  blocked %d"%[
			label,sweep.closest,sweep.shift,sweep.turn,sweep.lost,sweep.blocked]
	print(log)
	expect(sweep.closest>arm and sweep.lost==0 and sweep.blocked==0,"clear shoulder view on "+label)
	expect(sweep.shift<shift and sweep.turn<turn,"no camera cuts on "+label)


func ready():
	world.start(false)
	for brain in run._brains:
		brain.wait = 100.


func opening():
	ready()
	for tick in 40:
		await process_frame
	var p := run.player
	var size := root.get_visible_rect().size
	var grip := lens.unproject_position(run.aim_point)
	expect(run.can_grapple and run.aiming_grip>=0,"first assisted cast catches bark")
	expect(grip.y>90. and grip.y<size.y*.45 and absf(grip.x-size.x*.5)<size.x*.18,
			"first grip clears scoreboard and body "+str(grip))
	expect(lens.is_position_in_frustum(p.position) and lens.is_position_in_frustum(p.chest()+Vector3.UP),
			"head and feet framed at launch")
	var sweep := Sweep.new()
	var line := world.lines[0]
	var first := run.aim_point
	for frame in 212:
		match frame:
			0:
				pad.key(KEY_ALT,true)
				pad.key(KEY_W,true)
			80: pad.key(KEY_W,false)
			82: pad.key(KEY_W,true)
			145: pad.key(KEY_ALT,false)
			149: pad.key(KEY_W,false)
		await process_frame
		sweep.sample(lens)
		match frame:
			3: expect(p.hooked and p.anchor.distance_to(first)<.9 and line.spark.visible,
					"visible bark marker matches first cast")
			40: expect(not line.spark.visible and line.rope.visible,"one glint per launch")
			84: expect(p.hooked and p.anchor.distance_to(first)>4. and line.spark.visible,
					"directional transfer shows the new line without a release")
			115:
				var tip := line.rope.transform*(Vector3.UP*.5)
				expect(tip.distance_to(p.anchor)<.01,"rope reaches the new branch")
			150: expect(not p.hooked and not line.rope.visible,"release clears the line")
	check_pass("Porch transfer",sweep,3.2,.88,3.5)
	expect(not p.dead and p.position.z< -13.,"follow player through both gaps")


func railing():
	ready()
	var p := run.player
	var west: Vector3 = Canopy.Grove.STATIONS[0]
	p.spawn(west+Vector3(2.93,.023,.71))
	lens._dolly = .0
	lens._focus = p.position
	lens._look_time = 5.
	lens.yaw = 2.57
	lens.pitch = -.17
	for tick in 16:
		await process_frame
	expect(p.grounded and not run._ray(p.chest(),p.chest()+Vector3.RIGHT*1.65).is_empty(),
			"guard rail catches the climber")
	var sweep := Sweep.new()
	for tick in 90:
		lens.yaw = lerpf(2.57,.238,float(tick)/89.)
		lens.pitch = lerpf(-.17,.106,float(tick)/89.)
		await process_frame
		sweep.sample(lens)
	check_pass("Rail orbit",sweep,2.85,.86,5.)


# At the back of the blue porch a clear view of the player used to pin the
# reticle to the same side of the oak through most of a manual turn.
func manual_orbit():
	ready()
	var p := run.player
	p.spawn(Vector3(-3.5,.024,-26.))
	lens._focus = p.position
	lens._dolly = .0
	lens.yaw = .0
	lens.pitch = -.32
	for tick in 32:
		await process_frame
	expect(p.grounded,"turn from solid footing on the blue porch")
	var sweep := Sweep.new()
	var error := .0
	var heading := .0
	var tilt := lens.pitch
	for tick in 180:
		var delta := Vector2(deg_to_rad(2.),.003*sin(tick*.1))
		pad.move(delta/(Canopy.Controller.RADIANS_PER_PIXEL*lens.sensitivity))
		heading -= delta.x
		tilt -= delta.y
		await process_frame
		sweep.sample(lens)
		error = maxf(error,absf(angle_difference(heading,lens.rotation.y)))
		error = maxf(error,absf(tilt-lens.rotation.x))
	print("Manual orbit  maximum aim error %.3f°  closest %.2f m  eye step %.2f m"%[
			rad_to_deg(error),sweep.closest,sweep.shift])
	expect(error<.001,"the reticle follows mouse yaw and pitch next to wood")
	expect(sweep.blocked==0 and sweep.lost==0 and sweep.closest<3.,"move in when wood blocks the shoulder")
	expect(sweep.shift<.9,"anticipate the trunk without a sudden zoom")
	for tick in 30:
		await process_frame
	expect(lens.distance>4.6 and lens.hero_visible,"return to third person in clear space")
	# Check a faster reversal in Free Look while tracking a visible opponent.
	# The reticle should follow the mouse even when the boom has to shorten.
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	for tick in 12:
		await process_frame
	expect(run.lock_index>0 and lens._tracking>.9,"track across the porch")
	pad.key(KEY_CTRL,true)
	var facing := p.rotation.y
	heading = lens.yaw
	var worst := .0
	for step: float in [5.,-5.]:
		for tick in 30:
			pad.move(Vector2(deg_to_rad(step)/Canopy.Controller.RADIANS_PER_PIXEL,.0))
			heading -= deg_to_rad(step)
			await process_frame
			worst = maxf(worst,absf(angle_difference(heading,lens.rotation.y)))
			expect(absf(angle_difference(facing,p.rotation.y))<.001,"glancing preserves facing")
	print(lens.VIEW_NAMES[lens.swing_view]," 150° reversal error %.3f°"%rad_to_deg(worst))
	expect(worst<.001 and run.free_look and lens._tracking==.0,"manual glance overrides tracking")
	pad.key(KEY_CTRL,false)
	pad.mouse(MOUSE_BUTTON_RIGHT,false)


func post():
	var site := world.arena.outposts
	var bell := site.poles[0]
	var a := bell.position+Vector3.UP+bell.basis.z*1.75
	var b := bell.position+Vector3.UP-bell.basis.z*1.75
	site.track_player(a,b)
	expect(site.faded_post==bell and site.pole_fade>.99,"fade foreground bell")
	expect(run._ray(a,b).get("collider")==bell and run._view_ray(a,b).is_empty(),
			"hidden bell still catches a grapple")
	site.track_player(a+bell.basis.x*4.,b+bell.basis.x*4.)
	expect(site.faded_post==bell,"hold fade through interpolation")
	site.track_player(a+bell.basis.x*4.,b+bell.basis.x*4.)
	expect(site.faded_post==null and site.pole_fade==.0,"bell returns after passing")


# Hold the capsule in open air so the lens sees the same speed and clearance
# on a left turn, a right turn and a straight run.
func swing_framing():
	ready()
	run.set_physics_process(false)
	var p := run.player as Canopy.Duel.Climber
	var previous_pan := lens.auto_pan
	lens.auto_pan = false
	p.spawn(Vector3(60,24,0))
	p.hooked = true
	p.rope_length = 12.
	p.anchor = p.chest()+Vector3.UP*p.rope_length
	lens._dolly = .0
	lens._focus = p.position
	lens.yaw = .0
	lens.pitch = .0
	p.velocity = Vector3.FORWARD*5.
	for tick in 60:
		await process_frame
	var slow := lens.fov
	p.velocity = Vector3.FORWARD*19.
	var fov_step := .0
	for tick in 90:
		var prev := lens.fov
		await process_frame
		fov_step = maxf(fov_step,absf(lens.fov-prev))
	var wide := lens.fov
	var center := (lens.position-p.chest()).dot(lens.basis.x)
	var room := (lens.position-p.chest()).dot(lens.basis.z)
	print("Swing lens  slow %.1f°  fast %.1f°  distance %.2f m  max change %.2f°"%[
			slow,wide,room,fov_step])
	expect(wide>slow+8. and wide<74. and room>5.,"widen the view on a fast, long swing")
	expect(fov_step<.75,"ease into the wider view")
	var yaw := lens.yaw
	var previous := center
	var slide := .0
	var left := .0
	for rate: float in [.65,2.9,-2.9,.0]:
		for tick in 24:
			pad.move(Vector2(-rate*DT/Canopy.Controller.RADIANS_PER_PIXEL,.0))
			yaw += rate*DT
			p.velocity = Vector3.FORWARD.rotated(Vector3.UP,yaw)*19.
			await process_frame
			var side := (lens.position-p.chest()).dot(lens.basis.x)
			slide = maxf(slide,absf(side-previous))
			previous = side
		expect(absf(angle_difference(yaw,lens.rotation.y))<.001,"framing cannot steer the reticle")
		if rate==.65:
			left = previous
			expect(left<center-.05,"ease toward a gentle turn")
		elif rate>1.:
			expect(previous<left-.6 and previous<.0,"more space on the left through a hard left")
		elif rate<.0:
			expect(previous>center+.6,"leave space on the right through a reversal")
		else:
			expect(absf(previous-center)<.12,"settle to the shoulder on straightening")
	expect(slide<.48,"ease across a reversal without a camera cut")
	p._steer = -lens.basis.x
	p.rotation.y = lens.yaw
	for tick in 24:
		await process_frame
	expect((lens.position-p.chest()).dot(lens.basis.x)<center-.6,"movement keys also lead the turn")
	pad.key(KEY_CTRL,true)
	for tick in 30:
		pad.move(Vector2(15.,.0))
		await process_frame
	expect(absf((lens.position-p.chest()).dot(lens.basis.x)-center)<.1,"no turn bias during free look")
	pad.key(KEY_CTRL,false)
	p.hooked = false
	for tick in 65:
		await process_frame
	expect(lens.fov<wide-3.,"ease out of swing zoom after release at the same speed")
	lens.auto_pan = previous_pan
	run.set_physics_process(true)


# Aim back over the boards on the way down. A rescue cast from the lip
# used to inherit the near-vertical arm of the eye-level fallback.
func porch_rescue():
	ready()
	for tick in 40:
		await process_frame
	var p := run.player as Canopy.Duel.Climber
	p.spawn(Vector3(.72,-.03,-20.18))
	p.velocity = Vector3(.0,-3.5,-1.)
	lens.start(false)
	lens._dolly = .0
	lens.yaw = -2.78
	lens.pitch = .08
	pad.move(Vector2.RIGHT)
	var heading := lens.control_heading()
	var sweep := Sweep.new()
	for tick in 30:
		if tick==16:
			expect(p.grip.mode==Canopy.Duel.Climber.SurfaceGrip.Mode.LEDGE,"catch the porch before casting")
			pad.key(KEY_ALT,true)
			pad.press(KEY_F)
		await process_frame
		sweep.sample(lens)
		if tick<16:
			expect(absf(lens.rotation.x-.08)<.001 and absf(angle_difference(lens.rotation.y,heading))<.001,
					"preserve manual aim falling past the porch")
	pad.key(KEY_ALT,false)
	expect(p.hooked and p.position.y>.0,"rescue from hanging below the porch")
	check_pass("Porch rescue",sweep,2.36,1.1,6.)


# On a descent past the lip, the boom padding can catch timber while
# the eye and near plane still have room to interpolate.
func ledge_clearance():
	var eye := Vector3(10.01,5.27,9.23)
	var step := Vector3(.13,-.23,.64)
	expect(lens._sweep(eye,step)<1. and not lens._crosses_timber(eye,step),
			"keep interpolating when only the boom padding touches the lip")
	expect(lens._crosses_timber(eye+Vector3.DOWN*.19,step),"guard the near plane against a closer graze")


# A straight drop past the porch can leave both views clear while the
# interpolated eye crosses the boards between physics ticks.
func porch_drop(z: float, speed: float) -> Sweep:
	ready()
	run.set_physics_process(false)
	var p := run.player
	p.spawn(Vector3(0,4,z))
	run.nearest_pad = 0 if z>.0 else 1
	p.velocity = Vector3.DOWN*speed
	lens.start(false)
	lens._dolly = .0
	lens.yaw = .0 if z>.0 else -PI
	lens.pitch = .08
	pad.move(Vector2.RIGHT)
	var heading := lens.control_heading()
	var sweep := Sweep.new()
	for tick in ceili(8.5/(speed*DT)):
		p.position += p.velocity*DT
		await process_frame
		if tick>0:
			var old := sweep.last.origin
			expect(lens._sweep(old,lens.position-old)==1.,"interpolation clears the porch on a fast drop")
		sweep.sample(lens)
		expect(absf(lens.rotation.x-.08)<.001 and absf(angle_difference(lens.rotation.y,heading))<.001,
				"keep manual aim on a fast drop")
	expect(sweep.shift<1.1 and sweep.lost<=5 and lens.distance>4.,"ease past the porch and return to chase")
	run.set_physics_process(true)
	return sweep


# Holding the brake brings the boom past the porch below the usual forecast speed.
func braked_drop():
	ready()
	var p := run.player as Canopy.Duel.Climber
	p.spawn(Vector3(0,4,-18.5))
	p.velocity = Vector3.DOWN*p.tuning.brake_fall
	lens.start(false)
	lens._dolly = .0
	lens.yaw = -PI
	lens.pitch = -.12
	pad.move(Vector2.RIGHT)
	pad.key(KEY_V,true)
	var sweep := Sweep.new()
	for tick in 90:
		await process_frame
		if tick>0:
			var old := sweep.last.origin
			expect(lens._sweep(old,lens.position-old)==1.,"clear the boards while braking")
		sweep.sample(lens)
	pad.key(KEY_V,false)
	expect(p.air_braking and p.position.y< -3. and lens.distance>4.,"brake past the porch and return to chase")
	check_pass("Braked porch drop",sweep,2.,1.,.1)


# Holding jump also brakes the descent, but the starting deck catches the feet.
func held_jump():
	ready()
	var p := run.player as Canopy.Duel.Climber
	pad.move(Vector2.RIGHT)
	for tick in 40:
		await process_frame
	var braked := false
	var arms: Array[float] = [lens.distance]
	var pull := .0
	pad.key(KEY_SPACE,true)
	for tick in 90:
		await process_frame
		braked = braked or (p.air_braking and p.velocity.y<.0)
		if arms.size()>=6:
			pull = maxf(pull,arms[-6]-lens.distance)
		arms.append(lens.distance)
	pad.key(KEY_SPACE,false)
	expect(braked and p.grounded,"brake and land on the starting deck")
	expect(pull<=2.,"held jump pulls the camera in %.2f m over six ticks"%pull)


# Reel up from the tip and base of the low limb looking back towards the grove.
# The boom has to round the porch before the runner reaches the deck.
func climb():
	for start in [Vector3(.4,-3.,-20.4),Vector3(.0,-3.9,-16.)]:
		ready()
		var p := run.player
		p.spawn(start)
		run.nearest_pad = run._nearest(start)
		lens.recenter()
		for tick in 62:
			await process_frame
		expect(p.grounded and run.low_grip>.0,"stand on the rescue limb")
		var sweep := Sweep.new()
		pad.key(KEY_ALT,true)
		pad.key(KEY_F,true)
		for tick in 88:
			if tick==55:
				pad.key(KEY_ALT,false)
				pad.key(KEY_F,false)
			await process_frame
			sweep.sample(lens)
		check_pass("Porch ascent "+str(start),sweep,2.85,1.1,6.5)
		expect(p.position.y> -1.,"recover to porch height")


# Jump six ticks after the line takes the climber into the low bough.
# A late correction lets them glide past the side shoots and under the rim.
func glide(delay: int, span: int, degrees: float, frames: int, live := false, speed := 10.) -> Sweep:
	if live:
		run.bot_random.seed = 16
		world.start(false)
		for f in 62:
			await process_frame
	else:
		ready()
		run.actors[2].spawn(Canopy.Grove.STATIONS[5])
	var p := run.player as Canopy.Duel.Climber
	p.spawn(Vector3(5.45,-6.2,16.))
	lens.start(false)
	lens.yaw = PI*.5+deg_to_rad(degrees)
	lens._look_time = 3.
	p.launch_hook(run._ray(p.chest(),Vector3(7,10.5,20.3)).position)
	p.reel(5.)
	p.velocity = Vector3(-speed,-3,0)
	p._air_jump = false
	if live:
		p.protection = .0
	pad.mouse(MOUSE_BUTTON_LEFT,true)
	for t in 20:
		await process_frame
		if p.get_slide_collision_count():
			break
	expect(p.hooked and p.get_slide_collision_count()>0,"swing against the bough")
	var sweep := Sweep.new()
	for t in range(-6,frames):
		if t==0:
			pad.key(KEY_SPACE,true)
		if t==delay or t==delay+span:
			pad.key(KEY_W,t==delay)
		await process_frame
		if t>=0:
			sweep.sample(lens)
	return sweep


func bough_drop(delay: int, span: int, degrees := .0, speed := 10.):
	var sweep := await glide(delay,span,degrees,120,false,speed)
	var p := run.player
	pad.key(KEY_SPACE,false)
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	expect(not p.hooked and not p.dead and p.position.y< -6.,"glide below the low branch")
	check_pass("Bough drop %.0f° +%d for %d"%[degrees,delay,span],sweep,2.4,1.,6.)
	# On the long glide the boom is free before the reticle has caught up.
	# A new turn should always start from the current frame.
	for turn: float in [.075,-.075]:
		var yaw := lens.rotation.y-turn
		pad.move(Vector2(turn/Canopy.Controller.RADIANS_PER_PIXEL,.0))
		await process_frame
		expect(absf(angle_difference(yaw,lens.rotation.y))<.001,"take over from the visible heading")


# The reticle follows a one-pixel nudge immediately. Both the nudge and
# a fresh cast should let the boom finish easing out of the detour.
func take_over(delay: int, span: int, tick: int, key := KEY_NONE, turning := false):
	var sweep := await glide(delay,span,.0,tick)
	if turning:
		for f in 2:
			pad.move(Vector2.RIGHT)
			await process_frame
			sweep.sample(lens)
	var yaw := lens.rotation.y-Canopy.Controller.RADIANS_PER_PIXEL
	if key==KEY_NONE or turning:
		pad.move(Vector2.RIGHT)
	if key!=KEY_NONE:
		pad.mouse(MOUSE_BUTTON_LEFT,false)
		pad.key(KEY_ALT,true)
		pad.press(key)
	var size := root.get_visible_rect().size
	var before := lens.unproject_position(run.player.chest())/size
	for f in 16:
		await process_frame
		sweep.sample(lens)
		if f==0:
			expect(run.player.hooked==(key!=KEY_NONE),"recast during the turn")
			if key==KEY_NONE or turning:
				expect(absf(angle_difference(yaw,lens.rotation.y))<.0001,"one pixel of immediate yaw")
		var at := lens.unproject_position(run.player.chest())/size
		expect(at.distance_to(before)<.18,"no jump across the screen")
		before = at
	pad.key(KEY_ALT,false)
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	pad.key(KEY_SPACE,false)
	var action := "mouse" if key==KEY_NONE else OS.get_keycode_string(key)
	check_pass("Takeover %dx%d +%d %s"%[delay,span,tick,action],sweep,2.4,1.1,6.)


# A small nudge during the glide can push the climber below the frame
# several ticks later if the camera keeps climbing above the branch.
func drifting_turn(delay: int, span: int, tick: int, speed := 10.):
	var sweep := await glide(delay,span,.0,tick,true,speed)
	var yaw := lens.rotation.y-Canopy.Controller.RADIANS_PER_PIXEL
	pad.move(Vector2.RIGHT)
	for f in 36:
		await process_frame
		sweep.sample(lens)
		if f==0:
			expect(absf(angle_difference(yaw,lens.rotation.y))<.0001,"one pixel of immediate yaw")
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	pad.key(KEY_SPACE,false)
	check_pass("Gliding nudge +%d"%tick,sweep,1.4,1.1,6.)


# Reverse the camera through a fresh catch. The chest alone can be on
# screen even when the top edge has cropped the face and the rope hand.
func turning_catch(tick: int, direction := 1., let_go := false):
	var sweep := await glide(2,23,.0,tick-2,true)
	pad.mouse(MOUSE_BUTTON_LEFT,false)
	var rig := world.rigs[0]
	var hand := rig.skeleton.find_bone(&"HandR")
	var clipped := 0
	var pixels := direction*(23. if let_go else .075/Canopy.Controller.RADIANS_PER_PIXEL)
	for f in range(-2,32):
		if f>=0 and f<14:
			pad.move(Vector2(pixels if f<7 else -pixels,.0))
		if f==2:
			pad.key(KEY_ALT,true)
			pad.press(KEY_E)
		if let_go and f==6:
			pad.key(KEY_ALT,false)
		await process_frame
		sweep.sample(lens)
		if let_go and f>=6:
			expect(not run.player.hooked,"release just before reversing")
		elif f>=2:
			expect(run.player.hooked,"hold through the turn")
			var wrist := rig.get_global_transform_interpolated()*rig.skeleton.get_bone_global_pose(hand)
			if (not lens.is_position_in_frustum(rig.interpolated_face())
					or not lens.is_position_in_frustum(wrist*Canopy.Explorer.PALM)):
				clipped += 1
	pad.key(KEY_ALT,false)
	pad.key(KEY_SPACE,false)
	var label := "Turning catch +%d %s"%[tick,"left" if direction<.0 else "right"]
	if let_go:
		label += " early release"
	expect(clipped==0,"keep the face and rope hand on screen during %s (%d clipped)"%[label,clipped])
	check_pass(label,sweep,1.4,1.1,6.)


# Paths where the camera previously caught a narrow bough or a porch lip
# between predicted poses. Cast from a standstill and switch on the upswing.
func side_pass(station: int,key: Key):
	ready()
	var p := run.player
	p.spawn(Canopy.Grove.STATIONS[station])
	run.nearest_pad = station
	lens.recenter()
	for tick in 35:
		await process_frame
	var sweep := Sweep.new()
	sweep.sample(lens)
	for tick in 131:
		match tick:
			0:
				pad.key(KEY_ALT,true)
				pad.key(key,true)
			66: pad.key(key,false)
			71: pad.key(KEY_W,true)
			114: pad.key(KEY_W,false)
			117: pad.key(KEY_ALT,false)
		await process_frame
		sweep.sample(lens)
		if tick==5:
			expect(p.hooked,"side cast on station "+str(station))
		if tick==76:
			expect(run.quick_key==KEY_W and p.hooked,"side transfer on station "+str(station))
	check_pass("Side pass %d %s"%[station,OS.get_keycode_string(key)],sweep,2.85,1.,6.5)


# A low swing moves beneath the center while looking down over the player's shoulder.
# Drive the actual lens directly to separate framing from shoves and aim selection.
func under_fork():
	ready()
	var p := run.player
	run.nearest_pad = 2
	run.set_physics_process(false)
	p.position = Vector3(.0,-3.22,9.)
	p.grounded = false
	p.hooked = true
	p.anchor = Vector3(.0,.36,.0)
	lens._dolly = .0
	lens._focus = p.position
	lens._look_time = 5.
	lens.yaw = .0
	lens.pitch = -.41
	var sweep := Sweep.new()
	var diverted := false
	for tick in range(-20,74):
		p.velocity = Vector3.FORWARD*15. if tick>=0 else Vector3.ZERO
		p.position += p.velocity*DT
		p.rope_length = p.chest().distance_to(p.anchor)
		p.hooked = tick<52
		await process_frame
		if tick>=0:
			sweep.sample(lens)
			diverted = diverted or absf(lens._offset.y)>.08
	expect(diverted,"lower the camera to clear the fork")
	check_pass("Low pass",sweep,2.34,1.15,6.)
	lens.recenter()
	expect(lens._arc==Vector3.ZERO and lens._offset==Vector2.ZERO and lens._dip==.0,
			"recenter clears branch detours")


func inspect():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	pad = Controls.new(root,world)
	run = world.session
	lens = world.camera
	await opening()
	await railing()
	for view in 3:
		world._select_view(view)
		await manual_orbit()
	world._select_view(Canopy.Chase.SwingView.STEADY)
	post()
	await swing_framing()
	await porch_rescue()
	await porch_drop(19.9,16.)
	# Farther from the lip, there is room to keep the full climber in view.
	var open_drop := await porch_drop(-16.5,24.)
	check_pass("Open porch drop",open_drop,3.,1.,.1)
	await braked_drop()
	await held_jump()
	await climb()
	await bough_drop(1,25)
	await bough_drop(1,27,-5.)
	await bough_drop(1,23,5.)
	await bough_drop(3,27)
	await bough_drop(5,24)
	await bough_drop(4,17,.0,11.)
	await take_over(2,23,66)
	await take_over(2,23,70)
	await take_over(2,23,70,KEY_F,true)
	await take_over(2,23,105)
	await take_over(2,23,105,KEY_E)
	await take_over(2,23,105,KEY_F)
	await take_over(3,27,102,KEY_F)
	await take_over(5,24,105,KEY_F)
	var previous := root.size
	root.size = Vector2i(1280,720)
	ledge_clearance()
	await drifting_turn(1,25,50)
	await drifting_turn(4,17,87,11.)
	await turning_catch(70)
	await turning_catch(75)
	root.size = Vector2i(1440,900)
	await turning_catch(70,-1.)
	await turning_catch(71,-1.)
	world._select_view(Canopy.Chase.SwingView.BANKED)
	await turning_catch(71,-1.,true)
	world._select_view(Canopy.Chase.SwingView.STEADY)
	root.size = Vector2i(1024,768)
	await turning_catch(72,-1.)
	root.size = previous
	await side_pass(2,KEY_E)
	await side_pass(5,KEY_S)
	await side_pass(1,KEY_E)
	await side_pass(1,KEY_D)
	await under_fork()
	if not failures:
		print("Three Oaks camera passed")
	world.shutdown(int(failures>0))
