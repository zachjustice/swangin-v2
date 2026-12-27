extends "../tools/animations.gd"
## Deliver gestures through the viewport, including control hit testing.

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
	if failures==0:
		print("Animation viewer passed  ",checks," checks")
	quit(int(failures>0))


func _keypress(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
