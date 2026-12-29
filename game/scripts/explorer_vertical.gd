extends RefCounted

const Climber := preload("res://scripts/climber.gd")
const STILL_SPEED := .8
const STEP_CLEARANCE := 1.85
const TOE := Vector3(.0,-.102,-.148)

var weight := .0
var push := .0
var shift := Vector3.ZERO
var hip := Vector3.ZERO
var spine := Vector3.ZERO
var look := .0
var effort := .0
var fingers := .0
var sweep := .0
var tail := Vector2.ZERO
var _jump := false
var _lead := -1.
var _age := .0
var _stretch := .0
var _gather := .0
var _fall := .0
var _wind := .0
var _travel := .0
var _beat := .0
var _prepare := .0
var _plant := .0
var _sink := .0
var _return := .0
var _rebound := .0
var _entry := .0
var _arms: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _edge := .0
var _lift := .0
var _time := .0


func reset():
	weight = .0
	_jump = false
	_lead = -1.
	_prepare = .0
	_wind = .0
	_travel = .0
	_entry = .0
	_rebound = .0
	_edge = .0
	_lift = .0


func launch(actor: Climber, kind: int, compression: float):
	_jump = kind==Climber.Jump.GROUND and actor.grounded and not actor.hooked \
			and actor.velocity.slide(Vector3.UP).length()<STILL_SPEED
	if not _jump:
		if kind==Climber.Jump.GROUND:
			reset()
		return
	_entry = weight
	_rebound = lerpf(smoothstep(.054,.18,compression),_sink,_entry)
	if _entry>.0:
		for i in 2:
			_arms[i] = arm(2.*i-1.)
	weight = 1.
	_lead = 1.
	_edge = .0
	_prepare = .0
	_wind = .0
	_travel = .0


func follow(actor: Climber, air: float, arrival: float, impact: float, force: float, busy: bool, stride: float, dt: float):
	var down := -actor.velocity.y
	if weight==.0:
		if actor.grounded or down<=.0:
			return
		if air<=dt:
			var ahead := actor.velocity.slide(Vector3.UP)*.075
			if actor.test_move(actor.global_transform.translated(ahead),Vector3.DOWN*STEP_CLEARANCE):
				return
		elif down<4.2 or arrival<.29:
			return
		reset()
		if air<=dt and stride>.0:
			_lead = 1.
	if busy or actor.dead or actor.hooked or actor.diving or actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE:
		if _jump and air<=dt:
			weight = _entry
		_jump = false
		weight = move_toward(weight,.0,dt*11.)
		return
	var speed := actor.velocity.slide(Vector3.UP).length()
	if actor.grounded:
		_jump = false
		impact /= 1.+.26*smoothstep(.6,1.,force)
		weight = minf(weight,1.-smoothstep(.18,.38,impact))
		if speed>1.:
			weight = move_toward(weight,.0,dt*11.)
	else:
		if not _jump and down<=.0:
			weight = move_toward(weight,.0,dt*8.)
			return
		if air>1.:
			_lead = move_toward(_lead,-1.,dt*6.)
		var drift := smoothstep(1.,9.,speed)
		var falling := smoothstep(3.8,11.,down)*smoothstep(.025,.29,arrival)
		var target := lerpf(1.,falling,drift)
		if not _jump:
			target = lerpf(1.,falling,smoothstep(5.,10.,speed))*(1.-smoothstep(10.,16.,speed))
		weight = move_toward(weight,target,dt*8.)
		_travel = move_toward(_travel,drift,dt*5.)
	if weight==.0:
		reset()
		return
	_age = air if _jump else 1.
	_time = air
	_edge = 1.-smoothstep(.16,.49,air) if not _jump and not actor.grounded else .0
	push = 1.-smoothstep(.023,.145,_age)
	_stretch = smoothstep(.025,.147,_age)*(1.-smoothstep(.164,.36,_age))
	_fall = smoothstep(.46,.82,_age)
	_gather = smoothstep(.14,.455,_age)*(1.-_fall)
	_wind = lerpf(_wind,.0 if actor.air_braking else smoothstep(2.,20.,down),1.-exp(-11.*dt))
	_lift = smoothstep(.11,.35,air)*(.68+.32*_wind) if not _jump and not actor.grounded else .0
	_beat = air*7.1
	var ready := 1.-smoothstep(.012,.29,arrival)
	_prepare = 1. if actor.grounded else move_toward(_prepare,ready,dt*7.)
	_plant = 1.-smoothstep(.0,.075,impact) if actor.grounded else 1.
	_sink = smoothstep(-.022,.081,impact)*(1.-smoothstep(.088,.295,impact))
	_return = smoothstep(.095,.235,impact)*(1.-smoothstep(.24,.38,impact))
	_torso(force)


func _torso(force: float):
	var balance := _fall*(1.-_prepare)
	var sway := sin(_beat)*(.23+.77*_wind)*balance
	var coil := smoothstep(.0,.044,_age)
	var lean := lerpf(.07+.18*coil,.61,_rebound)*push-.083*_stretch+.39*_gather
	lean += (.15+.25*_wind+.53*_travel)*balance+.234*_prepare+(.334+.17*force)*_sink-.163*_return
	var twist := .16*_gather+.07*_stretch-.11*balance+.13*sway
	hip = Vector3(-.73*lean,twist,.074*_gather+.09*sway)
	spine = Vector3(-.53*lean,-1.74*twist,-.14*_gather+.14*sway)
	var press := (.079+.064*coil+.087*_rebound)*push
	shift = Vector3(.016*_gather+.017*sway,-.023-press+.038*_stretch-.019*_gather,(.032+.072*_rebound)*push)
	shift.y -= .028*_prepare+(.135+.08*force)*_sink-.052*_return
	shift.z += .021*_gather+.11*_sink-.027*_stretch
	look = (.21-.51*_rebound)*push+.25*_stretch-.23*_gather-(.33+.13*_wind)*balance
	look += -.35*_prepare-.1*_sink+.42*_return
	effort = .79*push+.53*_stretch+.24*_gather+.82*_sink
	fingers = .41*push+.74*_stretch+.37*_gather+.1*_fall+.22*_sink
	sweep = .12+.245*balance
	tail = Vector2(.05+.43*_stretch+.59*_gather+.13*balance+.35*_sink,.25+.46*_gather+.23*balance+.17*sway)
	if _edge>.0:
		var loss := smoothstep(.01,.23,_time)
		hip.x = lerpf(hip.x,-.03-.12*loss,_edge)
		hip.y = lerpf(hip.y,.14*_lead,_edge)
		spine.x = lerpf(spine.x,-.08-.14*loss,_edge)
		spine.y = lerpf(spine.y,-.31*_lead,_edge)
		spine.z += .19*_lead*loss*_edge
		shift.x += .041*_lead*loss*_edge
		look = lerpf(look,-.09-.44*loss,_edge)
		sweep = lerpf(sweep,.18,_edge)
	if _lift>.0:
		var turn := _lift*balance*_lead
		hip.y -= .092*turn
		spine.y += .225*turn
		spine.z += .13*turn*cos(.74*_beat)
		shift.z -= .039*_lift*balance
		effort += .33*_lift*balance
		sweep += .32*_lift*balance


func boot(s: float, joint: Vector3, stance: Vector3) -> Vector4:
	var heel := 1.-smoothstep(.016,.14,_age)
	var toe := -.38*heel-1.04*_stretch-(.93-.26*s)*_gather
	var ankle := joint+Vector3(.034*s,-.834,.055)
	ankle += Vector3(.023*s,.031+.091*_rebound,-s*stance.y-.06*_rebound-.042)*heel
	ankle += Vector3(.0,.041+.022*s,.167-.071*s)*_stretch
	var lift := smoothstep(.14,.455,_age+.017*s)
	ankle += Vector3(.0,.478+.048*s,-.16-.114*s)*lift
	var lead := _lead*s
	var gust := sin(_beat+1.25*lead)
	var loose := Vector3(.044*s,-.65+.056*lead+.06*gust+.10*_travel,.04-.12*lead+.08*_wind+.32*_travel)
	loose.z -= (.049+.095*_wind)*cos(_beat+1.47*lead)
	loose.y -= .072*lead*_lift*cos(.74*_beat)
	loose.z -= .068*lead*_lift
	ankle = ankle.lerp(joint+loose.limit_length(.815),_fall)
	toe = lerpf(toe,-.76+.21*lead-.15*gust-.27*_travel,_fall)
	if _edge>.0:
		var trail := smoothstep(.01,.27,_time)
		var step := .097+.39*_travel
		var swing := Vector3(.023*s,-.723+.05*lead+.175*trail,.024-lead*step+.075*trail)
		ankle = ankle.lerp(joint+swing.limit_length(.809),_edge)
		toe = lerpf(toe,-.53+.35*lead-.26*trail,_edge)
	var pitch := -.21*_plant
	var contact := Vector3(stance.x*s,.109,-stance.y*s)+TOE-TOE.rotated(Vector3.RIGHT,pitch)
	ankle = ankle.lerp(contact,_prepare)
	return Vector4(ankle.x,ankle.y,ankle.z,lerpf(toe,pitch,_prepare))


func arm(s: float) -> Vector3:
	var up := smoothstep(-.008,.19,_age+.012*s)
	var start := Vector3(-.44,.36,.32)
	if _entry>.0:
		start = start.lerp(_arms[int(s>.0)],_entry)
	var reach := start.lerp(Vector3(2.03+.14*s,.5-.07*s,.66),up)
	reach = reach.lerp(Vector3(.51-.47*s,.94+.17*s,1.11+.14*s),smoothstep(.18,.493,_age))
	var gust := sin(_beat+1.49*s)
	var open := 1.51+.32*_wind+.28*gust-.065*s
	var spread := Vector3(-.37-.37*s+.51*cos(_beat+1.32*s),.62+.21*_wind-.24*gust,open)
	if _edge>.0:
		var lead := s*_lead
		var lift := smoothstep(.038,.318,_time-.032*lead)
		var catch := Vector3(-.16-.75*lead,.59-.24*lift,.39+.99*lift)
		catch.z += .26*lift*lead
		spread = spread.lerp(catch,_edge)
	if _lift>.0:
		var lead := s*_lead
		spread += Vector3(-.38*lead,.19,.34+.36*lead*sin(.74*_beat))*_lift
	reach = reach.lerp(spread,_fall)
	var brace := Vector3(.1-.12*s,.57+.11*s,1.07+.12*s)
	brace = brace.lerp(Vector3(-.91+.1*s,.39,.59),_sink)
	brace = brace.lerp(Vector3(.09,.45,.34),_return)
	return reach.lerp(brace,_prepare)
