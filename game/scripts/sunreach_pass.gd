extends "res://scripts/playback.gd"

const FRAMES := 722
var goal := Vector2.ZERO
var turn := 0


func _view(yaw: float, pitch: float, duration: int):
	goal = Vector2(deg_to_rad(yaw),deg_to_rad(pitch))
	turn = duration


func circuit(f: int) -> String:
	match f:
		4: key(KEY_ALT,true,KEY_LOCATION_LEFT)
		9,99,205,458,565: press(KEY_W)
		220: _view(-26.,8.,45)
		275: press(KEY_D)
		290: _view(-78.,8.,35)
		329: _view(-156.,7.,59)
		391: _view(-206.,10.,60)
		489: press(KEY_C)
		635: key(KEY_ALT,false,KEY_LOCATION_LEFT)
		648: press(KEY_V)
		654: key(KEY_A,true)
		670: key(KEY_A,false)
	if turn>0:
		var camera = world.camera
		var delta := Vector2(wrapf(camera.control_heading()-goal.x,-PI,PI),camera.pitch-goal.y)
		move(delta/(.00244*float(turn)))
		turn -= 1
	if f<99:
		return "launch"
	if f<212:
		return "trunk pass"
	if f<290:
		return "over the lip"
	if f<383:
		return "in the leaves"
	if f<458:
		return "open sky"
	if f<635:
		return "return"
	return "touchdown"
