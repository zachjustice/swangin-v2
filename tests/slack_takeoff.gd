extends "./swing_poses.gd"
## crossing --late-return, optionally --recast or --after-release.

const TOE := Vector3(0,-.097,-.182)
var takeoff := 540 if "--after-release" in args else 520
var recast := "--recast" in args
var boots := {}


func _input_tick(f: int):
	super(f)
	if f==takeoff:
		pad.press(KEY_E if recast else KEY_SPACE)


func _observe(f: int):
	if f<takeoff:
		super(f)
		if f<takeoff-1:
			return
	elif f==takeoff:
		_expect(not hero.grounded and hero.hooked==recast,"missed takeoff")
	if failed or f>takeoff+12:
		return
	_rope(f)
	for key in [&"BootL",&"BootR"]:
		var boot := _joint(key)
		var last: Transform3D = boots.get(key,boot)
		var angle := last.basis.get_rotation_quaternion().angle_to(boot.basis.get_rotation_quaternion())
		_expect(angle<deg_to_rad(32.),"%s flipped at %d"%[key,f])
		_expect((last*TOE).distance_to(boot*TOE)<.23,"%s toe jumped at %d"%[key,f])
		boots[key] = boot
	if f==takeoff+12 and not failed:
		print("Slack takeoff passed at ",takeoff)
