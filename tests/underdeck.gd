extends SceneTree
## Sweep in through open air, then hold a real recovery cast through the slide.
## --samples=2500 tries 10,000 approaches. Each side has its own stable sequence.

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const Landing := preload("res://scripts/forest_landing.gd")
const DT := 1./60.
const BLUE_START := Vector3(-.721652,-4.637436,-30.5866)
const BLUE_VELOCITY := Vector3(11.64664,.243755,16.28222)
const YELLOW_START := Vector3(2.995693,-3.096877,30.7545)
const YELLOW_VELOCITY := Vector3(-11.91599,5.891468,-16.11415)
var world: Canopy
var run: Canopy.Duel
var hero: Canopy.Duel.Climber
var pad: Playback
var rng := RandomNumberGenerator.new()
var pockets := 0
var entries := 0
var casts := 0
var failures := 0


class RecoveryHint extends Canopy.Interface:
	var cue := ""

	func _hint(_x: float,_y: float,key: String,verb: String,_amount: float,_color := IVORY):
		cue = key+" "+verb


func _initialize():
	play.call_deferred()


func trial(side: int, index: int):
	var site := index%2
	var center: Vector3 = Canopy.Grove.STATIONS[site]
	var toward := Vector3.FORWARD if site==0 else Vector3.BACK
	var start := center-toward*rng.randf_range(4.3,6.4)
	start += Vector3(rng.randf_range(-5.,.0),-rng.randf_range(2.25,4.2),.0)
	var velocity := toward.rotated(Vector3.UP,rng.randf_range(-.9,.9))*rng.randf_range(7.,21.)
	velocity.y = rng.randf_range(-1.,5.)
	var lead := rng.randi_range(13,35)
	if side==1:
		start.z = 2.*center.z-start.z
		start.x += 3.*float(index%3)
		velocity.z = -velocity.z
	elif side>=2:
		var local := start-center
		var s := 1. if side==2 else -1.
		start = center+Vector3(absf(local.z)*s,local.y,local.x+2.5)
		velocity = Vector3(-absf(velocity.z)*s,velocity.y,velocity.x)
	_recover(site,start,velocity,lead,"side %d trial %d"%[side,index])


func _cast(start: Vector3, velocity: Vector3, lead: int) -> bool:
	run.release_inputs()
	hero.spawn(start)
	hero._coyote_time = .0
	hero.velocity = velocity
	var prior := hero.global_transform
	# A short sweep can begin and end inside the same one-sided trunk.
	var approach := velocity.normalized()*18.
	prior.origin -= approach
	if hero.test_move(hero.global_transform,Vector3.ZERO,null,.001,true) or hero.test_move(prior,approach):
		return false
	for tick in lead:
		run._control(DT)
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	return true


func _recover(site: int, start: Vector3, velocity: Vector3, lead: int, label: String,
		pocket := false, override := KEY_NONE, shorten := -1):
	if not _cast(start,velocity,lead):
		return
	var center: Vector3 = Canopy.Grove.STATIONS[site]
	var toward := Vector3.FORWARD if site==0 else Vector3.BACK
	var stalled := 0
	var touched := false
	var mark := hero.position
	var entered := false
	var interrupt := -1
	for tick in (300 if shorten>=0 else 148):
		if tick==shorten:
			pad.mouse(MOUSE_BUTTON_WHEEL_UP,true)
			pad.mouse(MOUSE_BUTTON_WHEEL_UP,false)
		if override!=KEY_NONE:
			if interrupt<0 and (tick==30 if override==KEY_SHIFT else hero._reel_exit.is_finite()):
				interrupt = tick
				pad.key(override,true)
			if interrupt>=0 and tick==interrupt+3:
				pad.key(override,false)
		var before := hero.position
		run._control(DT)
		run._wheel = .0
		run._dash_requested = false
		if tick==interrupt and override==KEY_SHIFT and hero.dash_cooldown<=.0:
			failures += 1
			push_error("Recovery blocked dash on "+label)
		if tick==shorten and is_finite(run._climb_to):
			failures += 1
			push_error("Wheel did not stop automatic reeling on "+label)
		if interrupt>=0 and tick<interrupt+3 and hero._reel_exit.is_finite():
			failures += 1
			push_error("Recovery ignored "+label)
			break
		var pos := hero.position-center
		var depth := pos.dot(toward)
		var under := (pos.y< -Landing.RIM_DEPTH and absf(pos.x)<Landing.WIDTH+.53
				and depth> -Landing.REAR-.53 and depth<Landing.FRONT+.53)
		entered = entered or under
		var travel := before.distance_to(hero.position)
		# A trapped climber can bounce back and forth several centimetres.
		if not under or mark.distance_to(hero.position)>.28:
			mark = hero.position
			stalled = 0
			touched = false
		else:
			stalled += 1
			touched = touched or hero.get_slide_collision_count()>0
		if (stalled>=30 and touched) or travel>hero.SPEED_LIMIT*DT+.02 or not pos.is_finite():
			failures += 1
			if failures<=5:
				push_error("Underdeck %s at %s after %d stalled ticks" % [label,hero.position,stalled])
			break
		if not hero.hooked or pos.y>.5 or pos.y< -10. or pos.length()>13.:
			break
	if override!=KEY_NONE:
		pad.key(override,false)
		# Hold the same line past the apex and land on the high bough.
		for tick in 120:
			run._control(DT)
		if interrupt<0 or not hero.hooked or not hero.grounded or hero.position.y<=.0:
			failures += 1
			push_error("Recovery failed after "+label)
	elif pocket:
		pockets += int(entered and hero.hooked and hero.position.y>.5)
	else:
		entries += int(entered)
		casts += int(entered and hero.hooked)
	pad.key(KEY_ALT,false)


# Taking in line cancels auto-climb. Hold through the low crest over
# empty air and the return to the brace on the same line.
func _dash_reel(yellow := false):
	var ready := _cast(YELLOW_START,YELLOW_VELOCITY,23) if yellow else _cast(BLUE_START,BLUE_VELOCITY,3)
	if not ready:
		failures += 1
		push_error("Dash approach obstructed")
		return
	var anchor := Vector3.INF
	var dash := 34 if yellow else 18
	for tick in 148:
		if tick==dash:
			anchor = hero.anchor
			pad.press(KEY_SHIFT)
			pad.mouse(MOUSE_BUTTON_WHEEL_UP,true)
			pad.mouse(MOUSE_BUTTON_WHEEL_UP,false)
		run._control(DT)
		run._wheel = .0
		run._dash_requested = false
		if tick==dash and (hero.dash_cooldown<=.0 or is_finite(run._climb_to)):
			failures += 1
			push_error("Dash and wheel must both take effect")
		if not hero.hooked or hero.position.y>.0:
			break
	if not hero.hooked or hero.anchor!=anchor or hero.position.y<=.0:
		failures += 1
		push_error("Failed to clear the porch on the same line at yaw %.2f"%world.camera.yaw)
	var mark := hero.position
	var stalled := 0
	var returned := false
	var escaped := false
	var hud := RecoveryHint.new()
	hud.session = run
	hud.book = world.book
	run.low_grip = .0
	for tick in 750:
		run._control(DT)
		if not hero.hooked or hero.anchor!=anchor or is_finite(run._climb_to) or hero._take_up>.0:
			break
		if hero.grounded and hero.position.y>=.0:
			run._control(DT)
			escaped = not hero.recovering
			break
		if not yellow and hud.cue.is_empty():
			run._climb(DT)
			if run.low_grip>.0 and hero.velocity.y<.0:
				hud._recovery(DT)
				hud._recovery_hint(.0,.0,false)
		# The long yellow line swings free after clearing the side crook.
		returned = returned or hero.position.y< -Landing.RIM_DEPTH
		if yellow and returned and hero.position.y>.0:
			pad.press(KEY_R)
			run._control(DT)
			escaped = hero.hooked and hero.anchor!=anchor and not hero.recovering
			break
		if hero.position.y>=-Landing.RIM_DEPTH or mark.distance_to(hero.position)>.28:
			mark = hero.position
			stalled = 0
		else:
			stalled += 1
		if stalled>=30 and hero.get_slide_collision_count()>0:
			break
	if not yellow and hud.cue!=run.ArenaKeys.label(run.bindings.quick_cast).to_upper()+" HOLD LINE":
		failures += 1
		push_error("Unexpected low return cue: "+hud.cue)
	hud.free()
	if not escaped:
		failures += 1
		push_error("Held recovery stalled at yaw %.2f near %s"%[world.camera.yaw,hero.position])
	pad.key(KEY_ALT,false)


# Boots on the crook, boards overhead. Test both letting go before the
# assisted turn and keeping the same line after a manual reel.
func _shelf(key: Key, wheel := MOUSE_BUTTON_NONE, attached := false):
	if not _cast(YELLOW_START,YELLOW_VELOCITY,23):
		failures += 1
		push_error("Yellow approach obstructed")
		return
	for tick in 20:
		run._control(DT)
	if wheel!=MOUSE_BUTTON_NONE:
		var rope := hero.rope_length
		pad.mouse(wheel,true)
		pad.mouse(wheel,false)
		run._control(DT)
		run._wheel = .0
		if wheel==MOUSE_BUTTON_WHEEL_DOWN and (hero.recovering
				or is_finite(run._climb_to) or hero.rope_length<=rope):
			failures += 1
			push_error("Paying out should give slack and stop recovery")
	if not attached:
		pad.key(KEY_ALT,false)
		for tick in 16:
			run._control(DT)
		if hero.recovering:
			failures += 1
			push_error("Releasing the line should end recovery")
	var start := hero.position
	var anchor := hero.anchor
	pad.key(key,true)
	var held_dash := attached and key==KEY_SHIFT
	for tick in (20 if held_dash else 60):
		run._control(DT)
		run._jump = false
		run._dash_requested = false
	pad.key(key,false)
	var escaped := hero.hooked==attached and start.distance_to(hero.position)>=.7
	if not escaped or (attached and hero.anchor!=anchor) or (held_dash and hero.dash_cooldown<=.0):
		failures += 1
		push_error("Trapped with %s, wheel %d, attached %s"%[OS.get_keycode_string(key),wheel,attached])
	pad.key(KEY_ALT,false)


func play():
	var samples := 32
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--samples="):
			samples = maxi(1,arg.get_slice("=",1).to_int())
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	pad = Playback.new(root,world)
	await physics_frame
	await physics_frame
	world.start(false)
	for side in 4:
		rng.seed = 42+side
		for i in samples:
			trial(side,i)
	# Shallow and fast approaches that used to stop or chatter at a brace.
	for tick in [-1,30,34]:
		_recover(1,Vector3(-.41641,-4.910529,-30.73202),Vector3(11.60334,-.066742,18.12456),5,
				"blue trunk %d"%tick,true,KEY_NONE,tick)
	_recover(1,Vector3(3.576882,-2.578618,-25.79234),Vector3(-20.60052,4.291822,-7.425464),26,"blue rear",true)
	for tick in [-1,20,25]:
		_recover(0,YELLOW_START,YELLOW_VELOCITY,23,"yellow trunk %d"%tick,true,KEY_NONE,tick)
	_recover(1,BLUE_START,BLUE_VELOCITY,3,"low wheel",true,KEY_NONE,10)
	# A brief steer, brake or dash pauses an exit without losing the held F cast.
	for key: Key in [KEY_NONE, KEY_S, KEY_V, KEY_SHIFT]:
		_recover(1,BLUE_START,BLUE_VELOCITY,3,"low cast "+OS.get_keycode_string(key),true,key)
	# Dash and take in line together, then hold on around the rear crook.
	var yaw := world.camera.yaw
	for direction in [PI,PI/2.,-PI/2.]:
		world.camera.yaw = direction
		_dash_reel()
	world.camera.yaw = PI/2.
	_dash_reel(true)
	world.camera.yaw = yaw
	_recover(1,Vector3(.7727,-4.449587,-30.11932),Vector3(-3.238332,-.11273,9.421901),4,"flat orbit",true)
	for key: Key in [KEY_SPACE,KEY_SHIFT,KEY_W,KEY_D]:
		_shelf(key)
	_shelf(KEY_SPACE,MOUSE_BUTTON_WHEEL_DOWN)
	for wheel: MouseButton in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_shelf(KEY_SHIFT,wheel,true)
		_shelf(KEY_S,wheel,true)
	if pockets!=10:
		failures += 1
		push_error("Only %d of 10 trapped approaches reached safety"%pockets)
	if casts<maxi(1,samples/2):
		failures += 1
		push_error("Too few recoveries under a porch")
	print("Underdeck  %d entries  %d casts  %d failures" % [entries,casts,failures])
	world.shutdown(int(failures>0))
