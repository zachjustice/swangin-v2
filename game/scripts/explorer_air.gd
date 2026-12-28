extends RefCounted

const Climber := preload("res://scripts/climber.gd")

var weight := .0
var dive := .0
var flail := .0
var bank := .0
var hip := Vector3.ZERO
var shoulders := Vector3.ZERO
var _age := .0
var _fall := .0
var _glide := .0
var pitch_weight: float:
	get:
		return dive+(1.-dive)*_glide
var _fold := .0
var _sink := .0
var _beat := .0
var _lead := 1.
var _drag := 1.


func reset():
	weight = .0
	dive = .0
	flail = .0
	bank = .0
	_age = .0
	_fall = .0
	_glide = .0
	_fold = .0
	_sink = .0


func follow(actor: Climber, frame: Basis, lead: int, released: bool, busy: float, dt: float):
	var free := not actor.grounded and not actor.hooked and not actor.dead \
			and actor.grip.mode==Climber.SurfaceGrip.Mode.FREE
	var diving := actor.diving
	if diving:
		_fold = move_toward(_fold,1.,dt*2.65)
	else:
		_fold = move_toward(weight*dive,.0,dt*4.9)
	if not free:
		_fall = .0
		weight = move_toward(weight,.0,dt*(8.-3.1*dive))
		if weight==.0:
			reset()
		return
	var falling := not (diving or actor.air_braking) and actor.velocity.y<.0
	_age += dt
	_fall = _fall+dt if falling else .0
	if diving:
		dive = maxf(dive,smoothstep(.0,1.,_fold))
	var spread := smoothstep(.15,.49,_age) if released else smoothstep(.38,.72,_age)
	spread = maxf(spread,smoothstep(.0,.55,_fold))
	weight = move_toward(weight,spread*(1.-busy),dt*(8.-3.1*dive))
	if weight==.0:
		_glide = .0
		flail = .0
		if not diving:
			_fold = .0
			dive = .0
		return
	if not diving:
		dive = minf(dive,_fold/weight)
	var stream := smoothstep(.45,9.,-actor.velocity.y)*smoothstep(.01,.30,_fall)
	_glide = lerpf(_glide,.34*stream*(1.-busy),1.-exp(-12.*dt))
	_lead = 2.*lead-1.
	_drag = 1. if released else _lead
	var travel := frame.inverse()*actor.velocity
	bank = lerpf(bank,clampf(travel.x*.091,-1.,1.),1.-exp(-9.*dt))
	if diving or busy==.0 or _fold==.0:
		_sink = lerpf(_sink,smoothstep(1.,12.,-travel.y),1.-exp(-13.*dt))
	flail = move_toward(flail,smoothstep(.47,1.03,_fall)*_sink,dt*4.)
	_beat = _age*6.2+.59*sin(_age*3.1)
	var swing := sin(_age*3.65)
	var roll := bank*.31+.11*_lead*swing+.16*flail*sin(_beat)
	var twist := _lead*(.18+.095*cos(_age*4.8))
	hip = Vector3(-.35-.31*_sink+.07*flail,twist,.47*roll)
	shoulders = Vector3(-.29-.14*_sink+.11*swing,-1.48*twist+.19*flail*cos(_beat),.77*roll)
	hip = hip.lerp(Vector3(-1.51-.54*_sink,-.07*bank,.39*bank),pitch_weight)
	shoulders = shoulders.lerp(Vector3(-.29,.27*bank+.035*swing,.32*bank+.063*swing),pitch_weight)


func ankle(s: float) -> Vector3:
	var front := s==_lead
	var paddle := sin(_beat*1.31+1.48*s)
	var kick := sin(_age*3.73+s)+1.31*flail*paddle
	var foot := Vector3(.275*s,.45+.085*kick,.006+.19*_sink+.11*kick) if front \
			else Vector3(.30*s,.58+.12*kick,.62+.061*kick)
	foot.x += s*(.079*_sink+.082*flail*cos(_beat+.6*s))
	var float_out := smoothstep(.41,.94,_age)
	var drag := .48+.19*sin(_age*3.54+1.41*s*_drag)+.24*flail*cos(_beat*1.43+s)
	foot.z = lerpf(foot.z,drag,float_out)
	foot.y += float_out*(.16+.08*sin(_age*3.08-s))
	var stretch := smoothstep(.0,.34,_glide)*(1.-dive)
	foot.z += stretch*(.23+.09*sin(_age*3.73+s))
	foot.y += stretch*(.11+.105*s*_lead)
	var trail := Vector3(.22*s,1.07+.43*_sink+.057*s,.61+.047*s)
	trail += Vector3(0,-.63,.68)*(1.-weight)
	return foot.lerp(trail,smoothstep(.09,1.,pitch_weight))


func pitch(s: float) -> float:
	var toe := -.83-.21*_sink+.18*cos(_age*4.4+s)
	return lerpf(toe,-2.44-.09*s,pitch_weight)


func upper(s: float) -> Vector3:
	var beat := _beat+s*(1.53+.42*sin(_age*3.41))
	var sweep := .22*sin(_age*3.5+s)+.44*flail*sin(beat)
	var open := 1.27+.17*s*_lead+.28*_sink+.39*flail*cos(beat)
	var arm := Vector3(-.27+.14*s+sweep,-.18*s,s*open+.22*bank)
	var tucked := Vector3(-.22+.13*s,-.13*s,.57*s+.25*bank+.09*sin(_age*3.7+s))
	return arm.lerp(tucked,smoothstep(.14,1.,pitch_weight))


func elbow(s: float) -> Vector3:
	var reach := .52+.14*cos(_age*3.2-s)+flail*(.21+.38*cos(_beat+.93*s))
	return Vector3(lerpf(reach,.26,pitch_weight),.11*s,-.11*s)
