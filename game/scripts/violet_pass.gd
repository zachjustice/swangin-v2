extends "res://scripts/playback.gd"

const FRAMES := 690


func overlook():
	for i in 58:
		await root.get_tree().physics_frame


func crossing(f: int) -> String:
	match f:
		0,356:
			key(KEY_ALT,true,KEY_LOCATION_LEFT)
			press(KEY_W)
		98,478: press(KEY_W)
		211,596: key(KEY_ALT,false,KEY_LOCATION_LEFT)
		216,599: key(KEY_V,true)
		255,643: key(KEY_V,false)
		270: press(KEY_2)
	line_burst(2,f,7,76,96,.0,.0)
	line_burst(1,f,101,191,209,.0,-.07)
	if f>=263 and f<277:
		aim(PI,.2)
	line_burst(3,f,277,329,355,PI,.2)
	line_burst(3,f,362,401,402,PI,.2)
	line_burst(2,f,403,462,475,PI,.2)
	line_burst(2,f,482,567,593,PI,.0)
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
