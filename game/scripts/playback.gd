extends RefCounted

const SHOWCASE_SEED := 16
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
