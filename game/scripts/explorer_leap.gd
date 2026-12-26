extends RefCounted
## A short push, a driving knee and an open, weightless apex. The air
## jump changes leading sides and throws the opposite fist overhead.

const Climber := preload("res://scripts/climber.gd")
const IK := preload("res://scripts/explorer_ik.gd")
const Jump := Climber.Jump

var weight := .0
var tuck := .0
var drive := .0
var reach := .0
var side := 1.
var second := .0
var recoil := Vector3.ZERO
var shock := .0
var attack := 1.
var stride := .0
var bank := .0
var forward := .0
var fall := .0
var _kind := Jump.GROUND
var _age := INF
var _onset := INF
var _impact := INF
var _normal := Vector3.ZERO
var _point := Vector3.ZERO
var _force := .0
var _sweep := KinematicCollision3D.new()


func reset():
	_age = INF
	_onset = INF
	_impact = INF
	weight = .0
	tuck = .0
	drive = .0
	reach = .0
	recoil = Vector3.ZERO
	shock = .0
	attack = 1.
	stride = .0
	bank = .0
	forward = .0
	fall = .0


func launch(kind: int):
	_kind = kind
	_onset = .0
	# On an immediate second press, unwind the raised arm before switching
	# sides. The push itself has already happened on the input tick.
	_age = -.085*maxf(.56*weight,maxf(tuck,reach))


func contact(point: Vector3, normal: Vector3, speed: float):
	# The landing spring owns walkable surfaces.
	if normal.y>=.707:
		return
	_impact = .0
	_normal = normal
	_point = point
	_force = smoothstep(3.5,18.,speed)


func stop_fist(body: Transform3D, shoulder: Vector3, arm: Basis, fore: Basis,
		upper: float, lower: float, actor: Climber, ahead: float) -> Array[Basis]:
	# The fist can outrun the capsule on the collision frame. Catch it at
	# the contact plane and fold the elbow out while the chest recoils.
	var normal := _normal
	var offset := -arm.y*upper-fore.y*lower
	var wrist := body*(shoulder+offset)
	var depth := normal.dot(_point-wrist)+.09 if shock>.0 else .0
	# A rival can pull the fist across a second face of the same bough.
	# Start folding one tick early but give the current wall priority.
	if depth<=.0 and ahead>.0 and actor.test_move(actor.global_transform,actor.velocity*ahead,_sweep):
		normal = _sweep.get_normal()
		if normal.y<.707:
			depth = .5*(normal.dot(_sweep.get_position()-wrist-_sweep.get_travel())+.09)
	if depth<=.0:
		return [arm,fore]
	offset += body.basis.inverse()*normal*depth
	var mid := IK.bend(offset,Vector3(1.,-.57,.46),upper,lower)
	arm = Basis(Quaternion(-arm.y,mid.normalized()))*arm
	fore = Basis(Quaternion(-fore.y,(offset-mid).normalized()))*fore
	return [arm,fore]


func follow(actor: Climber, frame: Basis, lead: int, plant: float, dt: float):
	if _impact<.27:
		_impact += dt
		shock = _force*smoothstep(.0,.062,_impact)*(1.-smoothstep(.072,.26,_impact))
		recoil = frame.inverse()*_normal*shock
	# Newer movement takes priority, even during the previous dash's cooldown.
	var newer := _onset+.5*dt<Climber.DASH_PERIOD-actor.dash_cooldown
	attack = .0 if newer else 1.-shock
	_onset += dt
	var clear := not actor.grounded and not actor.hooked and actor.grip.mode==Climber.SurfaceGrip.Mode.FREE
	var local := frame.inverse()*actor.velocity
	var moving := smoothstep(1.5,11.,Vector2(local.x,local.z).length())
	var away := (1.-shock) if clear else .0
	stride = lerpf(stride,moving*away,1.-exp(-12.*dt))
	bank = lerpf(bank,clampf(local.x*.09,-1.,1.)*away,1.-exp(-10.*dt))
	forward = lerpf(forward,clampf(-local.z*.12,-.52,1.),1.-exp(-11.*dt))
	fall = lerpf(fall,smoothstep(.0,11.,-local.y),1.-exp(-17.*dt))
	if _age==INF:
		return
	if _age<.0:
		var left := 1.-minf(1.,dt/-_age)
		weight *= left
		tuck *= left
		drive *= left
		reach *= left
		_age = minf(.0,_age+dt)
		return
	if _age==.0:
		second = float(_kind==Jump.AIR)
		side = (lead*2.-1.)*(1.-2.*second)
	_age += dt
	var open := (1.-plant)*(1.-shock) if clear and newer else .0
	var target := open*(1.-smoothstep(.39,.73,_age))
	weight = move_toward(weight,target,dt*10.)
	if weight<=.0 and (_age>.12 or not clear or not newer):
		_age = INF
	tuck = (1.-smoothstep(.033,.138,_age))*weight
	drive = smoothstep(.048,.177,_age)*(1.-smoothstep(.195,.431,_age))*weight
	reach = smoothstep(.025,.193,_age)*(1.-smoothstep(.236,.486,_age))*weight


func shift() -> Vector3:
	return Vector3(.038*side*drive,-.106*tuck+.034*drive,.031*tuck-.06*drive)+recoil*.123


func pelvis() -> Vector3:
	return Vector3(-.17*tuck+.079*drive,side*(.247*drive-.12*tuck),.14*side*drive)


func shoulders() -> Vector3:
	var lean := -.25*tuck+.095*drive+.30*recoil.z+.26*recoil.y
	var twist := side*(.24*tuck-(.39+.27*second)*drive)
	var tilt := -side*(.13+.104*second)*drive-.28*recoil.x
	return Vector3(lean,twist,tilt)


func foot(ankle: Vector3, s: float) -> Vector3:
	var front := s==side
	var knee := Vector3(.242*s,.536,-.142) if front else Vector3(.212*s,.322,.275)
	var load := Vector3(.26*s,.51+.18*second,-.05) if front else Vector3(.21*s,.15+.38*second,.33)
	var kick := Vector3(.271*s,.674,-.337) if front else Vector3(.22*s,.32,.49)
	if second>.0:
		kick = Vector3(.307*s,.739,-.505) if front else Vector3(.295*s,.205,.358)
	return ankle.lerp(knee,weight).lerp(load,tuck).lerp(kick,drive)


func pitch(flex: float, s: float) -> float:
	return lerpf(flex,-.19 if s==side else -1.04,drive)


func upper(start: Vector3, s: float) -> Vector3:
	var rising := s!=side
	var behind := Vector3(-.88,-.10*s,.48*s)
	var thrust := Vector3(.85+1.28*second,.12*s,(.43+.26*second)*s) if rising else Vector3(-1.06,.0,.82*s)
	var balance := Vector3(-.31+.16*s,-.04*s,(1.32+.21*s*side)*s)
	return start.lerp(balance,.73*weight).lerp(behind,tuck).lerp(thrust,reach)


func forearm(start: Vector3, s: float) -> Vector3:
	var bend := 1.29-.61*second if s!=side else .51
	var e := start.lerp(Vector3(1.33,.08*s,-.09*s),tuck)
	return e.lerp(Vector3(bend,.06*s,-.18*s),reach)
