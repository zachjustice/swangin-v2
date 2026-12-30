extends RefCounted

const FOOT := [
	Vector3(.278,.115,-3), Vector3(-.025,.11,0), Vector3(-.435,.205,-35),
	Vector3(-.536,.292,-56), Vector3(-.532,.428,-76), Vector3(-.414,.565,-88),
	Vector3(-.247,.635,-83), Vector3(-.104,.576,-61), Vector3(.062,.46,-32),
	Vector3(.252,.425,-10), Vector3(.41,.324,6), Vector3(.465,.217,8),
]
const ARM := [
	Vector3(-39,36,22), Vector3(-3,88,20), Vector3(26,130,16),
	Vector3(42,151,13), Vector3(40,156,13), Vector3(22,137,16),
	Vector3(-6,101,20), Vector3(-40,55,24), Vector3(-68,12,24),
	Vector3(-83,-12,20), Vector3(-80,-18,20), Vector3(-67,-1,22),
]

var phase := .15
var pace := .0
var sprint := .0
var toward := Vector3.FORWARD
var stop := .0
var arm_ahead := 1.
var power := .0
var reach := .0
var pitch := .0
var twist := .0
var height := .0
var _stride := .0
var _push := .0
var _longest_hold := .0
var _launch := .0
var _side := 1.
var _aim := .0
var _extend := .0
var _heading := Vector3.FORWARD
var _speed := .0
var _distance := 1.
var _brake := .0


func reset():
	phase = .15
	pace = .0
	sprint = .0
	toward = Vector3.FORWARD
	_heading = Vector3.FORWARD
	_speed = .0
	_distance = 1.
	stop = .0
	arm_ahead = 1.
	_push = .0
	_longest_hold = .0
	power = .0
	reach = .0
	_stride = .0
	_aim = .0
	_brake = .0


func follow(frame: Basis, travel: Vector3, grounded: bool, locked: bool, flight: float, dt: float, body_scale := 1.):
	travel.y = .0
	var speed := travel.length()
	var check := smoothstep(.51,5.2,_speed-speed)*smoothstep(2.1,8.,_speed)
	if check>_brake and grounded and flight<.1:
		if _brake<.05:
			arm_ahead = 1. if swing(1.)>=.0 else -1.
		_brake = check
	var relax := 4.2 if grounded and speed<=_speed else 16.
	_brake = move_toward(_brake,.0,dt*relax)
	stop = lerpf(stop,_brake,1.-exp(-18.*dt))
	if grounded and speed>.1:
		var heading := -frame.z if locked else travel/speed
		if pace<.01:
			var local := frame.inverse()*heading
			phase = .064 if local.x<-.5 or local.z>.5 else .564
			_heading = heading
		else:
			_heading = _heading.lerp(heading,1.-exp(-22.*dt))
		toward = frame.inverse()*_heading
	_speed = lerpf(_speed,speed,1.-exp(-28.*dt))
	pace = lerpf(pace,smoothstep(.05,1.65,speed),1.-exp(-17.*dt))
	sprint = smoothstep(2.55,8.45,_speed)
	var cadence := minf(3.,.94+.227*minf(_speed,3.)+.118*maxf(.0,_speed-3.))
	cadence = lerpf(cadence,minf(2.35,cadence),power)
	_distance = maxf(.56,_speed/cadence)
	phase = fposmod(phase+dt*cadence*pace*(1.-flight)/body_scale,1.)
	if grounded:
		_stride = phase
		var accelerating := maxf(.0,speed-_speed)
		var target := smoothstep(3.6,8.6,speed+1.4*accelerating)*smoothstep(.68,.97,-toward.z)
		target *= 1.-stop if not locked and flight==.0 else .0
		_push = move_toward(_push,target,dt*14.)
	else:
		_push = minf(_push,smoothstep(4.,8.,_speed))


func bound(air: float, hold: float, free: float, aim: Vector3):
	if air==.0:
		_aim = smoothstep(.025,.24,aim.y)*smoothstep(.41,.76,-aim.z)
		_longest_hold = .0
	_longest_hold = maxf(_longest_hold,hold)
	var glide := maxf(.0,air-hold)
	var fade := lerpf(.078,.36,_aim)
	_extend = smoothstep(.20,.36,glide)*_aim
	power = _push*free*(1.-smoothstep(fade,fade+.21,glide))
	power *= 1.-smoothstep(.078,.175,_longest_hold)
	_launch = smoothstep(.0,.084,air)
	reach = smoothstep(.014,.177,air)*_aim
	if power<=.0:
		return
	var step := TAU*_stride
	_side = 1. if sin(step+.29)>.0 else -1.
	height = lerpf(-.059-.036*cos(2.*step-1.21),.034,_launch)-.068*reach-.022*_extend
	pitch = lerpf(deg_to_rad(30.),.58,_launch)+.183*reach+.069*_extend
	twist = lerpf(-.51*sin(step-.14),-.48*_side,_launch)
	twist = lerpf(twist,.15,reach)


func jump_lead(fallback: int) -> int:
	return int(_side>.0) if power>.5 else fallback


func _sample(path: Array, i: int) -> Vector3:
	var t := fposmod(_stride+.5*i,1.)*path.size()
	var k := floori(t)
	return path[k].cubic_interpolate(path[(k+1)%path.size()],path[k-1],path[(k+2)%path.size()],t-k)


func running_arm(i: int) -> Vector3:
	var arm := _sample(ARM,i)
	arm = arm.lerp(Vector3(114,145,9) if (2*i-1)!=_side else Vector3(-73,-28,18),_launch)
	var sweep := Vector3(103,131,18) if i==1 else Vector3(62,107,20)
	arm = arm.lerp(sweep,reach)
	arm = arm.lerp(Vector3(99,115,14) if i==1 else Vector3(77,106,16),_extend)
	return arm*(PI/180.)


func running_foot(i: int) -> Vector3:
	var foot := _sample(FOOT,i)
	var lead := _side*(2*i-1)
	foot = foot.lerp(Vector3(.29,.52,-8) if lead>.0 else Vector3(-.49,.37,-59),_launch)
	var trail := Vector3(-.47+(.16+.045*_extend)*lead,.38-.07*lead-.07*_extend,-52)
	foot = foot.lerp(trail,reach)
	foot.z = deg_to_rad(foot.z)
	foot.y = maxf(foot.y,.107+maxf(.061*foot.z,-.13*foot.z))
	return foot


func boot(i: int, tilt: float, warning: float) -> Vector4:
	var s := float(i*2-1)
	var p := fposmod(phase+.5*i,1.)
	var span := minf(.812,_distance*.495)
	var stance := span/_distance
	var heel := .137+.038*sprint
	var roll := .293+.158*sprint
	var path := Vector3(.128*s,.107,.0)
	var pitch := .0
	if p<stance:
		var t := p/stance
		path.z = (t-.5)*span
		pitch = heel*(1.-smoothstep(.0,.31,t))-roll*smoothstep(.61,1.,t)
		path.y += maxf(.081*pitch,-.187*pitch)
	else:
		var t := (p-stance)/(1.-stance)
		path = Vector3(.128*s,.107+.187*roll,.5*span).bezier_interpolate(
			Vector3(.159*s,.25+.536*sprint,.59+.08*sprint),
			Vector3(.151*s,.211+.207*sprint,-.685-.18*sprint),
			Vector3(.128*s,.107+.081*heel,-.5*span),t)
		pitch = lerpf(-roll,heel,t)-(.226+.766*sprint)*sin(TAU*.72*t)*sin(PI*t)
	if toward.z>-.999:
		var side := absf(toward.x)
		var back := maxf(.0,toward.z)
		path.x += .035*s*side-s*clampf(.81*toward.x*s*path.z,-.175,.093)
		path.z = -toward.z*path.z+.082*toward.x*s
		path.y = .107+(path.y-.107)*(1.-.43*side-.21*back)
		pitch *= 1.-.55*side-1.52*back
		path.y = maxf(path.y,.107+maxf(.081*pitch,-.187*pitch))
	return Vector4(path.x,path.y,path.z,tilt+pace*pitch*(1.-warning))


func drive() -> float:
	return -toward.z*cos(TAU*phase+.33+.52*sprint)


func swing(s: float) -> float:
	return s*(-toward.z*cos(TAU*phase+.19+.49*sprint)+.39*toward.x*sin(TAU*phase))


func upper(s: float, pump: float) -> Vector3:
	return Vector3(-.166-.168*sprint+(.54+.495*sprint)*pump,-s*.11,
			s*(.212+.103*sprint-.068*pump+.114*absf(toward.x)))


func elbow(s: float, pump: float) -> Vector3:
	var bend := .53+.925*sprint+(.125+.143*sprint)*pump
	return Vector3(bend-.091*s*sin(TAU*phase),.033*s,-.108*s)
