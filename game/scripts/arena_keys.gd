extends RefCounted

const DEFAULT_LOOK := Vector2i(KEY_CTRL,KEY_LOCATION_LEFT)
const DEFAULT_CAST := Vector2i(KEY_ALT,KEY_LOCATION_LEFT)
const DEFAULT_BRAKE := Vector2i(KEY_V,KEY_LOCATION_UNSPECIFIED)
const DEFAULT_DIVE := Vector2i(KEY_X,KEY_LOCATION_UNSPECIFIED)
const FIXED := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_C,KEY_M]
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT:"LMB", MOUSE_BUTTON_RIGHT:"RMB", MOUSE_BUTTON_MIDDLE:"MMB",
	MOUSE_BUTTON_WHEEL_UP:"Wheel up", MOUSE_BUTTON_WHEEL_DOWN:"Wheel down",
	MOUSE_BUTTON_XBUTTON1:"Mouse 4", MOUSE_BUTTON_XBUTTON2:"Mouse 5"
}
const ACTIONS := {
	"fire":Vector2i(-MOUSE_BUTTON_LEFT,0),
	"aim":Vector2i(-MOUSE_BUTTON_RIGHT,0),
	"reload":Vector2i(KEY_R,0),
	"rifle":Vector2i(KEY_1,0),
	"laser":Vector2i(KEY_2,0),
	"sword":Vector2i(KEY_3,0),
	"previous":Vector2i(KEY_Q,0),
	"next":Vector2i(-MOUSE_BUTTON_WHEEL_DOWN,0),
	"reverse":Vector2i(-MOUSE_BUTTON_WHEEL_UP,0),
	"grapple":Vector2i(KEY_F,0),
	"grapple_alt":Vector2i(-MOUSE_BUTTON_XBUTTON1,0),
	"quick_cast":DEFAULT_CAST,
	"high_cast":Vector2i(KEY_T,0),
	"reel_in":Vector2i(KEY_Z,0),
	"reel_out":Vector2i(KEY_E,0),
	"jump":Vector2i(KEY_SPACE,0),
	"sprint":Vector2i(KEY_SHIFT,0),
	"brake":DEFAULT_BRAKE,
	"dive":DEFAULT_DIVE,
	"free_look":DEFAULT_LOOK,
	"recall":Vector2i(KEY_BACKSPACE,0)
}
const WHEEL_ACTIONS := ["next","reverse","previous","rifle","laser","sword","reload"]
const RT := 101
const LT := 102
const PAD := {
	"fire":RT, "aim":LT, "reload":JOY_BUTTON_X, "rifle":JOY_BUTTON_DPAD_LEFT,
	"laser":JOY_BUTTON_DPAD_UP, "sword":JOY_BUTTON_DPAD_RIGHT,
	"previous":JOY_BUTTON_DPAD_DOWN, "next":JOY_BUTTON_Y,
	"grapple":JOY_BUTTON_LEFT_SHOULDER, "jump":JOY_BUTTON_A, "sprint":JOY_BUTTON_LEFT_STICK,
	"brake":JOY_BUTTON_B, "dive":JOY_BUTTON_RIGHT_SHOULDER, "free_look":JOY_BUTTON_RIGHT_STICK
}
const PAD_NAMES := {
	RT:"RT", LT:"LT", JOY_BUTTON_A:"A", JOY_BUTTON_B:"B", JOY_BUTTON_X:"X", JOY_BUTTON_Y:"Y",
	JOY_BUTTON_LEFT_SHOULDER:"LB", JOY_BUTTON_RIGHT_SHOULDER:"RB",
	JOY_BUTTON_LEFT_STICK:"LS click", JOY_BUTTON_RIGHT_STICK:"RS click",
	JOY_BUTTON_DPAD_LEFT:"D-pad left", JOY_BUTTON_DPAD_UP:"D-pad up",
	JOY_BUTTON_DPAD_RIGHT:"D-pad right", JOY_BUTTON_DPAD_DOWN:"D-pad down"
}
var keys := ACTIONS.duplicate()
var pad := PAD.duplicate()
var free_look: Vector2i:
	get: return keys.free_look
var quick_cast: Vector2i:
	get: return keys.quick_cast
var brake: Vector2i:
	get: return keys.brake
var dive: Vector2i:
	get: return keys.dive


static func physical(event: InputEvent) -> Vector2i:
	if event is InputEventMouseButton:
		return Vector2i(-event.button_index,0)
	if not event is InputEventKey:
		return Vector2i.ZERO
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	var side := KEY_LOCATION_UNSPECIFIED
	if code in [KEY_CTRL,KEY_ALT]:
		side = KEY_LOCATION_RIGHT if event.location==KEY_LOCATION_RIGHT else KEY_LOCATION_LEFT
	return Vector2i(code,side)


static func held(key: Vector2i) -> bool:
	return Input.is_mouse_button_pressed(-key.x) if key.x<0 else Input.is_physical_key_pressed(key.x)


static func available(key: Vector2i) -> bool:
	if key.x in [KEY_CTRL,KEY_ALT]:
		return key.y in [KEY_LOCATION_LEFT,KEY_LOCATION_RIGHT]
	if key.y!=KEY_LOCATION_UNSPECIFIED:
		return false
	return (-key.x in MOUSE_NAMES or key.x in [KEY_BACKSPACE,KEY_SHIFT,KEY_SPACE] or
			(key.x>=KEY_A and key.x<=KEY_Z and key.x not in FIXED) or (key.x>=KEY_0 and key.x<=KEY_9))


static func label(key: Vector2i) -> String:
	if key.x<0:
		return MOUSE_NAMES[-key.x]
	var side := ""
	if key.y!=KEY_LOCATION_UNSPECIFIED:
		side = "Left " if key.y==KEY_LOCATION_LEFT else "Right "
	return side+OS.get_keycode_string(key.x)


func name_for(action: String, gamepad := false) -> String:
	if gamepad:
		return PAD_NAMES[pad[action]]
	return label(keys[action])


func action_for(key: Vector2i) -> String:
	var action: Variant = keys.find_key(key)
	return "" if action==null else action


static func _compatible(action: String, key: Vector2i) -> bool:
	return -key.x not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] or action in WHEEL_ACTIONS


func assign(action: String, key: Vector2i) -> bool:
	if action not in ACTIONS or not available(key) or not _compatible(action,key):
		return false
	var other := action_for(key)
	if other!="":
		if not _compatible(other,keys[action]):
			return false
		keys[other] = keys[action]
	keys[action] = key
	return true


func assign_pad(action: String, button: int) -> bool:
	if action not in PAD or button not in PAD_NAMES:
		return false
	var other: String = pad.find_key(button)
	pad[other] = pad[action]
	pad[action] = button
	return true


func reset():
	keys = ACTIONS.duplicate()
	pad = PAD.duplicate()


func restore(config: ConfigFile):
	var legacy := not config.has_section_key("bindings","version")
	var saved := {}
	var taken := []
	var actions: Array = ["free_look","quick_cast","brake","dive"] if legacy else ACTIONS.keys()
	for action in actions:
		if not config.has_section_key("bindings",action):
			continue
		var key: Variant = config.get_value("bindings",action)
		if (not key is Vector2i or key in taken or not available(key) or not _compatible(action,key)
				or (legacy and (key.x<=0 or key.x in [KEY_Q,KEY_R,KEY_E,KEY_F,KEY_SHIFT,KEY_SPACE,KEY_BACKSPACE]))):
			taken.append(keys[action])
			continue
		saved[action] = key
		taken.append(key)
	if saved.size()==ACTIONS.size():
		keys = saved
	else:
		for action in saved:
			assign(action,saved[action])
	taken.clear()
	for action in PAD:
		var button: Variant = config.get_value("gamepad",action,false)
		if button is int and button not in taken and assign_pad(action,button):
			taken.append(button)
