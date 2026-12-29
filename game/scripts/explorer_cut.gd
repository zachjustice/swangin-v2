extends RefCounted

const Kit := preload("res://scripts/arsenal.gd")
const REST := Vector3(.278,-.118,-.337)
const EDGE := Vector3(.14,-.42,-.16)
const HANDLE := Vector3(.098,.403,-.336)
const HIGH := Vector3(1.68,-.18,.59)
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


func follow(kit: Kit, dt: float):
	if kit.sword_phase!=_phase:
		_start = point
		_edge = angles
		_phase = kit.sword_phase
		_delay = .0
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
		point = REST.lerp(Vector3(.186,.092,-.374),guard)
		angles = EDGE.lerp(Vector3(.91,1.06,.58),guard)
		twist = -.16*guard
		lift = .0
		brace = guard
	elif hold or wind:
		var ready := smoothstep(.0,.12,t)
		var high := smoothstep(.079,.35,t) if hold else .0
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
		if kit.heavy:
			var cut := smoothstep(.0,.2,elapsed)
			point = HANDLE.lerp(Vector3(-.026,-.21,-.415),cut)
			point.z -= .178*sin(PI*cut)
			angles = HIGH.lerp(Vector3(-.66,.24,.36),cut)
			lift = 1.-cut
			twist = -.14+.47*smoothstep(.0,.135,elapsed)
			brace = 1.
		else:
			var cut := smoothstep(.0,.14,elapsed)
			point = wound.lerp(Vector3(.115-.261*side,-.189,-.341),cut)
			point.z -= .294*sin(PI*cut)
			angles = raised.lerp(Vector3(-.58,1.13*side,-.82*side),cut)
			twist = side*lerpf(-.46,.47,smoothstep(.0,.103,elapsed))
			lift = .0
			brace = .0
	else:
		var recover := smoothstep(.035,.45 if kit.heavy else .24,t)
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
