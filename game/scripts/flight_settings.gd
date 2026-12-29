extends RefCounted

enum { TITLE, LOW, HIGH, STEP, DEFAULT, UNIT, TIP }
const KNOBS := {
	"air_speed": ["AIR SPEED",.5,1.75,.05,1.,"%", "Speed while steering in a fall, relative to running."],
	"air_accel": ["AIR CONTROL",20.,100.,2.,54.," m/s²", "Higher values make turns and reversals quicker."],
	"brake_fall": ["BRAKED DESCENT",2.,12.,.5,5.," m/s", "How fast you sink while holding the air brake."],
	"brake_drag": ["BRAKE DRAG",.0,6.,.25,2.,"/s", "Higher drag slows sideways drift more quickly."],
	"brake_capacity": ["BRAKE TIME",5.,60.,5.,30.," s", "Time available on a full charge."],
	"brake_recharge": ["BRAKE RECHARGE",.25,3.,.25,1.,"×", "Seconds of charge restored per second of rest."],
	"climb_speed": ["CLIMB SPEED",1.,4.,.25,2.5,"×", "Climbing, moving along a ledge and pulling up."],
	"jump_height": ["JUMP HEIGHT",2.,4.,.25,3.25," m", "Peak of a running jump above the takeoff point."],
	"jump_distance": ["JUMP DISTANCE",8.,14.,.5,9.," m", "Tap jump at full speed on level ground to travel this far."],
	"path_time": ["LOOK AHEAD",.5,3.,.25,1.5," s", "How far ahead the flight path extends."],
	"current_path": ["FLIGHT PATH",0,1,1,true,"", "The mint line turns red before a collision."],
}

var air_speed: float
var air_accel: float
var brake_fall: float
var brake_drag: float
var brake_capacity: float
var brake_recharge: float
var climb_speed: float
var jump_height: float
var jump_distance: float
var path_time: float
var current_path: bool


func _init():
	reset()


func reset():
	for key in KNOBS:
		set(key,KNOBS[key][DEFAULT])


func label(key: String) -> String:
	var value: Variant = get(key)
	if value is bool:
		return "On" if value else "Off"
	var unit: String = KNOBS[key][UNIT]
	if unit=="%":
		return "%d%%"%roundi(value*100.)
	return String.num(value,2).trim_suffix(".0")+unit


func adjust(key: String, delta: int):
	var spec: Array = KNOBS[key]
	if spec[DEFAULT] is bool:
		set(key,not get(key))
	else:
		var step: float = spec[STEP]
		var next := snappedf(get(key)+delta*step,step)
		set(key,clampf(next,spec[LOW],spec[HIGH]))


func restore(config: ConfigFile):
	for key in KNOBS:
		var spec: Array = KNOBS[key]
		var value: Variant = config.get_value("movement",key,get(key))
		if spec[DEFAULT] is bool:
			if value is bool:
				set(key,value)
		elif (value is int or value is float) and is_finite(float(value)):
			set(key,snappedf(clampf(value,spec[LOW],spec[HIGH]),spec[STEP]))
