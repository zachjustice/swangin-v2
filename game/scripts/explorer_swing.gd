extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const Spring := preload("res://scripts/explorer_ik.gd").Spring
const PLANT := .08
const FULL_SPEED := 10.5
const KNEE_STAGGER := .2
const REST := Vector3(.065,.19,-.44)
const FOLD := Vector3(1.55,1.88,-.95)
const TUCK := Vector3(2.01,2.19,-.63)
const FOLLOW := Vector3(2.4,2.56,-1.06)

var _spine := Spring.new()
var _hips := Spring.new()
var _front := Spring.new()
var _back := Spring.new()
var _drift := Spring.new()
var _momentum := .0
var _sway := .0
var _course := Vector3.FORWARD
var across := .0
var _follow_course := false
var yaw := .0
var weight := .0
var force := .0
var take_up := .0
var load := .0
var rise := .0
var pull := Vector3.UP
var hip := Vector3.ZERO
var shift := Vector3.ZERO
var shoulders := Vector3.ZERO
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


func _reset_flight():
	for spring in [_spine,_hips,_front,_back,_drift]:
		spring.reset()
	_front.angle = REST
	_back.angle = REST
	_momentum = .0
	_sway = .0
	_course = Vector3.FORWARD
	across = .0
	_follow_course = false
	yaw = .0
	weight = .0
	force = .0
	take_up = .0
	load = .0
	rise = .0
	pull = Vector3.UP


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
	var active := flying and not braking
	var catch := smoothstep(.0,1.,handoff)
	var span := actor.swing_pivot-actor.chest()
	var taut := 1.-smoothstep(.03,.38,actor.rope_length-span.length()) if active else .0
	var leaving := free and not actor.hooked and release>.0
	var previous := weight
	if leaving:
		weight = minf(weight,1.-smoothstep(.072+.083*rise,.365+.167*rise,release))
	else:
		weight = move_toward(weight,taut,dt*(6.*catch*catch if active else 5.))
	if weight==.0:
		if previous>.0:
			_reset_flight()
		return
	if active:
		_swing(actor,frame,span,taut,lead,catch,dt)
	elif leaving:
		_release_pose(release,dt)


func _swing(actor: Actor, frame: Basis, span: Vector3, taut: float, lead: float, catch: float, dt: float):
	var line := span.normalized()
	var tangent := actor.velocity.slide(line)
	var speed := tangent.length()
	var horizontal := tangent.slide(Vector3.UP)
	var course := horizontal.normalized()
	var phase := atan2(tangent.y,horizontal.length())
	var radius := span.length()
	var rate := speed/maxf(Actor.MIN_ROPE,radius)
	var height := maxf(.0,radius-span.y)
	var bottom_speed := sqrt(speed*speed+2.*Actor.GRAVITY*height)
	var reference_speed := lerpf(FULL_SPEED,maxf(FULL_SPEED,bottom_speed),.65)
	var phase_scale := maxf(1.,.8*sqrt(Actor.GRAVITY*radius)/reference_speed)
	var coast := speed*phase_scale>5.2 and bottom_speed>=_momentum and tangent.y>.0 and taut>.5
	_momentum = minf(FULL_SPEED,maxf(speed,_momentum-(.0 if coast else 13.*dt)))
	var intensity := smoothstep(1.5,FULL_SPEED,_momentum)
	var approach := smoothstep(.5,11.,actor.velocity.dot(line))
	if phase>.0:
		phase *= phase_scale*(1.-approach)
	var tension := taut*smoothstep(5.,48.,actor.rope_acceleration)
	take_up = move_toward(take_up,maxf(.0,tension-force),dt*15.)
	force = lerpf(force,tension,1.-exp(-18.*dt))
	pull = (frame.inverse()*line).lerp(pull,1.-catch)
	var drift := _drift.follow(-course*intensity,10.,dt)
	var travel := frame.inverse()*drift
	_sway = clampf(travel.x,-1.,1.)
	var forward := clampf(travel.z,-1.,1.)
	if actor is Climber and actor.kit.enabled:
		_course = -travel.normalized()
		var turning := (1.-smoothstep(-.39,.82,forward))*smoothstep(7.,18.,speed)
		across = move_toward(across,turning,dt*7.)
	var descent := smoothstep(.0,.83,-phase)*intensity*smoothstep(.0,2.5,speed)
	load = move_toward(load,descent,dt*9./weight)
	rise = lerpf(rise,smoothstep(.03,.73,phase)*intensity,1.-exp(-16.*dt*catch))
	_turn(actor.rotation.y,line,tangent,bottom_speed,lead,catch,dt)
	var frequency := clampf(17.+rate*5.,18.,36.)
	_suspension(forward,lead,frequency,dt)
	var response := lerpf(5.8,minf(frequency,22.5),smoothstep(3.,13.,actor.velocity.length()))
	_legs(phase,intensity,forward,approach,catch,response,dt)


func _legs(phase: float, intensity: float, forward: float, approach: float, catch: float, response: float, dt: float):
	var trail := -.39-.77*load+.40*approach
	var back := REST.lerp(Vector3(trail,.17+.38*approach,-.72+.95*trail-.36*approach),intensity)
	var reverse := maxf(.0,-forward)
	back.x += (1.54+load)*reverse
	back.z += .85*reverse
	var front := back+Vector3(-.14+.7*approach,.025+.51*approach,-.08)*intensity
	front += Vector3(.085,.02,.08)*(1.-intensity)
	back += Vector3(.025,.155,-.13)*(1.-intensity)
	var lift := smoothstep(.0,.35,phase)*intensity
	var tuck := smoothstep(.29,.78,phase)*intensity
	var gather := smoothstep(.23,.66,phase)*intensity
	front = front.lerp(FOLD,lift).lerp(TUCK,tuck)
	var together := back.lerp(FOLD,lift).lerp(FOLLOW,tuck)
	back = together.lerp(back.lerp(FOLLOW,gather),KNEE_STAGGER)
	back.y += 2.6*(lift-gather)*KNEE_STAGGER*(1.-KNEE_STAGGER)
	_front.follow(_front.angle.lerp(front,catch),response*1.18,dt)
	_back.follow(_back.angle.lerp(back,catch),response,dt)


func _turn(facing: float, line: Vector3, tangent: Vector3, bottom_speed: float, lead: float, catch: float, dt: float):
	if catch<1.:
		_follow_course = false
	elif rise>.5 and force>.0:
		_follow_course = true
	var speed := tangent.length()
	var rate := 4.5
	var steer := .0
	if _follow_course:
		if speed<.5:
			return
		rate *= smoothstep(4.,9.,bottom_speed)
		var heading := angle_difference(facing,atan2(-tangent.x,-tangent.z))
		steer = move_toward(heading,.0,.085*(1.+cos(heading)))
	var lateral := line.cross(tangent).y
	var turn := lerpf(1.,smoothstep(1.,14.,speed),smoothstep(.0,1.5,absf(lateral)))
	var target := steer-.88*lead*rise*turn*cos(steer)
	yaw = angle_difference(.0,rotate_toward(yaw,target,dt*rate))


func _suspension(forward: float, lead: float, frequency: float, dt: float):
	var pitch := atan2(pull.z,maxf(.22,pull.y))
	var bank := clampf(-pull.x+.18*_sway,-.83,.83)
	var bow := clampf(pitch*.97-.114*forward,-.95,.88)
	var twist := .11+(.34*lead-.20)*rise-.15*pull.x
	var ribs := _spine.follow(Vector3(bow,twist,bank),frequency*1.32,dt)
	var belt := _hips.follow(ribs,frequency*.85,dt)
	hip = Vector3(belt.x-.07*forward+.21*rise,.17*belt.y-.11*lead*(rise+load),
			.45*belt.z+.068*lead*(rise-load))
	shift = Vector3(.14*bank,-.036-.09*force+.129*rise+.14*(1.-cos(hip.x)),-.255*sin(hip.x))
	shift -= .105*across*_course*force
	shoulders = Vector3(ribs.x-hip.x+.23*load+.054*rise,ribs.y-hip.y,ribs.z+.052)


func _release_pose(elapsed: float, dt: float):
	var open := smoothstep(.068,.181,elapsed)*rise
	_front.follow(_front.angle.lerp(Vector3(1.17,.51,-.34),open),23.,dt)
	_back.follow(_back.angle.lerp(Vector3(.74,1.63,-1.13),open),14.,dt)
	hip += _hips.rate*dt
	_hips.follow(_hips.angle,15.,dt)
	take_up = move_toward(take_up,.0,dt*15.)
	force = move_toward(force,.0,dt*5.)
	load = move_toward(load,.0,dt*4.)


func settle(actor: Actor, frame: Basis, speed: float, dt: float):
	var still := actor.grounded and speed<.5
	var slack := still and actor.hooked and actor.rope_length>actor.chest().distance_to(actor.swing_pivot)+.12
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
	var leg := _front.angle if leading else _back.angle
	var thigh := Vector3.DOWN.rotated(Vector3.RIGHT,leg.x)*.428
	var shin := Vector3.DOWN.rotated(Vector3.RIGHT,leg.x-leg.y)*.415
	var target := origin+thigh+shin
	target.x += .043*side+.26*_sway
	var boot := at.lerp(target,smoothstep(.0,1.,weight))
	boot = boot.lerp(Vector3(side*.315,.425,-.33 if leading else -.102),brace)
	return boot.lerp(landing_step(side,leading),landing)


func trailing(side: float, leading: bool) -> Vector3:
	var outside := side*_course.x
	var front := lerpf(float(leading),float(outside>.0),smoothstep(.18,.76,absf(outside)))
	var trail := -.55-.49*load
	var angle := lerpf(trail+.61*front,.66+.29*front,rise)
	var bend := lerpf(.78+.93*front,2.21+.15*front,rise)
	return (Vector3.DOWN*cos(angle)+_course*sin(angle))*(.843*cos(.5*bend))


func knee_turn() -> float:
	return -1.04*_course.x


func harness() -> float:
	return weight*(1.-brace)*(1.-landing)*minf(1.,.95*force+.54*take_up+.25*load)


func pitch(original: float, leading: bool) -> float:
	var angle := lerpf(original,_front.angle.z if leading else _back.angle.z,weight)
	angle = lerpf(angle,.06,brace)
	var step := -rim*.51 if rim!=.0 else (.045 if leading else -.44)
	return lerpf(angle,step,landing)
