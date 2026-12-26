extends RefCounted
## Presentation only. Time the leg drive from motion under the anchor.

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const WINDUP := .11
const FOLLOW := .14
const PLANT := .08

var load := .0
var kick := .0
var rise := .0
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


func reset():
	load = .0
	kick = .0
	rise = .0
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


func follow(actor: Actor, handoff: float, hold: float, release: float, lift: float, dt: float):
	var free := not actor.grounded and not actor.dead
	var flying := free and actor.hooked
	var braking: bool = free and actor is Climber and actor.air_braking
	brace = move_toward(brace,float(braking),dt*8.)
	contact = clampf(contact+(dt if actor.grounded else -3.*dt),.0,.18)
	transfer = sin(PI*handoff) if flying and handoff<1. else .0
	# Throw the right shoulder past the hip, then let the glove take
	# the load as the rest of the body falls behind it.
	if flying:
		var throw := smoothstep(.0,.098,hold)*(1.-smoothstep(.104,.227,hold))
		var settle := smoothstep(.114,.24,hold)*(1.-smoothstep(.253,.419,hold))
		cast = throw-.47*settle+.31*transfer
	else:
		cast = move_toward(cast,.0,dt*11.)
	var drive := .0
	var opening := .0
	var trail := .0
	if flying and not braking:
		if actor.anchor!=_anchor:
			_anchor = actor.anchor
			_elapsed = INF
		var v := actor.velocity
		var flat := v.slide(Vector3.UP)
		var speed := flat.length()
		var span := actor.anchor-actor.chest()
		var running := smoothstep(6.,10.,speed)
		if v.y<-.45 and _elapsed>.24:
			_elapsed = INF
			trail = running*smoothstep(.0,2.2,-v.y)
			# The low point is where horizontal travel passes the anchor.
			# Project the remaining distance onto the actual turn direction,
			# so a long arc and a short arc have the same kick duration.
			var ahead := span.dot(flat)/maxf(1.,flat.length_squared())
			if running>0. and ahead>=.0 and ahead<=WINDUP and lift>0. \
					and actor.rope_length<=span.length()+.04 and handoff>=1.:
				_elapsed = -ahead
		if is_finite(_elapsed):
			if _elapsed<.0:
				trail = running
			drive = running*smoothstep(-WINDUP,.0,_elapsed)*(1.-smoothstep(.016,FOLLOW,_elapsed))
			opening = running*smoothstep(.045,.205,_elapsed)*smoothstep(.1,2.4,v.y)
			_elapsed += dt
	else:
		_anchor = Vector3.INF
		_elapsed = INF
		if free and release>.0:
			# Carry the high knee through the release before reaching down.
			opening = rise*(1.-smoothstep(.13,.38,release))
	load = move_toward(load,trail,dt*9.)
	kick = move_toward(kick,drive,dt*15.)
	rise = move_toward(rise,opening,dt*8.)


# Once a slack line leaves the weight on the boots, fit the visible
# stance to the bark independently of the suspended collision pose.
func settle(actor: Actor, frame: Basis, speed: float, dt: float):
	var still := actor.grounded and speed<.5
	var slack := still and actor.hooked and actor.rope_length>actor.chest().distance_to(actor.anchor)+.12
	toe_time = maxf(.0,toe_time-dt)
	if not slack and _stance_time==.0:
		return
	# Keep the boot down while grip and floor tilt catch up after letting go.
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
	# Bound toe travel as the sole rolls from the slope into the air.
	var turn := previous.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion())
	var travel := previous.origin.distance_to(target.origin)+.21*turn
	var weight := maxf(travel/(12.*dt),turn/(28.*dt))
	return previous.interpolate_with(target,1./weight) if weight>1. else target


func landing_step(boot: Vector3, side: float, leading: bool) -> Vector3:
	if rim==.0:
		return Vector3(side*.19,.11,-.245) if leading else Vector3(side*.205,.245,.185)
	# When travelling sideways the nearest boot may be behind the hips.
	if boot.z*rim>.19:
		return Vector3(side*.165,.236,.32*rim)
	return Vector3(side*.20,.287,-.15*rim)


func ankle(at: Vector3, side: float, leading: bool, tension: float) -> Vector3:
	# Gather the knees gradually as the line tightens. The leading boot
	# still clears the trunk before extending through the bottom.
	var draw := smoothstep(.12,.94,tension)
	var trailing := Vector3(side*.225,.365+.184*draw,.094-.126*draw)
	if not leading:
		trailing = Vector3(side*.25,.387+.143*draw,.56+.065*draw)
	var boot := at.lerp(trailing,load)
	var extended := Vector3(.5*side,.61,-.755) if leading else Vector3(.38*side,.34,.206)
	boot = boot.lerp(extended,kick)
	var climbing := Vector3(.23*side,.31,.31) if leading else Vector3(.314*side,.63,-.51)
	boot = boot.lerp(climbing,rise)
	boot = boot.lerp(Vector3(side*.315,.425,-.33 if leading else -.102),brace)
	return boot.lerp(landing_step(boot,side,leading),landing)


func pitch(original: float, leading: bool) -> float:
	var angle := lerpf(original,-.84,load)
	angle = lerpf(angle,.19 if leading else -.88,kick)
	angle = lerpf(angle,-.95 if leading else -.32,rise)
	angle = lerpf(angle,.06,brace)
	var step := -rim*.51 if rim!=.0 else (.045 if leading else -.44)
	return lerpf(angle,step,landing)
