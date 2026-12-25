extends RefCounted
## Pin the loaded sole in world space until toe-off or a turn.

var yaw := .0
var _side: float
var _mark := Vector3.INF
var _heading := .0
var _pitch := .0
var _weight := .0
var _step := .0
var _remaining := .0


func _init(side: float):
	_side = side


func reset():
	_remaining = .0
	_weight = .0
	_step = .0
	_mark = Vector3.INF


func steer(path: Vector3, local: Vector3, speed: float) -> Vector3:
	var toward := local/speed
	var turn := smoothstep(.006,.054,1.+toward.z)*smoothstep(.6,3.7,speed)
	if turn>0.:
		var stride := Vector3(_side*.148,path.y,-toward.z*path.z+.217*toward.x*_side)
		stride.x += _side*clampf(-1.87*toward.x*_side*path.z,-.073,.244)
		stride.x = lerpf(stride.x,_side*.153,smoothstep(.151,.285,path.y))
		stride.y += .054*smoothstep(.0,.4,absf(toward.x))*smoothstep(-.39,.2,toward.z)
		stride.z = clampf(stride.z,-.36,.38)
		return path.lerp(stride,turn)
	return path


func place(body: Transform3D, ankle: Vector3, angles: Vector3, speed: float,
		other: RefCounted, rest: Vector3, elapsed: float, dt: float) -> Vector3:
	yaw = angles.y
	var heading := atan2(body.basis.z.x,body.basis.z.z)
	_remaining = .45 if speed>.08 or elapsed<.01 else maxf(.0,_remaining-dt)
	if _remaining<=.0:
		_mark = body*ankle
		_weight = 1.
		_heading = heading+yaw
		_pitch = angles.x
		_step = .0
		return ankle
	var desired := ankle
	# Bring the free foot under its hip while braking.
	if speed<3.6 and elapsed>.137 and _weight<.5 and other._weight>.6:
		var draw := (1.-smoothstep(.3,3.6,speed))*smoothstep(.114,.156,ankle.y)
		ankle.x = lerpf(ankle.x,rest.x,draw)
		ankle.z = lerpf(ankle.z,rest.z,draw)
	var pitch := angles.x
	var toe := Vector3(0,-.102,-.148).rotated(Vector3.RIGHT,pitch)
	var heel := Vector3(0,-.106,.045).rotated(Vector3.RIGHT,pitch)
	var sole := toe if toe.y<heel.y else heel
	var gap := ankle.y+sole.y
	if _mark.is_finite() and _weight>.0:
		var hold := _weight*(1.-smoothstep(.026,.112,gap))
		var twist := clampf(angle_difference(heading+yaw,_heading),-.50,.50)
		yaw += twist*hold
		# Pivot about the toe as the heel lifts.
		var old := sole.rotated(Vector3.RIGHT,_pitch-pitch).rotated(Vector3.UP,_heading)
		var fixed := body.inverse()*(_mark+old)-sole.rotated(Vector3.UP,yaw)
		fixed.y = ankle.y
		var distance := fixed.distance_to(ankle)
		# Step once the opposite leg bears weight.
		if _step==0 and hold>.7 and speed<.56 and distance>.083 and other._weight>.7 and other._step==0:
			_step = .001
		if _step>0:
			_step = minf(1.,_step+dt*6.9)
			hold *= 1.-smoothstep(.0,1.,_step)
			ankle.y = maxf(ankle.y,.108+.061*sin(PI*_step))
			fixed.y = ankle.y
			if _step>=1. or speed>1.:
				_step = .0
		elif speed<.56 and distance<.083:
			hold *= .855
			yaw = lerp_angle(angles.y,yaw,.855)
		# Lift off before the knee locks.
		if pitch<0 and speed>2.:
			var extension := maxf(fixed.z-.343,absf(fixed.x)-.411)
			ankle.y += .044*hold*smoothstep(.0,.119,extension)
			fixed.y = ankle.y
		fixed.x = _side*clampf(fixed.x*_side,.039,.432)
		fixed.z = clampf(fixed.z,-.39,.36)
		ankle = ankle.lerp(fixed,hold)
	else:
		_step = .0
	if _mark.is_finite():
		var prior := body.inverse()*_mark
		prior.y = ankle.y
		var rate := lerpf(.173,.288,smoothstep(2.,11.,speed))
		ankle = prior.move_toward(ankle,rate*60.*dt)
		ankle.x = _side*maxf(.039,_side*ankle.x)
		var turn := angle_difference(_heading,heading+yaw)
		yaw += clampf(turn,-19.*dt,19.*dt)-turn
	if _remaining<.145:
		var strength := smoothstep(.0,.145,_remaining)
		yaw = lerpf(angles.y,yaw,strength)
		ankle = desired.lerp(ankle,strength)
	_mark = body*ankle
	_pitch = pitch
	_heading = heading+yaw
	_weight = 1.-smoothstep(.025,.044,gap)
	return ankle
