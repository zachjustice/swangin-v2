extends RefCounted
## Let a launch finish before opening the arms. Only an uninterrupted
## descent costs the ranger their balance, however long the ascent took.

const Climber := preload("res://scripts/climber.gd")

var weight := .0
var dive := .0
var flail := .0
var bank := .0
var hip := Vector3.ZERO
var shoulders := Vector3.ZERO
var _age := .0
var _fall := .0
var _fold := .0
var _sink := .0
var _beat := .0
var _lead := 1.


func reset():
	weight = .0
	dive = .0
	flail = .0
	bank = .0
	_age = .0
	_fall = .0
	_fold = .0
	_sink = .0


func follow(actor: Climber, frame: Basis, lead: int, released: bool, busy: float, dt: float):
	var free := not actor.grounded and not actor.hooked and not actor.dead \
			and actor.grip.mode==Climber.SurfaceGrip.Mode.FREE
	var diving := actor.diving
	if diving:
		_fold = move_toward(_fold,1.,dt*2.65)
	else:
		# A brake, dash or grab can fade the air pose before the
		# player releases dive. Unfold from the visible depth.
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
	# Keep the running arm drive over short gaps between branches.
	var spread := smoothstep(.15,.49,_age) if released else smoothstep(.38,.72,_age)
	spread = maxf(spread,smoothstep(.0,.55,_fold))
	weight = move_toward(weight,spread*(1.-busy),dt*(8.-3.1*dive))
	if weight==.0:
		flail = .0
		if not diving:
			_fold = .0
			dive = .0
		return
	if not diving:
		# The air pose can return after a short interruption. Limit
		# its contribution so the old dive cannot return with it.
		dive = minf(dive,_fold/weight)
	_lead = 2.*lead-1.
	var travel := frame.inverse()*actor.velocity
	bank = lerpf(bank,clampf(travel.x*.091,-1.,1.),1.-exp(-9.*dt))
	if diving or busy==.0 or _fold==.0:
		_sink = lerpf(_sink,smoothstep(1.,12.,-travel.y),1.-exp(-13.*dt))
	flail = move_toward(flail,smoothstep(.47,1.03,_fall)*_sink,dt*4.)
	# A second, slower beat varies the gaps between the recovery strokes.
	_beat = _age*6.2+.59*sin(_age*3.1)
	var swing := sin(_age*3.65)
	var roll := bank*.31+.11*_lead*swing+.16*flail*sin(_beat)
	var twist := _lead*(.18+.095*cos(_age*4.8))
	hip = Vector3(-.35-.31*_sink+.07*flail,twist,.47*roll)
	shoulders = Vector3(-.29-.14*_sink+.11*swing,-1.48*twist+.19*flail*cos(_beat),.77*roll)
	# Lead with the chest, then pull the heels and elbows into its wake.
	hip = hip.lerp(Vector3(-1.51-.54*_sink,-.07*bank,.39*bank),dive)
	shoulders = shoulders.lerp(Vector3(-.29,.27*bank+.035*swing,.32*bank+.063*swing),dive)


func ankle(s: float) -> Vector3:
	var front := s==_lead
	var paddle := sin(_beat*1.31+1.48*s)
	var kick := sin(_age*3.73+s)+1.31*flail*paddle
	var foot := Vector3(.275*s,.45+.085*kick,.006+.19*_sink+.11*kick) if front \
			else Vector3(.30*s,.58+.12*kick,.62+.061*kick)
	foot.x += s*(.079*_sink+.082*flail*cos(_beat+.6*s))
	# Let the trailing foot overtake the other, with a loose heel and pointed toes.
	var float_out := smoothstep(.41,.94,_age)
	var drag := .48+.19*sin(_age*3.54+1.41*s)+.16*flail*cos(_beat*1.43+s)
	foot.z = lerpf(foot.z,drag,float_out)
	foot.y += float_out*(.16+.08*sin(_age*3.08-s))
	var trail := Vector3(.22*s,1.07+.43*_sink+.057*s,.61+.047*s)
	# Sweep around the pelvis on a diving jump or brake. A straight
	# path to the leading foot would double the knee back on itself.
	trail += Vector3(0,-.63,.68)*(1.-weight)
	return foot.lerp(trail,smoothstep(.09,1.,dive))


func pitch(s: float) -> float:
	var toe := -.83-.21*_sink+.18*cos(_age*4.4+s)
	return lerpf(toe,-2.44-.09*s,dive)


func upper(s: float) -> Vector3:
	var beat := _beat+s*(1.53+.42*sin(_age*3.41))
	var sweep := .22*sin(_age*3.5+s)+.44*flail*sin(beat)
	var open := 1.27+.17*s*_lead+.28*_sink+.39*flail*cos(beat)
	var arm := Vector3(-.27+.14*s+sweep,-.18*s,s*open+.22*bank)
	var tucked := Vector3(-.22+.13*s,-.13*s,.57*s+.25*bank+.09*sin(_age*3.7+s))
	return arm.lerp(tucked,smoothstep(.14,1.,dive))


func elbow(s: float) -> Vector3:
	var reach := .52+.14*cos(_age*3.2-s)+flail*(.21+.38*cos(_beat+.93*s))
	return Vector3(lerpf(reach,.26,dive),.11*s,-.11*s)
