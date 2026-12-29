extends RefCounted

const Climber := preload("res://scripts/climber.gd")

var weight := .0
var dive := .0
var flail := .0
var bank := .0
var rush := .0
var reach := .0
var look := .0
var hip := Vector3.ZERO
var shoulders := Vector3.ZERO
var _age := .0
var _fall := .0
var _carry := .0
var _rise := .0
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
	reach = .0
	_age = .0
	_fall = .0
	_carry = .0
	rush = .0
	_rise = .0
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
		_age = .0
		weight = move_toward(weight,.0,dt*(8.-3.1*dive))
		if weight==.0:
			reset()
		return
	var travel := frame.inverse()*actor.velocity
	var planar := Vector2(travel.x,travel.z).length()
	var falling := not (diving or actor.air_braking) and travel.y<.0
	var carry := smoothstep(3.,15.,planar)
	var speed := smoothstep(10.,24.,planar)
	if _age==.0:
		_carry = carry
		rush = speed
		_rise = smoothstep(2.,14.,travel.y) if released else .0
	_carry = lerpf(_carry,carry,1.-exp(-8.*dt))
	rush = lerpf(rush,speed,1.-exp(-9.*dt))
	_age += dt
	_fall = _fall+dt if falling else .0
	if diving:
		dive = maxf(dive,smoothstep(.0,1.,_fold))
	var open := 1. if released else rush
	var spread := smoothstep(.38-.23*open,.72-.23*open-.089*rush,_age)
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
	var stream := smoothstep(.45,9.,-travel.y)*smoothstep(.01,.30,_fall)*_carry
	_glide = lerpf(_glide,.34*stream*(1.-busy),1.-exp(-12.*dt))
	_lead = 2.*lead-1.
	_drag = 1. if released else _lead
	bank = lerpf(bank,clampf(travel.x*.091,-1.,1.),1.-exp(-9.*dt))
	if diving or busy==.0 or _fold==.0:
		_sink = lerpf(_sink,smoothstep(1.,12.,-travel.y),1.-exp(-13.*dt))
	flail = move_toward(flail,smoothstep(.47,1.03,_fall)*_sink,dt*4.)
	var coast := 1.-smoothstep(.06,.72,minf(_fall,_age-.34))
	reach = maxf(rush,.72*_rise)*coast*(1.-dive)
	_pose()


func _pose():
	_beat = _age*6.2+.59*sin(_age*3.1)
	var swing := sin(_age*3.65)
	var roll := bank*.31+.11*_lead*swing+.16*flail*sin(_beat)-.36*reach*_lead
	var twist := _lead*(.18+.095*cos(_age*4.8)+.11*reach)
	var lean := .11+.267*_sink+.24*_carry+.41*reach-.04*flail
	hip = Vector3(-lean,twist,.47*roll)
	shoulders = Vector3(-.13-.14*_sink-.16*_carry-.135*reach+.11*swing,-1.48*twist+.19*flail*cos(_beat),.77*roll)
	hip = hip.lerp(Vector3(-1.51-.54*_sink,-.07*bank,.39*bank),pitch_weight)
	shoulders = shoulders.lerp(Vector3(-.29,.27*bank+.035*swing,.32*bank+.063*swing),pitch_weight)
	look = lerpf(-.15-.32*_sink+.15*reach,-1.65,pitch_weight)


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
	var drift := Vector3(.20*s,.253+.084*kick+.087*s*_lead,.04+.125*_sink-.172*s*_lead+.089*kick)
	foot = drift.lerp(foot,_carry)
	if reach>.0:
		var lead := Vector3(.23*s,.5+.068*kick,.12+.07*kick)
		var back := Vector3(.25*s,.807+.085*kick,.781+.054*kick)
		foot = foot.lerp(lead if front else back,reach)
	var trail := Vector3(.22*s,1.07+.43*_sink+.057*s,.61+.047*s)
	trail += Vector3(0,-.63,.68)*(1.-weight)
	return foot.lerp(trail,smoothstep(.09,1.,pitch_weight))


func pitch(s: float) -> float:
	var toe := -.83-.21*_sink+.18*cos(_age*4.4+s)
	toe -= reach*(.64-.41*s*_lead)
	return lerpf(toe,-2.44-.09*s,pitch_weight)


func extend(arm: Basis, s: float, fore: bool) -> Basis:
	var rise := .28+.32*_rise+.14*sin(_age*5.7)-.51*_sink
	var aim: Vector3
	if s!=_lead:
		aim = Vector3(s*.52,rise+.21,-.91) if fore else Vector3(s*.64,rise,-.94)
	else:
		aim = Vector3(s*.89,-.12+.23*_sink,.42) if fore else Vector3(s*.87,-.53,.67)
	var direction := (-arm.y).slerp(aim.normalized(),weight*reach)
	return Basis(Quaternion(-arm.y,direction.normalized()))*arm


func upper(s: float) -> Vector3:
	var beat := _beat+s*(1.53+.42*sin(_age*3.41))
	var sweep := .22*sin(_age*3.5+s)+.44*flail*sin(beat)
	var open := 1.27+.17*s*_lead+.28*_sink+.39*flail*cos(beat)
	open += (1.-_carry)*(.31+.17*cos(beat))
	var arm := Vector3(-.27+.14*s+sweep,-.18*s,s*open+.22*bank)
	arm.x += (1.-_carry)*(.36+.23*cos(beat))
	var settle := (1.-_carry)*smoothstep(.45,1.,_fall)
	arm.z -= s*.31*settle
	if s==_lead:
		arm.y -= s*.69*settle*(1.-.42*flail)
	var tucked := Vector3(-.22+.13*s,-.13*s,.57*s+.25*bank+.09*sin(_age*3.7+s))
	return arm.lerp(tucked,smoothstep(.14,1.,pitch_weight))


func elbow(s: float) -> Vector3:
	var reach := .52+.14*cos(_age*3.2-s)+flail*(.21+.38*cos(_beat+.93*s))
	return Vector3(lerpf(reach,.26,pitch_weight),.11*s,-.11*s)
