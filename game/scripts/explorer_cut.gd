extends RefCounted

const Kit := preload("res://scripts/arsenal.gd")
const REST := Vector3(.278,-.118,-.337)
const EDGE := Vector3(-.32,-1.06,-.16)
const HANDLE := Vector3(.213,.456,-.357)
const HIGH := Vector3(1.63,-.39,.45)
var point := REST
var angles := EDGE
var lift := .0
var twist := .0
var weight := .0
var brace := .0
var guard := .0
var _start := REST
var _edge := EDGE
var _phase := Kit.Phase.IDLE
var _last_check := .0
var _delay := .0
var _contact := Transform3D.IDENTITY
var _impact := Vector3.ZERO
var _defending := false
var _elapsed := INF
var give := .0
var rear := .0
var front := .0
var drive := .0


func aligned(pose: Transform3D, crossing: Vector3) -> Transform3D:
	var toward := crossing-pose.origin
	var reach := toward.length()
	var edge := Kit.EDGE[-1]
	for i in range(1,Kit.EDGE.size()):
		var a := Kit.EDGE[i-1]
		var b := Kit.EDGE[i]
		if reach<=b.length():
			edge = a.lerp(b,clampf(inverse_lerp(a.length(),b.length(),reach),.0,1.))
			break
	var rotate := Quaternion((pose.basis*edge).normalized(),toward.normalized())
	return Transform3D(Basis(rotate)*pose.basis,pose.origin)


func bind_blade(pose: Transform3D, incoming: Vector3, defending: bool):
	_elapsed = .0
	_defending = defending
	_impact = incoming
	_contact = pose


func clashing() -> bool:
	return _elapsed<INF


func approach(kit: Kit) -> float:
	var t := kit.phase_time/kit.swing_time()
	return .91*smoothstep(-.11,.49,t)*(1.-smoothstep(.54,.99,t))


func deflected(pose: Transform3D) -> Transform3D:
	var away := smoothstep(.038,.135,_elapsed)
	var release := smoothstep(.065,.20,_elapsed) if _defending else smoothstep(.115,.285,_elapsed)
	var blade := _contact
	blade.origin += (_impact*.055+Vector3.DOWN*.041)*give
	if _defending:
		blade.origin -= _impact*.041*away
		blade.basis = Basis(_impact.cross(Vector3.UP).normalized(),-.055*give+.21*away)*blade.basis
	else:
		blade.origin += (Vector3.UP*.115-_impact*.16)*away
		blade.basis = Basis(_impact.cross(Vector3.UP).normalized(),.87*away)*blade.basis
	var result := blade.interpolate_with(pose,release)
	if not _defending:
		var recover := Basis.looking_at(_impact,Vector3.UP)*Basis.from_euler(Vector3(.63,-1.39,-.26))
		result.basis = result.basis.slerp(recover,.91*sin(PI*release))
	return result


func _transfer(kit: Kit, dt: float):
	var time := kit.phase_time
	if kit.heavy and _phase==Kit.Phase.ACTIVE:
		time += Kit.LIFT_TIME
	elif kit.heavy and _phase==Kit.Phase.RECOVERY:
		time += Kit.LIFT_TIME+kit.swing_time()
	elif _phase!=Kit.Phase.READY:
		time = .0
	var load := smoothstep(.085,.29,time)*(1.-smoothstep(.306,.433,time))
	var catch := smoothstep(.376,.509,time)*(1.-smoothstep(.566,.802,time))
	rear = move_toward(rear,load,dt*10.)
	front = move_toward(front,catch,dt*10.)
	var turn := smoothstep(.305,.431,time)*(1.-smoothstep(.545,.787,time))
	drive = move_toward(drive,turn,dt*11.)


func follow(kit: Kit, dt: float):
	if clashing():
		_elapsed += dt
		var interrupted := not kit.guarding if _defending else kit.sword_phase not in [Kit.Phase.ACTIVE,Kit.Phase.RECOVERY]
		if interrupted or _elapsed>=(.20 if _defending else .285):
			_elapsed = INF
	give = smoothstep(.0,.046,_elapsed)*(1.-smoothstep(.047,.15,_elapsed)) if clashing() else .0
	if kit.sword_phase!=_phase:
		_start = point
		_edge = angles
		_phase = kit.sword_phase
		_delay = .0
	_transfer(kit,dt)
	guard = move_toward(guard,float(kit.guarding),dt*8.)
	var side := kit.cut_sign
	var t := kit.phase_time
	var wound := Vector3(.115+.256*side,.18,-.281)
	var raised := Vector3(.64,-1.26*side,-.71*side)
	var hold := _phase==Kit.Phase.READY
	var wind := _phase==Kit.Phase.WINDUP
	var rest := _phase==Kit.Phase.IDLE
	var engage := 1. if wind or hold or _phase==Kit.Phase.ACTIVE else .0
	weight = move_toward(weight,engage,dt*(11. if engage>weight else 4.))
	if rest:
		point = REST.lerp(Vector3(.147,-.024,-.407),guard)
		angles = EDGE.lerp(Vector3(.88,.96,.49),guard)
		angles.x += 1.17*sin(PI*guard)
		twist = -.16*guard
		lift = .0
		brace = guard
	elif hold or wind:
		var ready := smoothstep(.0,Kit.WINDUP_TIME,t)
		var high := smoothstep(.079,Kit.LIFT_TIME,t) if hold else .0
		point = _start.lerp(wound,ready).lerp(HANDLE,high)
		angles = _edge.lerp(raised,ready).lerp(HIGH,high)
		if side<.0:
			angles -= Vector3(.49,.41,.0)*sin(PI*high)
		lift = smoothstep(.038,.30,t) if hold else move_toward(lift,.0,dt*8.)
		twist = lerpf(twist,lerpf(-.46*side,-.14,high),1.-exp(-26.*dt))
		brace = move_toward(brace,high,dt*9.)
	elif _phase==Kit.Phase.ACTIVE:
		if kit.check_left>_last_check:
			_delay = .0
		_delay += dt*.78*float(kit.check_left>.036)
		_delay = move_toward(_delay,.0,dt*.52*float(kit.check_left<.028))
		var elapsed := maxf(.0,t-_delay)
		var cut := smoothstep(.0,kit.swing_time(),elapsed)
		if kit.heavy:
			point = HANDLE.lerp(Vector3(-.026,-.21,-.415),cut)
			point.z -= .178*sin(PI*cut)
			angles = HIGH.lerp(Vector3(-.66,.24,.36),cut)
			lift = 1.-cut
			twist = -.14+.47*smoothstep(.0,.135,elapsed)
			brace = 1.
		else:
			point = wound.lerp(Vector3(.115-.261*side,-.189,-.341),cut)
			point.z -= .294*sin(PI*cut)
			angles = raised.lerp(Vector3(-.58,1.13*side,-.82*side),cut)
			twist = side*lerpf(-.46,.47,smoothstep(.0,.103,elapsed))
			lift = .0
			brace = .0
	else:
		var recover := smoothstep(.035,kit.recovery_time(),t)
		var through := sin(PI*smoothstep(.0,.26 if kit.heavy else .14,t))
		var check := smoothstep(.0,.067,kit.check_left)
		through *= 1.-check
		point = _start.lerp(REST,recover)
		point.y += .023*check-.062*through
		angles = _edge.lerp(EDGE,recover)
		angles.y += (.09 if kit.heavy else .21*side)*through
		angles.x += .064*check-.12*through
		twist = lerpf(twist,.0,1.-exp(-10.*dt))
		brace = move_toward(brace,.0,dt*4.)
		lift = .0
	_last_check = kit.check_left
