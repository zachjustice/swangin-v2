extends "res://scripts/playback.gd"

const FRAMES := 660


func crossing(f: int) -> String:
	match f:
		0,356:
			key(KEY_ALT,true,KEY_LOCATION_LEFT)
			press(KEY_W)
		98,478: press(KEY_W)
		211,596: key(KEY_ALT,false,KEY_LOCATION_LEFT)
		216,599: key(KEY_V,true)
		255,627: key(KEY_V,false)
	if f>=263 and f<334:
		aim(PI,.2)
	if f<98:
		return "launch"
	if f<205:
		return "low swing"
	if f<263:
		return "landing"
	if f<356:
		return "turn"
	if f<478:
		return "reverse"
	return "home swing"
