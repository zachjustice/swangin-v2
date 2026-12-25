extends RefCounted
## Review and profiling replay input events at 60 physics ticks per second.

const SHOWCASE_SEED := 16
const SHOWCASE_FRAMES := 1230

var root: Window
var world


func _init(window: Window, game: Node):
	root = window
	world = game


func key(code: Key, down: bool, location := KEY_LOCATION_UNSPECIFIED):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.location = location
	event.pressed = down
	event.device = -7
	root.push_input(event)


func press(code: Key):
	key(code,true)
	key(code,false)


func mouse(button: MouseButton, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.device = -7
	root.push_input(event)


func aim(yaw: float,pitch: float):
	var angle: Vector3 = world.camera.rotation
	var delta := Vector2(wrapf(angle.y-yaw,-PI,PI),angle.x-pitch)
	move(delta.limit_length(.047)/.00244)


func move(pixels: Vector2):
	var event := InputEventMouseMotion.new()
	event.relative = pixels
	event.screen_relative = pixels
	event.device = -7
	root.push_input(event)


# Chain both gaps, coast, track Bram on the blue porch and dash.
func _cross(f: int):
	match f:
		83: press(KEY_ENTER)
		163:
			key(KEY_W,true)
			key(KEY_ALT,true)
		243: key(KEY_W,false)
		245: key(KEY_W,true)
		288: mouse(MOUSE_BUTTON_RIGHT,true)
		310: key(KEY_W,false)
		311: key(KEY_ALT,false)
		313: press(KEY_SHIFT)
		338: key(KEY_S,true)
		345: mouse(MOUSE_BUTTON_RIGHT,false)
		352: key(KEY_S,false)
	if f>=352 and f<=428:
		aim(3.12,0.065)


# Under the fork, up the west side, then recall and recover a low dive.
func run(f: int):
	_cross(f)
	match f:
		417: mouse(MOUSE_BUTTON_LEFT,true)
		519: key(KEY_Q,true)
		552: key(KEY_Q,false)
		576: mouse(MOUSE_BUTTON_LEFT,false)
		625: press(KEY_SHIFT)
		698: press(KEY_R)
		822: press(KEY_C)
		856:
			key(KEY_ALT,true)
			press(KEY_F)
		898: press(KEY_W)
		966: key(KEY_ALT,false)
		973: press(KEY_SHIFT)
		1022:
			key(KEY_ALT,true)
			press(KEY_F)
		1060: mouse(MOUSE_BUTTON_RIGHT,true)
		1110: key(KEY_ALT,false)
		1140: mouse(MOUSE_BUTTON_RIGHT,false)
		1185: press(KEY_ESCAPE)
		1255: press(KEY_ESCAPE)
	if f>=573 and f<=622:
		aim(-1.20,-0.12)
	if f>=643 and f<=688:
		aim(0.07,0.24)


## A full first-to-five match using camera-relative casts and a low recovery.
func demo(f: int):
	if f==0:
		world.book.goal = world.Duel.ROUND_TARGETS.find(5)
	_cross(f)
	match f:
		417:
			key(KEY_W,true)
			key(KEY_ALT,true)
		449: mouse(MOUSE_BUTTON_RIGHT,true)
		470: key(KEY_W,false)
		473: key(KEY_ALT,false)
		476: press(KEY_SHIFT)
		503: mouse(MOUSE_BUTTON_RIGHT,false)
		549:
			key(KEY_ALT,true)
			press(KEY_F)
		# Scout the next branch without turning the current swing.
		594: key(KEY_CTRL,true)
		622:
			key(KEY_CTRL,false)
			key(KEY_W,true)
		691: key(KEY_W,false)
		694: key(KEY_CTRL,true)
		704:
			key(KEY_CTRL,false)
			key(KEY_W,true)
		751: key(KEY_CTRL,true)
		768: key(KEY_W,false)
		831:
			key(KEY_CTRL,false)
			key(KEY_W,true)
		869: key(KEY_W,false)
		882: mouse(MOUSE_BUTTON_RIGHT,true)
		901: press(KEY_SHIFT)
		955: mouse(MOUSE_BUTTON_RIGHT,false)
		990: key(KEY_ALT,false)
	if f>=594 and f<=636:
		aim(2.96,0.05)
	if f>=694 and f<=720:
		aim(-2.90,0.06)
	if f>=751 and f<=791:
		aim(-1.21,-0.05)
	if f>=792 and f<=839:
		aim(0.70,-0.10)
