extends "../tools/animations.gd"

func _run():
	root.size = Vector2i(1280,720)
	await super()
	await process_frame
	_seek(0)
	var scroll := InputEventPanGesture.new()
	scroll.position = Vector2(640,360)
	scroll.delta = Vector2(0,-1)
	var start := lens.position
	root.push_input(scroll,true)
	_expect(distance<4. and lens.position!=start,"two-finger scroll did not zoom in")
	scroll.delta.y = 1.
	root.push_input(scroll,true)
	_expect(lens.position.is_equal_approx(start),"opposite scroll did not restore framing")
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = Vector2(790,230)
	var detail := lens.project_position(pinch.position,distance)
	pinch.factor = 1.25
	root.push_input(pinch,true)
	_expect(distance<4.,"pinch did not zoom in")
	_expect(lens.unproject_position(detail).distance_to(pinch.position)<.01,"pinch shifted the detail under the cursor")
	var wheel := InputEventMouseButton.new()
	wheel.position = pinch.position
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.factor = .5
	var before_zoom := distance
	root.push_input(wheel,true)
	_expect(distance<before_zoom and distance>before_zoom*.89,"fractional wheel step")
	scroll.delta = Vector2(0,-2000)
	root.push_input(scroll,true)
	_expect(is_equal_approx(distance,.35),"zoom in limit")
	scroll.delta.y = 2000
	root.push_input(scroll,true)
	_expect(is_equal_approx(distance,65.),"zoom out limit")
	_keypress(KEY_F)
	_expect(lens.position.is_equal_approx(start),"fit did not recenter")
	_keypress(KEY_RIGHT)
	_expect(not playing and cursor==1.,"step forward")
	_keypress(KEY_LEFT)
	_expect(not playing and cursor==0.,"step backward")
	_keypress(KEY_SPACE)
	_expect(playing,"play shortcut")
	_expect(poses.get("Jumping")==["single",41],"jump shortcut at the standing apex")
	_expect(poses.has("Falling") and poses.Falling[0]=="fall" and poses.Falling[1]<60,"fall shortcut before landing")
	for key in ["single","fall"]:
		_select(key,71 if key=="single" else 68,false)
		_side()
		var target := rig.actor.position+Vector3.UP
		_expect(target.direction_to(lens.position).is_equal_approx(PORCH_VIEW.normalized()),"match the porch camera")
	_select("stride")
	cue.pressed.emit()
	_expect(not playing and cursor==36,"seek to the running jump apex")
	for key in ["crash","kickoff","shimmy","bend","stepoff","flyout","apex"]:
		_select(key)
		_expect(cue.visible and playing,"missing action shortcut for "+key)
		cue.pressed.emit()
		_expect(not playing and cursor==CUES[key][1],"seek to the action in "+key)
		if key in RELEASES:
			_expect(not world.lines[0].visible,"rope still attached on release")
			_keypress(KEY_LEFT)
			_expect(world.lines[0].visible,"missing the last loaded frame")
		_side()
		var target := rig.actor.position+Vector3.UP
		_expect(target.direction_to(lens.position).is_equal_approx(profiles[key].normalized()),"match the side camera in "+key)
	_check_cast()
	var line := world.lines[0]
	_seek(RISING_RELEASE-1)
	var grip := rig.interpolated_hand()
	_expect(line.visible and not world.trace.visible,"loaded swing with the path hidden")
	_keypress(KEY_RIGHT)
	_expect(not line.visible and cursor==RISING_RELEASE,"release on the next frame")
	_keypress(KEY_LEFT)
	_expect(line.visible and rig.interpolated_hand().is_equal_approx(grip),"recover the grip stepping backwards")
	_check_windup(hero.swing_pivot)
	if failures==0:
		print("Animation viewer passed  ",checks," checks")
	quit(int(failures>0))


func _check_cast():
	_select("grapple",RUNNING_CAST-1,false)
	var line := world.lines[0]
	_expect(not line.visible,"no line before the cast")
	_keypress(KEY_RIGHT)
	var hand := rig.interpolated_hand()
	var shot := line.rope.global_transform
	var tip := shot*(Vector3.UP*.5)
	_expect(line.rope.is_visible_in_tree() and (shot*(Vector3.DOWN*.5)).distance_to(hand)<.002,
			"line starts at the casting hand")
	_expect(tip.distance_to(line.spark.global_position)<.002 and tip.distance_to(hero.swing_pivot)<hand.distance_to(hero.swing_pivot),
			"shot travels toward the anchor")
	_keypress(KEY_RIGHT)
	_expect(line.spark.global_position.distance_to(hero.swing_pivot)<tip.distance_to(hero.swing_pivot),"shot advances")
	_seek(RUNNING_CAST+ceili(60.*line.SHOT)-1)
	_expect(line.spark.global_position.distance_to(hero.swing_pivot)<.002,"shot reaches the anchor")
	_seek(RUNNING_CAST)
	_expect(line.rope.global_transform.is_equal_approx(shot),"rewind restores the shot")


func _check_windup(anchor: Vector3):
	_seek(RUNNING_CAST-1)
	var line := world.lines[0]
	line._physics_process(0.)
	hero.hooked = true
	hero.swing_pivot = anchor
	rig.hand = hero.chest()-hero.chest().direction_to(hero.swing_pivot)*.4
	rig._grasp = rig.to_local(rig.hand)
	line._physics_process(1./60.)
	line._process(0.)
	var tip := line.rope.global_transform*(Vector3.UP*.5)
	_expect(line.rope.is_visible_in_tree() and tip.distance_to(rig.interpolated_hand())<.3,
			"cast from behind stays close to the hand")


func _keypress(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
