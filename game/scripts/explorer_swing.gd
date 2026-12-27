extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const Spring := preload("res://scripts/explorer_ik.gd").Spring
const WINDUP := .11
const FOLLOW := .14
const PLANT := .08

var _spine := Spring.new()
var _hips := Spring.new()
var _arm := Spring.new()
var _legs := Spring.new()
var weight := .0
var force := .0
var load := .0
var kick := .0
var rise := .0
var pull := Vector3.UP
var hip := Vector3.ZERO
var shift := Vector3.ZERO
var shoulders := Vector3.ZERO
var upper := Vector3.DOWN
var elbow := .0
var _drift := Vector3.ZERO
var _tuck := .0
var _speed := .0
var _drive := .0
var _lead_through := false
var _gather := .0
var _forward := 1.
var transfer := .0
var cast := .0
var brace := .0
var landing := .0
var contact := 1.
var rim := .0
var footing := preload("res://scripts/explorer_ground.gd").new()
var planted := .0
var _stance_time := .0
var _release := .0
var toe_time := .0
var _elapsed := INF
var _anchor := Vector3.INF


func _reset_flight():
	_drive = .0
	_gather = .0
	_forward = 1.
	upper = Vector3.DOWN
	elbow = .0
	_lead_through = false
	for spring in [_spine,_hips,_arm,_legs]:
		spring.reset()
	weight = .0
	force = .0
	load = .0
	kick = .0
	rise = .0
	pull = Vector3.UP
	_drift = Vector3.ZERO
	_tuck = .0
	_speed = .0


func reset():
	_reset_flight()
	brace = .0
	landing = .0
	contact = 1.
	rim = .0
	footing.reset()
	planted = .0
	_stance_time = .0
	_release = .0
	toe_time = .0
	transfer = .0
	cast = .0
	_elapsed = INF
	_anchor = Vector3.INF


func follow(actor: Actor, frame: Basis, handoff: float, hold: float, release: float, lead: float, dt: float):
	var free := not actor.grounded and not actor.dead
	var flying := free and actor.hooked
	var braking: bool = free and actor is Climber and actor.air_braking
	brace = move_toward(brace,float(braking),dt*8.)
	contact = clampf(contact+(dt if actor.grounded else -3.*dt),.0,.18)
	transfer = sin(PI*handoff) if flying and handoff<1. else .0
	if flying:
		var throw := smoothstep(.0,.098,hold)*(1.-smoothstep(.104,.227,hold))
		var settle := smoothstep(.114,.24,hold)*(1.-smoothstep(.253,.419,hold))
		cast = throw-.47*settle+.31*transfer
	else:
		cast = move_toward(cast,.0,dt*11.)
	_flight(actor,frame,flying and not braking,handoff,release if free else .0,lead,dt)


func _flight(actor: Actor, frame: Basis, active: bool, handoff: float, release: float, lead: float, dt: float):
	var taut := .0
	var drive := .0
	var opening := .0
	var trail := .0
	var tension := .0
	var stream := Vector3.ZERO
	var line := Vector3.UP
	var v := actor.velocity
	var flat := v.slide(Vector3.UP)
	var running := smoothstep(5.,11.,flat.length())
	if active:
		var span := actor.anchor-actor.chest()
		var radius := maxf(Actor.MIN_ROPE,span.length())
		taut = 1.-smoothstep(.03,.38,actor.rope_length-span.length())
		line = span.normalized()
		var tangential := v.slide(line)
		var normal := tangential.length_squared()/radius+Actor.GRAVITY*line.y
		tension = taut*smoothstep(7.,58.,actor.rope_acceleration)
		stream = -v.limit_length(32.)/24.
		if actor.anchor!=_anchor:
			_anchor = actor.anchor
			_elapsed = INF
		if v.y<-.45 and _elapsed>.24:
			_elapsed = INF
			trail = running*smoothstep(.0,3.,-v.y)
			var ahead := span.dot(flat)/maxf(1.,flat.length_squared())
			if running>0. and ahead>=.0 and ahead<=WINDUP and normal*line.y>Actor.GRAVITY \
					and taut==1. and handoff>=1.:
				_elapsed = -ahead
				_lead_through = true
		if is_finite(_elapsed):
			if _elapsed<.0:
				trail = running
			drive = running*smoothstep(-WINDUP,.0,_elapsed)*(1.-smoothstep(.016,FOLLOW,_elapsed))
			opening = running*smoothstep(.045,.205,_elapsed)*smoothstep(.1,2.4,v.y)
			_elapsed += dt
		opening = maxf(opening,taut*smoothstep(.06,.53,line.dot(-flat.normalized()))*smoothstep(.2,4.,v.y))
	else:
		_anchor = Vector3.INF
		_elapsed = INF
		if release>.0:
			opening = minf(1.,rise*(1.+dt*6.))*(1.-smoothstep(.09,.28,release))
	var carry := release>.0 and release<.105
	var previous := weight
	weight = move_toward(weight,weight if carry else taut,dt*(6. if active else 5.))
	force = lerpf(force,tension,1.-exp(-18.*dt))
	load = move_toward(load,trail,dt*8.)
	kick = move_toward(kick,drive,dt*15.)
	rise = move_toward(rise,opening,dt*8.)
	if weight==.0:
		if previous>.0:
			_reset_flight()
		return
	var through := is_finite(_elapsed) and _elapsed>=.0 and v.y>=-.45
	var extend := 1. if through else .0
	if through and _elapsed>.19:
		extend = smoothstep(.0,3.,v.y)
	if carry or (active and handoff<.38):
		extend = _drive
	_drive = move_toward(_drive,extend,dt*(8. if through else 4.6))
	if maxf(_drive,rise)==.0 and not is_finite(_elapsed):
		_lead_through = false
	if active:
		if flat.length_squared()>4.:
			var along := -frame.z.dot(flat.normalized())
			_forward = lerpf(_forward,smoothstep(-.75,.35,along),1.-exp(-9.*dt))
		_speed = lerpf(_speed,smoothstep(3.,29.,v.length()),1.-exp(-10.*dt))
		pull = frame.inverse()*line
		var climb := clampf(line.dot(-flat.normalized()),.0,1.)
		_tuck = lerpf(_tuck,smoothstep(.06,.86,climb),1.-exp(-9.*dt))
	elif not carry:
		_speed = move_toward(_speed,.0,dt*3.)
		_tuck = move_toward(_tuck,.0,dt*3.)
		pull = pull.lerp(Vector3.UP,1.-exp(-9.*dt))
	_gather = lerpf(_gather,smoothstep(.08,.63,_tuck),1.-exp(-10.*dt))
	_suspension(frame,stream,line,carry,lead,dt)


func _suspension(frame: Basis, stream: Vector3, line: Vector3, carry: bool, lead: float, dt: float):
	var air := frame.inverse()*stream
	_drift = frame.inverse()*_legs.follow(stream,8.5,dt)
	var tow := frame.inverse()*_arm.follow(stream-line*(.42+.64*force),13.,dt)
	var pitch := atan2(pull.z,maxf(.22,pull.y))
	var bank := clampf(-pull.x+.18*air.x,-.65,.65)
	var bow := clampf(pitch*.86-.25*air.z-.16*air.y,-1.17,.68)
	bow += ((.41+.17*_speed)*rise+.28*kick)*(2.*_forward-1.)
	var twist := .19-.66*_tuck-.24*pull.x
	var axis := Vector3(bow,twist,bank)
	if carry:
		axis = _spine.angle+_spine.rate*.065
	var ribs := _spine.follow(axis,18.,dt)
	var belt := _hips.follow(ribs,13.,dt)
	hip = Vector3(belt.x+(.35*kick+.17*rise)*_forward,-.22*lead*load+.24*lead*rise+.17*belt.y,
			.43*belt.z+.07*lead*(rise-load))
	shift = Vector3(.09*bank,-.041-.082*force+.064*kick+.082*rise,-.23*sin(hip.x)-.044*kick)
	shoulders = Vector3(ribs.x-hip.x+.16*load-.15*rise,ribs.y-hip.y,
			ribs.z+.36+.11*force)
	upper = Vector3(-.38+.28*tow.x,-.38+.55*tow.y,.29+.64*tow.z)
	upper += Vector3(-.45-.31*_tuck,.13,-.17+.44*_tuck)*rise+Vector3(-.02,.16,.22)*cast
	elbow = .34+.32*rise+.57*_tuck+.22*transfer+.12*load


func settle(actor: Actor, frame: Basis, speed: float, dt: float):
	var still := actor.grounded and speed<.5
	var slack := still and actor.hooked and actor.rope_length>actor.chest().distance_to(actor.anchor)+.12
	toe_time = maxf(.0,toe_time-dt)
	if not slack and _stance_time==.0:
		return
	if slack:
		_release = .37
	elif still and not actor.hooked:
		_release = maxf(.0,_release-dt)
	else:
		if planted>.0:
			toe_time = .11
		_release = .0
	_stance_time = move_toward(_stance_time,PLANT if _release>.0 else .0,dt)
	planted = smoothstep(.034,PLANT,_stance_time)
	if _stance_time>.0:
		footing.follow(actor,frame,1.,dt)
	else:
		footing.reset()


func toe_off(previous: Transform3D, target: Transform3D, dt: float) -> Transform3D:
	var turn := previous.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion())
	var travel := previous.origin.distance_to(target.origin)+.21*turn
	var weight := maxf(travel/(12.*dt),turn/(28.*dt))
	return previous.interpolate_with(target,1./weight) if weight>1. else target


func landing_step(side: float, leading: bool) -> Vector3:
	if rim==.0:
		return Vector3(side*.19,.11,-.245) if leading else Vector3(side*.205,.245,.185)
	if leading:
		return Vector3(side*.165,.236,.32*rim)
	return Vector3(side*.20,.287,-.15*rim)


func ankle(at: Vector3, side: float, leading: bool, origin: Vector3) -> Vector3:
	var crosswind := clampf(_drift.x,-1.,1.)
	var stream := clampf(_drift.z,.0,1.)
	var drop := clampf(_drift.y,-1.,1.)
	var trail := Vector3(.11*side+.19*crosswind,-.59+.29*drop,.02+.26*stream+.24*drop)
	if not leading:
		trail = Vector3(.15*side+.15*crosswind,-.57+.40*drop,.47+.32*stream+.26*drop)
	var boot := origin+trail.limit_length(.807)
	var draw := Vector3(.23*side,.60+.16*drop,.02+.20*drop) if leading \
			else Vector3(.25*side,.32+.16*drop,.56+.10*stream)
	boot = boot.lerp(draw,load*(.48+.47*force))
	var front := leading==_lead_through
	var swing := Vector3(.285*side,.63+.29*_tuck,-.47-.19*_tuck) if front \
			else Vector3(.32*side,.25+.36*_tuck,.40-.16*_tuck)
	swing.x += .17*crosswind
	swing.y += (.12 if front else .08)*_speed
	if not front:
		swing += Vector3(.06*side,.13,-.18)*_gather
		swing += Vector3(.0,.08,.13)*drop
	var open := maxf(rise,_drive)
	boot = boot.lerp(swing,open)
	boot.y -= .16*sin(PI*open)*float(front)*(1.-kick)
	var extended := Vector3(.268*side,.72,-.736) if leading else Vector3(.30*side,.29,.29)
	boot = boot.lerp(extended,1.-pow(1.-kick,1.36))
	var back := Vector3(.24*side,.62+.1*drop,-.38-.21*drop) if leading \
			else Vector3(.20*side,.19+.15*_speed,.13-.46*_speed)
	var return_step := Vector3(.245*side,.29+.14*_tuck,.24-.38*_tuck) if leading \
			else Vector3(.31*side,.58+.12*_tuck,-.47-.14*_tuck)
	back = back.lerp(return_step,open)
	back.y += .12*kick
	back.z -= .23*kick
	boot = back.lerp(boot,_forward)
	boot = at.lerp(boot,weight)
	boot = boot.lerp(Vector3(side*.315,.425,-.33 if leading else -.102),brace)
	return boot.lerp(landing_step(side,leading),landing)


func pitch(original: float, leading: bool) -> float:
	var angle := -.82-.48*_drift.y-.22*_drift.z
	angle = lerpf(angle,(-.46+.44*_tuck) if leading==_lead_through else -1.07,maxf(rise,_drive))
	angle = lerpf(angle,-.05 if leading else -.88,kick)
	angle = lerpf(original,angle,weight)
	angle = lerpf(angle,.06,brace)
	var step := -rim*.51 if rim!=.0 else (.045 if leading else -.44)
	return lerpf(angle,step,landing)
