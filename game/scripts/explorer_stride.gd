extends RefCounted
## The sole travels backwards at ground speed during support. A walk
## rolls heel to toe. At speed the heel folds up into a longer flight.

var phase := .15
var pace := .0
var sprint := .0
var toward := Vector3.FORWARD
var stop := .0
var arm_ahead := 1.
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
	_brake = .0


func follow(frame: Basis, travel: Vector3, grounded: bool, locked: bool, flight: float, dt: float):
	travel.y = .0
	var speed := travel.length()
	# Transfer weight into the extended leg on a sudden stop. Keep the
	# opposite arm ahead until the shoulders have settled over the feet.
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
			# Roll through the boot already ahead in the relaxed stance.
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
	_distance = maxf(.56,_speed/cadence)
	phase = fposmod(phase+dt*cadence*pace*(1.-flight),1.)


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
		# Keep the feet on their own sides during cuts. In reverse the
		# toes catch the deck first and the chest stays more upright.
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
