extends RefCounted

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
var compress := .0
var spring := Vector3.ZERO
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
var _push_side := .0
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
	compress = .0
	spring = Vector3.ZERO
	shock = .0
	attack = 1.
	stride = .0
	bank = .0
	forward = .0
	fall = .0


func launch(kind: int, support := .0):
	_kind = kind
	_push_side = support
	_onset = .0
	_age = -.085*maxf(.56*weight,maxf(tuck,reach))


func wall_jump() -> bool:
	return _kind==Jump.WALL and weight>.0


func contact(point: Vector3, normal: Vector3, speed: float):
	if normal.y>=.707:
		return
	_impact = .0
	_normal = normal
	_point = point
	_force = smoothstep(3.5,19.,speed)


func _absorb(frame: Basis, dt: float):
	_impact += dt
	var normal := frame.inverse()*_normal
	shock = _force*smoothstep(.0,.055,_impact)*(1.-smoothstep(.082,.27,_impact))
	compress = shock*(1.-smoothstep(.06,.16,_impact))
	var rebound := _force*smoothstep(.045,.132,_impact)*(1.-smoothstep(.14,.35,_impact))
	recoil = normal*shock
	spring = normal*rebound


func deflection() -> Vector3:
	return recoil*.097+spring*.072+Vector3.DOWN*(.126*compress+.029*shock)


func fold() -> Vector3:
	return Vector3(-.29*compress+.41*spring.z+.22*recoil.y,.23*recoil.x-.19*recoil.z,
			-.36*recoil.x+.16*recoil.z)


func stop_fist(body: Transform3D, shoulder: Vector3, arm: Basis, fore: Basis,
		upper: float, lower: float, actor: Climber, ahead: float) -> Array[Basis]:
	var normal := _normal
	var offset := -arm.y*upper-fore.y*lower
	var wrist := body*(shoulder+offset)
	var depth := normal.dot(_point-wrist)/actor.body_scale+.113 if shock>.0 else .0
	if depth<=.0 and actor.test_move(actor.global_transform,actor.velocity*ahead,_sweep):
		normal = _sweep.get_normal()
		if normal.y<.707:
			var arrival := _sweep.get_travel().length()/maxf(.01,actor.velocity.length())
			depth = (1.-smoothstep(.0,ahead,arrival))*(normal.dot(_sweep.get_position()-wrist-_sweep.get_travel())/actor.body_scale+.09)
	if depth<=.0:
		return [arm,fore]
	var face := body.basis.inverse()*normal*actor.body_scale
	offset += face*depth
	var give := smoothstep(.0,.21,depth)
	var outer := Vector3.RIGHT.slide(face)
	offset += outer*maxf(.0,.245-shoulder.x-offset.x)*give
	offset.y -= .077*give
	var mid := IK.bend(offset,Vector3(1.,-.57,.46),upper,lower)
	arm = Basis(Quaternion(-arm.y,mid.normalized()))*arm
	fore = Basis(Quaternion(-fore.y,(offset-mid).normalized()))*fore
	return [arm,fore]


func follow(actor: Climber, frame: Basis, lead: int, plant: float, dt: float):
	if _impact<.35:
		_absorb(frame,dt)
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
		side = -_push_side if _push_side!=.0 else (lead*2.-1.)*(1.-2.*second)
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
	if _kind==Jump.WALL:
		return Vector3(.049*side*drive,-.078*tuck+.059*drive,-.082*tuck+.038*drive)
	return Vector3(.038*side*drive,-.106*tuck+.034*drive,.031*tuck-.06*drive)


func pelvis() -> Vector3:
	if _kind==Jump.WALL:
		return Vector3(.19*drive,.29*side*drive,.09*side*drive)
	return Vector3(-.17*tuck+.079*drive,side*(.247*drive-.12*tuck),.14*side*drive)


func shoulders() -> Vector3:
	if _kind==Jump.WALL:
		return Vector3(-.12*tuck+.29*drive,.32*side*reach,-.29*side*reach)
	var lean := -.25*tuck+.095*drive
	if _kind==Jump.ROPE:
		lean -= .34*weight-.23*tuck
	var twist := side*(.24*tuck-(.39+.27*second)*drive)
	var tilt := -side*(.13+.104*second)*drive
	return Vector3(lean,twist,tilt)


func foot(ankle: Vector3, s: float) -> Vector3:
	var front := s==side
	if _kind==Jump.WALL:
		var extended := Vector3(.217*s,.129,-.257)
		var knee_up := Vector3(.221*s,.675,-.405)
		var float_out := smoothstep(.19,.49,_age)
		var drift := Vector3(.17*s,.323+.11*s*side,.127+.231*s*side)
		return ankle.lerp((knee_up if front else extended).lerp(drift,float_out),weight)
	var knee := Vector3(.242*s,.536,-.142) if front else Vector3(.212*s,.322,.275)
	var load := Vector3(.26*s,.51+.18*second,-.05) if front else Vector3(.21*s,.15+.38*second,.33)
	var kick := Vector3(.271*s,.674,-.337) if front else Vector3(.22*s,.32,.49)
	if second>.0:
		kick = Vector3(.307*s,.739,-.505) if front else Vector3(.295*s,.205,.358)
	return ankle.lerp(knee,weight).lerp(load,tuck).lerp(kick,drive)


func pitch(flex: float, s: float) -> float:
	if _kind==Jump.WALL:
		return lerpf(flex,-.76 if s==side else .46,drive)
	return lerpf(flex,-.19 if s==side else -1.04,drive)


func upper(start: Vector3, s: float) -> Vector3:
	var rising := s!=side
	if _kind==Jump.WALL:
		var fan := Vector3(.01,.03*s,2.37*s) if rising else Vector3(.49,-.21*s,.73*s)
		return start.lerp(Vector3(.08,-.13*s,1.22*s),weight).lerp(fan,reach)
	var behind := Vector3(-.88,-.10*s,.48*s)
	var thrust := Vector3(.85+1.28*second,.12*s,(.43+.26*second)*s) if rising else Vector3(-1.06,.0,.82*s)
	var balance := Vector3(-.31+.16*s,-.04*s,(1.32+.21*s*side)*s)
	return start.lerp(balance,.73*weight).lerp(behind,tuck).lerp(thrust,reach)


func forearm(start: Vector3, s: float) -> Vector3:
	if _kind==Jump.WALL:
		return start.lerp(Vector3(.25 if s!=side else .79,.08*s,-.14*s),reach)
	var bend := 1.29-.61*second if s!=side else .51
	var e := start.lerp(Vector3(1.33,.08*s,-.09*s),tuck)
	return e.lerp(Vector3(bend,.06*s,-.18*s),reach)
