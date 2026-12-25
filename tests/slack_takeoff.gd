extends "./swing_poses.gd"
## crossing --late-return jumps with Space. Use --after-release for a later
## jump, --recast for Alt+E or --dash for Shift.

const TOE := Vector3(0,-.097,-.182)
var takeoff := 540 if "--after-release" in args else 520
var recast := "--recast" in args
var dash := "--dash" in args
var boots := {}


func _input_tick(f: int):
	super(f)
	if f==takeoff:
		_expect(int(recast)+int(dash)+int(takeoff==540)<=1,"choose one takeoff")
		pad.press(KEY_E if recast else (KEY_SHIFT if dash else KEY_SPACE))


func _observe(f: int):
	if failed or f>takeoff+12:
		return
	if f<takeoff:
		super(f)
		if f<takeoff-1:
			return
	else:
		var run := world.session
		var attached := recast or dash
		_expect(dashes==int(dash),"unexpected dash count")
		_expect(hero.hooked==attached and run.quick_hook==attached,"unexpected line state at %d"%f)
		if recast and f==takeoff:
			_expect(hero.anchor.distance_to(held_anchor)>1.,"missed Alt+E transfer")
			held_anchor = hero.anchor
		if attached:
			_expect(run.quick_key==(KEY_E if recast else KEY_W)
					and hero.anchor==held_anchor,"grip changed at %d"%f)
		elif f==takeoff:
			_expect(hero.velocity.y>8.,"missed Space jump")
	# Shift pushes off the bark one tick after the dash signal.
	if f==takeoff+int(dash):
		_expect(not hero.grounded,"missed takeoff")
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
