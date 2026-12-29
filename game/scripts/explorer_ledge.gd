extends RefCounted

const SPAN := .84

var sway := Vector2.ZERO
var load := .0
var lift := .0
var reach := .0
var _speed := .0
var _rate := Vector2.ZERO
var _trail := Vector2.ZERO
var _swing := Vector2.ZERO
var _cycle := .0
var _age := .0
var _strength := .0


func reset():
	_speed = .0
	_rate = Vector2.ZERO
	_trail = Vector2.ZERO
	_swing = Vector2.ZERO
	_cycle = .0
	_age = .0
	sway = Vector2.ZERO
	load = .0
	lift = .0
	reach = .0


func follow(travel: float, incoming: Vector3, dt: float):
	if _age==.0:
		_strength = smoothstep(1.,12.,incoming.length())
		_rate = Vector2(incoming.x,incoming.z).limit_length(9.)*.22
		_swing = _rate
	_age += dt
	var speed := clampf(travel/dt,-7.5,7.5)
	_rate.x += .36*(_speed-speed)
	_swing.x += .345*(_speed-speed)
	_speed = speed
	_rate = (_rate-sway*(27.*dt))/(1.+2.75*dt+27.*dt*dt)
	_rate.x /= 1.+dt*(1.+11.*(1.-reach))
	sway = (sway+_rate*dt).limit_length(.42)
	_swing = (_swing+(sway-_trail)*(65.*dt))/(1.+8.*dt+65.*dt*dt)
	_trail = (_trail+_swing*dt).limit_length(.47)
	_cycle = fposmod(_cycle+travel/SPAN,1.)
	reach = move_toward(reach,smoothstep(.0,1.15,absf(speed)),dt*8.)
	load = cos(TAU*_cycle)*reach
	lift = .022*load*load+.061*reach+.19*sway.length_squared()
	lift -= .058*_strength*smoothstep(.03,.14,_age)*(1.-smoothstep(.16,.455,_age))


func hand(i: int) -> Vector3:
	var t := fposmod(.25+.5*i+_cycle,1.)
	var transfer := smoothstep(.5,1.,t)
	var across := (.25-t+transfer)*SPAN
	var clear := 4.*transfer*(1.-transfer)*reach
	return Vector3(across+.037*(2.*i-1.)*reach,0,.14*clear)


func foot(s: float, breath: float, length: float) -> Vector3:
	var arc := _trail+.34*sway
	var lag := sin(_age*3.9+.84*s)
	var bend := .046-.033*s+.012*lag+.036*reach+.042*arc.length()
	var leg := Vector3(.069*s+arc.x,-1.,.14-.215*s+arc.y+.042*breath+.064*s*load)
	return leg.normalized()*(length-bend)


func pitch(s: float) -> float:
	return -.87+.13*s-.49*_trail.y+.042*sin(_age*3.9+.84*s)
