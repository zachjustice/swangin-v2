extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const STATIONS := Canopy.Grove.STATIONS
const DIRECTIONS := {
	KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT,
	KEY_Z: Vector3(-1,0,-1), KEY_E: Vector3(1,0,-1)
}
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
		push_error("Swing check failed: "+label)


func ticks(n: int):
	for frame in n:
		await physics_frame


func start():
	world.start(false)
	for brain in run._brains:
		brain.wait = 100.
	run.actors[2].spawn(STATIONS[4])
	await ticks(12)


func chords():
	for code: Key in DIRECTIONS.keys()+[KEY_T,KEY_F]:
		await start()
		hero.spawn(STATIONS[2])
		run.nearest_pad = 2
		world.camera.start(false)
		await ticks(8)
		var origin := hero.chest()
		var view := Basis(Vector3.UP,world.camera.global_rotation.y)
		var key := OS.get_keycode_string(code)
		pad.key(KEY_ALT,true)
		pad.key(code,true)
		await ticks(1)
		expect(run.quick_hook and hero.hooked and run.quick_key==code,"cast on Alt+"+key+" down")
		var anchor := hero.swing_pivot
		var delta := anchor-origin
		var actual := run.bark_anchor(origin,anchor)
		expect(actual.is_finite() and actual.distance_to(anchor)<.1,"rope ends on bark for "+key)
		if DIRECTIONS.has(code):
			var heading: Vector3 = view*DIRECTIONS[code].normalized()
			expect(delta.slide(Vector3.UP).normalized().dot(heading)>.5,"chosen bearing for "+key)
		else:
			expect(delta.y>6. and not run.recalled,"climb without resetting for "+key)
		if code in [KEY_Z,KEY_E]:
			expect(not run._pressed.has(code),"no simultaneous reel on Alt+"+key)
		pad.key(code,false)
		await ticks(4)
		expect(hero.hooked and hero.swing_pivot==anchor,"Alt keeps the rope after "+key+" up")
		pad.key(KEY_ALT,false)
		await ticks(1)
		expect(not hero.hooked and not run.quick_hook,"release Alt after "+key)


func handoff():
	await start()
	pad.key(KEY_W,true)
	await ticks(5)
	pad.key(KEY_ALT,true)
	await ticks(1)
	expect(run.quick_hook and hero.hooked,"hold movement before pressing Alt")
	var first := hero.swing_pivot
	expect(hero._steer.length()>.9,"a direction already held keeps steering during the cast")
	var first_speed := hero.velocity.length()
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_D
	echo.pressed = true
	echo.echo = true
	root.push_input(echo)
	await ticks(1)
	expect(hero.swing_pivot==first,"key repeat cannot switch ropes")
	pad.key(KEY_W,false)
	var switched := 0
	var peak := first_speed
	for i in 12:
		var before := hero.swing_pivot
		pad.press(KEY_Z if i%2 else KEY_E)
		await ticks(1)
		switched += int(hero.swing_pivot!=before)
		peak = maxf(peak,hero.velocity.length())
	expect(switched>=6 and hero.hooked,"quick retargets respond immediately")
	expect(peak<first_speed+1.,"repeated taps cannot pump free speed")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	pad.key(KEY_ALT,false)
	await ticks(2)
	expect(hero.hooked and not run.quick_hook,"mouse can take over the same rope")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	await ticks(1)
	expect(not hero.hooked,"last binding releases")


func porch_chords():
	for key in [KEY_A,KEY_Z,KEY_E,KEY_T]:
		await start()
		await ticks(50)
		pad.key(KEY_ALT,true)
		pad.key(key,true)
		var contact := false
		for frame in 25:
			await physics_frame
			contact = contact or hero.get_slide_collision_count()>0
		expect(hero.hooked and not contact,"clear the shelter on Alt+"+OS.get_keycode_string(key))
		if key==KEY_T:
			expect(hero.swing_pivot.y>16. and not hero.dead,"R selects a high anchor without a recall")
		else:
			var side := 1. if key==KEY_E else -1.
			expect(hero.swing_pivot.x*side>5.,"side routes stay distinct from the forward anchor")
		pad.key(key,false)
		pad.key(KEY_ALT,false)
	for reel in [KEY_Z,KEY_E]:
		await start()
		pad.key(reel,true)
		pad.key(KEY_W,true)
		await ticks(3)
		pad.key(KEY_ALT,true)
		await ticks(2)
		expect(hero.hooked and run.quick_key==KEY_W and not run._pressed.has(reel),
				"wind held before Alt does not shorten the next swing")
		pad.key(KEY_ALT,false)
		pad.key(KEY_W,false)
		pad.key(reel,false)
	await start()
	pad.key(KEY_T,true)
	pad.key(KEY_ALT,true)
	await ticks(2)
	expect(hero.hooked and not run.recalled and run.quick_key==KEY_T,
			"same-tick Alt and R cannot accidentally recall the player")
	pad.key(KEY_T,false)
	pad.key(KEY_ALT,false)


func missed_switch():
	await start()
	hero.spawn(Vector3(81.,4.,0.))
	world.camera.start(false)
	pad.key(KEY_ALT,true)
	pad.press(KEY_A)
	await ticks(1)
	var anchor := hero.swing_pivot
	expect(hero.hooked,"catch a branch from outside the canopy")
	pad.press(KEY_D)
	await ticks(2)
	expect(run.quick_miss>.0 and hero.hooked and hero.swing_pivot==anchor,
			"a switch into empty sky holds the previous rope")
	world.pause(true)
	pad.key(KEY_ALT,false)
	world.pause(false)
	await ticks(2)
	expect(not run.quick_hook and not hero.hooked,"release during pause clears a quick hold")


func landings():
	for release in [76,87,98,111]:
		await start()
		pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
		var stable := -1
		var changes := 0
		for frame in release:
			await physics_frame
			if frame>=52 and run.target_anchor_index!=stable:
				stable = run.target_anchor_index
				changes += 1
		expect(hero.hooked and hero.position.z<8.,"clear the west gap")
		expect(changes<=2 and stable>=0,"steady aim holds the target anchor through the rise")
		var lateral := hero.velocity.slide(hero.chest().direction_to(hero.swing_pivot))
		pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
		await ticks(1)
		expect(lateral.dot(hero.velocity)>=lateral.length_squared()*.95,"keep speed on release")
		await ticks(78)
		expect(hero.grounded and hero.position.distance_to(STATIONS[2])<3.5,
				"land on the fork without steering after %d ticks"%release)


func _touch_down(site: int, radius: float):
	pad.key(KEY_ALT,false)
	var clear := true
	for tick in 100:
		await physics_frame
		if hero.get_slide_collision_count() and not hero.grounded:
			clear = false
	expect(clear and hero.grounded and not hero.dead and hero.position.distance_to(STATIONS[site])<radius,
			"reach landing %d without striking wood in flight"%site)


func outer_landing():
	await start()
	pad.key(KEY_ALT,true)
	pad.press(KEY_D)
	await ticks(90)
	var first := hero.swing_pivot
	expect(hero.hooked and first.x>12. and hero.position.x>16.,"swing right past the yellow porch")
	pad.press(KEY_W)
	await ticks(78)
	expect(hero.hooked and hero.swing_pivot.x>first.x+10. and hero.position.x>32.,"catch the next fork on the rise")
	await _touch_down(7,4.)
	var back := hero.position - STATIONS[0]
	var turn := wrapf(world.camera.yaw-atan2(back.x,back.z),-PI,PI)
	pad.move(Vector2(turn / Canopy.Controller.RADIANS_PER_PIXEL,0.))
	await ticks(12)
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await ticks(90)
	pad.press(KEY_W)
	await ticks(78)
	expect(hero.hooked and hero.swing_pivot.distance_to(first)<.1,"recapture the first limb on the way home")
	await _touch_down(0,3.)


func outer_casts():
	await start()
	var perches := Canopy.Grove.Forest.Stand.PERCHES
	for i in perches.size():
		expect(perches[i].distance_to(perches[i-1])<=Canopy.Duel.Bots.LANDING_REACH,
				"bot hop to outer perch %d"%i)
		hero.spawn(perches[i])
		await ticks(5)
		for j in 16:
			var view := Basis(Vector3.UP,-TAU*j/16.)
			var point := run._anchor_search.directed(run,KEY_W,view,hero.Pull.NORMAL,Vector3.ZERO)
			var clear := false
			if point.is_finite():
				var arc := Canopy.SwingTrace.SwingPath.cast(hero,point,hero.Pull.NORMAL,-INF,Vector3.ZERO)
				var advance := (arc.points[-1]-arc.points[0]).dot(-view.z)
				clear = advance>6. and (arc.normal==Vector3.ZERO or arc.normal.y>=cos(hero.floor_max_angle))
			expect(clear,"open swing from outer perch %d at heading %d/16"%[i,j])


func tap_to_rise(length: int):
	pad.key(KEY_W,true)
	await ticks(length)
	expect(hero.hooked and hero._steer==Vector3.ZERO,"tap selects wood without steering")
	pad.key(KEY_W,false)
	for tick in 155:
		if hero.in_window():
			break
		await physics_frame
	expect(hero.in_window(),"signal the rise after each dip")
	await ticks(12)


func tap_crossing():
	for taps in [Vector2i(5,12),Vector2i(7,7),Vector2i(12,5)]:
		await start()
		run.actors[1].spawn(STATIONS[5])
		await ticks(50)
		pad.key(KEY_ALT,true)
		for length in [taps.x,taps.y]:
			await tap_to_rise(length)
		pad.key(KEY_ALT,false)
		await ticks(120)
		expect(hero.grounded and not hero.dead and hero.position.z< -20. and hero.position.y>-.5,
				"settle on the blue side after two taps %s"%taps)
		if taps==Vector2i(7,7):
			pad.press(KEY_C)
			await ticks(8)
			pad.key(KEY_ALT,true)
			await tap_to_rise(7)
			await tap_to_rise(7)
			pad.key(KEY_ALT,false)
			await ticks(120)
			expect(hero.grounded and not hero.dead and hero.position.distance_to(STATIONS[0])<4.,
					"swing back from blue to yellow without steering")
	await start()
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	await ticks(16)
	expect(hero.hooked and hero._steer.length()>.9,"held cast becomes steering")
	pad.key(KEY_W,false)
	pad.key(KEY_ALT,false)


func long_landing():
	await start()
	hero.spawn(Vector3(.55,1.78,-30.14))
	run.nearest_pad = 1
	world.camera.start(false)
	await ticks(36)
	expect(hero.grounded,"rest on the far bough")
	pad.press(KEY_C)
	await ticks(8)
	pad.key(KEY_ALT,true)
	await tap_to_rise(7)
	pad.key(KEY_ALT,false)
	await ticks(120)
	expect(hero.grounded and not hero.dead and hero.position.distance_to(STATIONS[2])<3.,
			"clear the porch and land on the fork after a long crossing")


func transfers():
	for moment in [24,38,52,82,96,112]:
		await start()
		pad.key(KEY_ALT,true)
		pad.key(KEY_W,true)
		await ticks(moment-2)
		pad.key(KEY_W,false)
		await ticks(2)
		var old := hero.swing_pivot
		var before := hero.velocity
		pad.key(KEY_W,true)
		await ticks(1)
		var early: bool = moment<60
		expect(hero.hooked and old.distance_to(hero.swing_pivot)>8.,"take a new line on the same bearing")
		expect(hero.velocity.distance_to(before)<(1. if early else 3.5),
				"no sudden kick on transfer at tick %d"%moment)
		expect(is_finite(run._climb_to)==early,"assist the low transfer only")
		var jerk := .0
		for frame in 90:
			before = hero.velocity
			await physics_frame
			if frame<12:
				jerk = maxf(jerk,hero.velocity.distance_to(before))
			if hero.position.z<.0:
				break
		expect(jerk<2.5,"take up the new rope without a delayed jerk")
		expect(hero.position.z<.0 and hero.position.y>4.,"clear the fork on transfer at tick %d"%moment)
		pad.key(KEY_ALT,false)
		pad.key(KEY_W,false)

	await start()
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	await ticks(78)
	pad.key(KEY_W,false)
	await ticks(2)
	expect(hero.in_window(),"test a lateral transfer on the rise")
	var origin := hero.chest()
	var flight := hero.velocity
	pad.press(KEY_A)
	await ticks(1)
	var tangent := flight.slide(origin.direction_to(hero.swing_pivot))
	expect(tangent.dot(hero.velocity)>=tangent.length_squared()*.95,"preserve lateral motion")
	var peak := hero.velocity.length()
	for frame in 15:
		pad.press(KEY_Z if frame%2 else KEY_E)
		await physics_frame
		peak = maxf(peak,hero.velocity.length())
	expect(peak<flight.length()+2.,"repeated transfers cannot stack release lift")
	pad.key(KEY_ALT,false)


func sideways_transfer():
	await _retarget(2,38,false,7,8.,11.)
	for hold in [7,40]:
		await _retarget(0,25,true,hold,7.,7.)
		await _retarget(0,28,true,hold,14.,14.)
	await _interrupt()


func _approach(site: int, moment: int, dash: bool):
	await start()
	hero.spawn(STATIONS[site])
	run.nearest_pad = site
	world.camera.start(false)
	world.camera.auto_pan = false
	await ticks(12)
	var pixel := Canopy.Controller.RADIANS_PER_PIXEL
	pad.move(Vector2(wrapf(world.camera.yaw,-PI,PI)/pixel,.0))
	await ticks(2)
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	for tick in moment:
		if dash and tick==12:
			pad.press(KEY_SHIFT)
		if tick==moment-2:
			pad.key(KEY_W,false)
		await physics_frame


func _interrupt():
	await _approach(0,45,false)
	var before := hero.velocity
	var entry := before.length()
	var turn := .0
	var peak := .0
	var swaps := 0
	pad.move(Vector2(-PI*.5/Canopy.Controller.RADIANS_PER_PIXEL,.0))
	for tick in 18:
		var old := hero.swing_pivot
		pad.press(KEY_W if tick==0 else (KEY_E if tick%2==0 else KEY_Z))
		await physics_frame
		swaps += int(hero.hooked and hero.swing_pivot!=old)
		turn = maxf(turn,rad_to_deg(before.angle_to(hero.velocity)))
		peak = maxf(peak,hero.velocity.length())
		before = hero.velocity
	expect(swaps==18 and peak<entry+2.,"immediate switches without speed stacking")
	expect(turn<34.,"no delayed snag after interrupting a turn (%.2f degrees)"%turn)
	pad.key(KEY_ALT,false)
	world.camera.auto_pan = true


func _retarget(site: int, moment: int, dash: bool, hold: int, early: float, late: float):
	await _approach(site,moment,dash)
	var pixel := Canopy.Controller.RADIANS_PER_PIXEL
	var old := hero.swing_pivot
	var entry := hero.velocity
	var before := entry
	var turn := .0
	var stretch := .0
	pad.move(Vector2(PI*.5/pixel,.0))
	pad.key(KEY_W,true)
	for tick in range(1,41):
		await physics_frame
		if tick==1:
			expect(hero.hooked and old!=hero.swing_pivot,"catch the sideways anchor immediately")
			expect(hero.velocity.length()>.95*entry.length(),"carry speed into the catch")
		if tick==hold:
			pad.key(KEY_W,false)
		turn = maxf(turn,rad_to_deg(before.angle_to(hero.velocity)))
		stretch = maxf(stretch,hero.chest().distance_to(hero.swing_pivot)-hero.rope_length)
		if tick==12:
			expect(turn<early,"no catch snap at %d (%.2f degrees)"%[moment,turn])
		before = hero.velocity
	expect(turn<late,"no late snap at %d (%.2f degrees)"%[moment,turn])
	expect(hero.hooked and stretch<=.01,"stay within the line")
	pad.key(KEY_ALT,false)
	world.camera.auto_pan = true


func recovery():
	await start()
	var floor_hit := run._ray(Vector3(.4,-2.,-20.4),Vector3(.4,-9.,-20.4))
	expect(not floor_hit.is_empty(),"low shelf at the east porch")
	if not floor_hit:
		return
	hero.spawn(floor_hit.position)
	world.camera.recenter()
	await ticks(25)
	expect(hero.grounded and run.low_recovery_time>.0,"recognize a low perch")
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	await ticks(1)
	expect(hero.hooked and hero.swing_pivot.y>4.,"recover to a high anchor")
	var high := hero.position.y
	for frame in 72:
		await physics_frame
		high = maxf(high,hero.position.y)
	expect(high>1. and hero.rope_length>3.,"Alt+F reels clear and stops short of the bark")
	pad.key(KEY_ALT,false)
	await ticks(1)
	expect(not hero.hooked,"Alt+F never latches the ordinary F binding")


func return_to_porch():
	for quick in [true,false]:
		await start()
		var floor_hit := run._ray(Vector3(.4,-2.,-20.4),Vector3(.4,-9.,-20.4))
		if not floor_hit:
			return
		hero.spawn(floor_hit.position)
		world.camera.recenter()
		await ticks(32)
		if quick:
			pad.key(KEY_ALT,true)
			pad.press(KEY_F)
		else:
			pad.press(KEY_C)
			await ticks(18)
			expect(run.recovery_target_ready(),"recenter finds a clear shot from the east shelf")
			pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
			pad.key(KEY_Z,true)
		for frame in 55:
			await physics_frame
			if hero.position.y>1.:
				break
		expect(hero.hooked and hero.position.y>1.,"rise past the eastern boards")
		pad.key(KEY_ALT,false)
		pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
		pad.key(KEY_Z,false)
		pad.press(KEY_C)
		await ticks(1)
		pad.key(KEY_S,true)
		pad.key(KEY_D,true)
		await ticks(8)
		pad.key(KEY_S,false)
		pad.key(KEY_D,false)
		await ticks(89)
		expect(hero.grounded and hero.position.distance_to(STATIONS[1])<4.,
				"recover to the upper porch using "+("Alt+F" if quick else "mouse and Q"))


func deep_catch():
	await start()
	hero.spawn(Vector3(2.6,-6.9,-4.3))
	hero._coyote_time = .0
	hero.velocity = Vector3(1.1,-20.7,-2.1)
	pad.key(KEY_E,true)
	pad.key(KEY_ALT,true)
	pad.press(KEY_F)
	await ticks(1)
	expect(hero.hooked and absf(hero.velocity.y)<3.,"the rope arrests a deep fall before climbing")
	await ticks(5)
	expect(hero.velocity.y>3. and hero.velocity.y<8.,"ease into the automatic rescue reel")
	await ticks(5)
	expect(hero.velocity.y>9.,"a previous reel-out hold does not cancel recovery")
	pad.key(KEY_E,false)
	await ticks(44)
	expect(hero.position.y>1.,"clear porch height after a deep rescue")
	pad.key(KEY_ALT,false)


func full_length_swing():
	await start()
	var hit := run._ray(Vector3(20,-42,39),Vector3(-14,-42,39))
	expect(not hit.is_empty(),"low trunk within reach")
	if hit.is_empty():
		return
	var anchor: Vector3 = hit.position
	hero.spawn(anchor+Vector3(48,-20,0)-hero.CHEST_OFFSET)
	hero.launch_hook(anchor)
	hero.reel(hero.MAX_ROPE)
	hero.velocity = Vector3(-5,-12,0)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	var low := hero.position.y
	for frame in 145:
		await ticks(1)
		low = minf(low,hero.position.y)
	expect(low<anchor.y-hero.MAX_ROPE and hero.velocity.y>0. and hero.hooked and run.falls[0]==0,
			"full rope clears the bottom of the arc and swings back up")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	var origin := Vector3(20,-100,39)
	var roots := run._ray(origin,Vector3(-14,-100,39))
	expect(roots.has("position") and not run.bark_anchor(origin,roots.position).is_finite(),
			"roots too low for a full swing cannot catch the hook")
	hero.spawn(Vector3(20,Canopy.Grove.FALL_LIMIT+.2,0))
	hero.velocity = Vector3.DOWN*20.
	await ticks(2)
	expect(hero.dead and run.falls[0]==1,"a free fall past the arena floor still counts once")


func aimed_cast():
	await start()
	expect(hero.grounded and run.target_anchor_available(),"standing shot available on the porch")
	expect(world.trace.segment_count==0 and world.trace.hit_normal==Vector3.ZERO,
			"hovering a reachable anchor while standing draws no trajectory")
	var target := run.target_anchor
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(1)
	expect(hero.hooked and hero.swing_pivot.distance_to(target)<.01 and world.trace.segment_count>0,
			"the live arc appears on launch at the highlighted target anchor")
	var arc := Canopy.SwingTrace.SwingPath.predict(hero).points
	await ticks(30)
	expect(hero.hooked and arc.size()>10 and arc[10].distance_to(hero.chest())<.04,
			"flight follows the mouse launch from a standstill")
	var old := hero.swing_pivot
	await ticks(47)
	target = run.target_anchor
	expect(run.target_anchor_available() and old.distance_to(target)>5.,"another target anchor in view on the rise")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(1)
	expect(hero.hooked and hero.swing_pivot.distance_to(target)<.01 and world.trace.segment_count>0,
			"a quick mouse recast switches to the highlighted target anchor")
	arc = Canopy.SwingTrace.SwingPath.predict(hero).points
	await ticks(15)
	expect(hero.hooked and arc.size()>5 and arc[5].distance_to(hero.chest())<.04,
			"the live arc follows the new rope after a recast")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func trajectory_input():
	for pixels in [20.,500.]:
		await start()
		pad.move(Vector2(pixels,0))
		await ticks(1)
		var target := run.target_anchor
		expect(run.target_anchor_available() and world.trace.segment_count==0,
				"turning while grounded highlights an anchor without drawing a path")
		pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
		await ticks(1)
		expect(hero.hooked and target.distance_to(hero.swing_pivot)<.01,
				"a click after a camera turn uses the displayed target anchor")
		pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	await start()
	world.camera.auto_pan = false
	hero.spawn(Vector3(2.6,-6.9,-4.3))
	hero.velocity = Vector3(1,-20,-2)
	world.camera.start(false)
	pad.key(KEY_W,true)
	await ticks(1)
	pad.move(Vector2(500,0))
	await ticks(1)
	var fall := Canopy.SwingTrace.SwingPath.predict(hero,.0,-INF,run.held_movement())
	await ticks(30)
	expect(fall.points.size()>10 and fall.points[10].distance_to(hero.chest())<.01,
			"turning in a fall previews the new heading while holding forward")
	pad.key(KEY_W,false)
	await start()
	world.camera.auto_pan = false
	pad.key(KEY_ALT,true)
	pad.key(KEY_D,true)
	await ticks(1)
	var arc := Canopy.SwingTrace.SwingPath.predict(hero,run.reel_input,run._climb_to).points
	await ticks(60)
	expect(arc.size()>20 and arc[20].distance_to(hero.chest())<.05,
			"holding the direction after a quick cast steers the predicted arc")
	pad.key(KEY_D,false)
	pad.key(KEY_ALT,false)
	world.camera.auto_pan = true


func trajectory():
	await start()
	expect(world.trace.segment_count==0,"no current flight path on the deck")
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await ticks(18)
	expect(world.trace.segment_count>5,"show the local swing arc")
	var arc := Canopy.SwingTrace.SwingPath.predict(hero).points
	await ticks(45)
	expect(arc.size()>15 and arc[15].distance_to(hero.chest())<.04,
			"flight follows the live arc into the dip")
	var anchor := hero.swing_pivot
	var entering := hero.velocity.slide(Vector3.UP).length()
	pad.key(KEY_V,true)
	await ticks(12)
	expect(hero.hooked and hero.swing_pivot==anchor and hero.air_braking and
			hero.velocity.slide(Vector3.UP).length()<entering*.85,
			"V brakes without switching the quick cast")
	expect(run.held_movement().is_zero_approx(),"braking alone supplies no steering")
	arc = Canopy.SwingTrace.SwingPath.predict(hero).points
	await ticks(24)
	expect(hero.air_braking and hero.hooked and arc.size()>8 and arc[8].distance_to(hero.chest())<.04,
			"braking keeps the line and updates the prediction")
	pad.key(KEY_V,false)
	pad.key(KEY_ALT,false)
	await ticks(1)
	expect(not hero.hooked and not hero.air_braking and world.trace.segment_count>0,
			"release immediately shows free flight")


func rope_jump():
	var tap_height := .0
	for held in [false,true]:
		await start()
		pad.key(KEY_ALT,true)
		pad.press(KEY_W)
		await ticks(40)
		var at := hero.position
		var motion := hero.velocity.slide(Vector3.UP)
		pad.key(KEY_SPACE,true)
		if not held:
			pad.key(KEY_SPACE,false)
		await ticks(1)
		expect(not hero.hooked and not run.quick_hook and hero.velocity.y>9.,
				"jump immediately out of a descending swing")
		expect(hero.velocity.slide(Vector3.UP).distance_to(motion)<.1,"keep horizontal momentum")
		var arc := Canopy.SwingTrace.SwingPath.predict(hero).points
		await ticks(15)
		expect(arc.size()>5 and arc[5].distance_to(hero.chest())<.04,"preview a jump off the rope")
		if held:
			expect(hero.position.y-at.y>tap_height+.75 and hero.air_braking,"hold to jump higher, then glide")
			pad.key(KEY_SPACE,false)
		else:
			tap_height = hero.position.y-at.y
		pad.key(KEY_D,true)
		await ticks(6)
		expect(not hero.hooked and hero.velocity.x>2.,"steer out even with the cast key still down")
		pad.key(KEY_D,false)
		pad.key(KEY_ALT,false)
	await start()
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	pad.key(KEY_F,true)
	await ticks(27)
	pad.key(KEY_V,true)
	await ticks(4)
	expect(hero.air_braking and hero.hooked,"brake a manual swing")
	pad.key(KEY_V,false)
	pad.press(KEY_SPACE)
	await ticks(6)
	expect(not hero.hooked and not hero.air_braking and not run._hook_held,
			"one jump releases every held manual binding")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
	await ticks(2)
	expect(hero.hooked,"a fresh cast works as soon as the player presses again")
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
	pad.key(KEY_F,false)
	await start()
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await ticks(63)
	var anchor := hero.swing_pivot
	pad.key(KEY_W,true)
	pad.key(KEY_SPACE,true)
	await ticks(1)
	expect(not hero.hooked and hero.swing_pivot==anchor and hero._steer.length()>.9,
			"steer the jump without transferring first when W and Space land together")
	pad.key(KEY_SPACE,false)
	pad.key(KEY_W,false)
	pad.key(KEY_ALT,false)


func jump_chords():
	for modifier in [KEY_ALT,KEY_G]:
		if modifier==KEY_G:
			run.bindings.assign("quick_cast",Vector2i(KEY_G,KEY_LOCATION_UNSPECIFIED))
		await start()
		pad.key(modifier,true)
		pad.press(KEY_W)
		await ticks(12)
		expect(hero.hooked,"catch a rope before jumping")
		pad.press(KEY_SPACE)
		await ticks(8)
		for key in [KEY_F,KEY_Z,KEY_E,KEY_T]:
			pad.key(key,true)
			await ticks(1)
			expect(not hero.hooked and not hero.dead and not run.recalled and run.reel_input==.0,
					"jump consumes the cast until modifier release on "+OS.get_keycode_string(key))
			pad.key(key,false)
		if modifier==KEY_G:
			world.pause(true)
		pad.key(modifier,false)
		if modifier==KEY_G:
			world.pause(false)
		pad.press(KEY_BACKSPACE)
		await ticks(1)
		expect(run.recalled,"Backspace recalls again after releasing the modifier")
	run.bindings.reset()


func brake():
	await start()
	pad.press(KEY_SPACE)
	await ticks(22)
	pad.key(KEY_SPACE,true)
	await ticks(3)
	pad.key(KEY_SPACE,false)
	pad.key(KEY_SPACE,true)
	await ticks(15)
	expect(hero.air_braking and not hero._air_jump and hero.position.y>4.,
			"an immediate second press after a double jump can still arm the brake")
	pad.key(KEY_SPACE,false)
	await start()
	pad.key(KEY_SPACE,true)
	await ticks(4)
	expect(hero.velocity.y>1. and not hero.air_braking,"tap to jump from the deck")
	pad.key(KEY_SPACE,false)
	pad.key(KEY_SPACE,true)
	var before := hero.velocity.y
	await ticks(1)
	expect(hero.velocity.y>before+2. and not hero._air_jump,"even a quick re-press adds height immediately")
	var takeoff := hero.velocity.y
	await ticks(3)
	pad.key(KEY_SPACE,false)
	await ticks(1)
	expect(hero.velocity.y<takeoff-1.,"release cannot add another impulse")
	await ticks(14)
	pad.press(KEY_SPACE)
	await ticks(1)
	expect(hero.velocity.y<7.,"no third jump")
	hero.spawn(Vector3(81,15,0))
	await ticks(8)
	hero.velocity = Vector3(16,-11,-19)
	pad.key(KEY_V,true)
	await ticks(1)
	expect(hero.velocity.y<.0 and hero.air_braking and hero._air_jump,"immediate glide preserves the jump")
	await ticks(59)
	var drift := hero.velocity.slide(Vector3.UP).length()
	expect(hero.air_braking and absf(hero.velocity.y+5.)<.01 and drift>3. and drift<4.
			and absf(hero.air_brake_left-29.)<.001,"brake glides downward and slows sideways drift")
	pad.key(KEY_V,false)
	await ticks(30)
	expect(not hero.air_braking and hero.velocity.y< -9. and absf(hero.air_brake_left-29.5)<.001,
			"release restores gravity and recharges one second per second")
	pad.press(KEY_SPACE)
	await ticks(1)
	expect(hero.velocity.y>9.,"hold preserved the air jump")
	await ticks(36)
	expect(hero.air_brake_left==hero.tuning.brake_capacity,"recharge caps at full")
	hero.position.y = 35.
	pad.key(KEY_V,true)
	await ticks(30*60)
	expect(is_zero_approx(hero.air_brake_left) and not hero.dead,"30 seconds of usable brake")
	await ticks(30)
	expect(not hero.air_braking and hero.velocity.y< -9.,"empty brake cannot pulse on while held")
	pad.key(KEY_V,false)


func manual_reel():
	await start()
	pad.key(KEY_ALT,true)
	pad.key(KEY_W,true)
	await ticks(36)
	pad.key(KEY_W,false)
	await ticks(2)
	pad.press(KEY_W)
	await ticks(1)
	var previous := hero.rope_length
	pad.mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
	await ticks(1)
	expect(hero.hooked and hero.rope_length>previous+1. and not is_finite(run._climb_to),
			"wheel takes control during an assisted handoff")
	pad.key(KEY_ALT,false)


func manual():
	await start()
	run.aim_help = false
	await ticks(2)
	expect(run.target_anchor_index<0 and not run.has_recovery_target(),"no magnetic lock with assist off")
	pad.key(KEY_ALT,true)
	pad.press(KEY_W)
	await ticks(2)
	expect(run.quick_hook and hero.hooked,"explicit quick casts still work with assist off")
	await ticks(36)
	pad.press(KEY_W)
	await ticks(1)
	expect(not is_finite(run._climb_to),"no automatic handoff lift with assist off")
	pad.key(KEY_ALT,false)
	await ticks(2)
	var stem: Vector3 = Canopy.Grove.TRUNKS[0]
	expect(not run.bark_anchor(stem+Vector3.RIGHT*7.,stem+Vector3.LEFT*4.).is_finite(),
			"the far side of a trunk cannot catch a shot")
	expect(not run.bark_anchor(Vector3(0,1,80),world.arena.anchors[0]).is_finite(),
			"out-of-range catches are rejected")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	hero = run.player
	pad = Playback.new(root,world)
	run.bot_random.seed = 17
	await chords()
	await handoff()
	await porch_chords()
	await missed_switch()
	await landings()
	await tap_crossing()
	await outer_landing()
	await outer_casts()
	await long_landing()
	await transfers()
	await sideways_transfer()
	await recovery()
	await return_to_porch()
	await deep_catch()
	await full_length_swing()
	await aimed_cast()
	await trajectory_input()
	await trajectory()
	await rope_jump()
	await jump_chords()
	await brake()
	await manual_reel()
	await manual()
	print("Three Oaks swing  ",checks," checks  ",failures," failures")
	world.shutdown(1 if failures else 0)
