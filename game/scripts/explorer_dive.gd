extends RefCounted
## Wind up in midair with knee, hips and shoulder. The strike takes over at contact.

var weight := .0
var reach := .0
var shift := Vector3.ZERO
var hip := Vector3.ZERO
var lean := .0
var twist := .0
var tilt := .0
var _turn := .0
var _drive := .0


func reset():
	weight = .0
	reach = .0
	shift = Vector3.ZERO
	hip = Vector3.ZERO
	lean = .0
	twist = .0
	tilt = .0


func follow(warning: float, focus: Vector3, frame: Transform3D, air_time: float, dt: float):
	if warning>0 and air_time>0 and focus.is_finite():
		var aim := frame.affine_inverse()*focus
		var yaw := clampf(atan2(-aim.x,-aim.z),-1.26,1.26)
		if weight<=0:
			_turn = yaw
		_turn = move_toward(_turn,yaw,dt*7.)
		weight = smoothstep(.0,.52,warning)
		_drive = smoothstep(.54,.96,warning)
	elif weight>0:
		weight = move_toward(weight,0.,dt*9.7)
	else:
		return
	# Follow through until the strike takes over at contact.
	reach = smoothstep(.0,.88,weight)
	shift = Vector3(.037,.145,-.098)*weight
	hip = Vector3(-.172,.54*_turn+.135,-.12)*weight
	lean = (-.196+.092*_drive)*weight
	twist = (.28*_turn-.14+.42*_drive)*weight
	tilt = (.12+.15*_drive)*weight


func boot(i: int, start: Vector3) -> Vector3:
	if weight<=0:
		return start
	var tuck := Vector3(.201,.784,-.108).lerp(Vector3(.212,.689,-.249),_drive)
	var trail := Vector3(-.216,.56,.367).lerp(Vector3(-.212,.38,.555),_drive)
	var target := tuck if i==1 else trail
	return start.lerp(target.rotated(Vector3.UP,_turn*.33),weight)


func elbow(s: float) -> Basis:
	return Basis.from_euler(Vector3(1.58-.33*s,.18*s,-.22*s))


func arm(i: int) -> Basis:
	if i==0:
		return Basis.from_euler(Vector3(.72,.28,-.51).lerp(Vector3(-.87,.11,-.62),_drive))
	var fist := Vector3(-.64,-.32,.83).lerp(Vector3(1.74,.06,.58),_drive)
	# The elbow clears the raised knee on the way through.
	fist.z += .91*sin(_drive*PI)
	return Basis.from_euler(fist)
