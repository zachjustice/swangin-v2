extends RefCounted
## Store physical keys with a side for modifiers. Keep menu keys and fixed
## gameplay actions available while rebinding the two held controls.

const DEFAULT_LOOK := Vector2i(KEY_CTRL,KEY_LOCATION_LEFT)
const DEFAULT_CAST := Vector2i(KEY_ALT,KEY_LOCATION_LEFT)
const FIXED := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_E,KEY_R,KEY_F,KEY_C,KEY_M]

var free_look := DEFAULT_LOOK
var quick_cast := DEFAULT_CAST


static func physical(event: InputEventKey) -> Vector2i:
	var code := event.physical_keycode if event.physical_keycode else event.keycode
	var side := KEY_LOCATION_UNSPECIFIED
	if code in [KEY_CTRL,KEY_ALT]:
		# Some platforms report a single modifier without a left/right location.
		side = KEY_LOCATION_RIGHT if event.location==KEY_LOCATION_RIGHT else KEY_LOCATION_LEFT
	return Vector2i(code,side)


static func available(key: Vector2i) -> bool:
	if key.x in [KEY_CTRL,KEY_ALT]:
		return key.y in [KEY_LOCATION_LEFT,KEY_LOCATION_RIGHT]
	var letter := key.x>=KEY_A and key.x<=KEY_Z and key.x not in FIXED
	return key.y==KEY_LOCATION_UNSPECIFIED and (letter or (key.x>=KEY_0 and key.x<=KEY_9))


static func label(key: Vector2i) -> String:
	var side := ""
	if key.y!=KEY_LOCATION_UNSPECIFIED:
		side = "Left " if key.y==KEY_LOCATION_LEFT else "Right "
	return side+OS.get_keycode_string(key.x)


func assign(action: String, key: Vector2i) -> bool:
	if not available(key):
		return false
	# Allow a direct swap so returning quick cast to Ctrl takes one edit.
	var other := "free_look" if action=="quick_cast" else "quick_cast"
	if key==get(other):
		set(other,get(action))
	set(action,key)
	return true


func reset():
	free_look = DEFAULT_LOOK
	quick_cast = DEFAULT_CAST


func restore(config: ConfigFile):
	var look: Variant = config.get_value("bindings","free_look",free_look)
	var cast: Variant = config.get_value("bindings","quick_cast",quick_cast)
	if not look is Vector2i or not available(look):
		look = free_look
	if not cast is Vector2i or not available(cast):
		cast = quick_cast
	if look!=cast:
		free_look = look
		quick_cast = cast
