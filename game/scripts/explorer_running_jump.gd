extends RefCounted

const Climber := preload("res://scripts/climber.gd")
const TOE := Vector3(0,-.102,-.148)
const FPS := 60.
const APEX := 29.
const EXTENSION := 46.
const CONTACT := 59.
const FRAMES := [0,1,3,6,10,14,18,22,25,29,33,37,40,44,48,52,56,58,59,61,63,65,68,70,73,76]
const SHIFT := [
	Vector3(-18,-163,-15), Vector3(-20,-141,-22), Vector3(-14,-68,-35), Vector3(0,-8,-48),
	Vector3(16,17,-55), Vector3(23,16,-49), Vector3(23,7,-33), Vector3(18,-3,-5),
	Vector3(8,-7,9), Vector3(-8,-3,10), Vector3(-24,1,3), Vector3(-31,1,-9),
	Vector3(-26,-6,-3), Vector3(-16,-18,9), Vector3(0,-32,26), Vector3(4,-35,34),
	Vector3(-1,-39,33), Vector3(-7,-68,28), Vector3(-17,-132,23), Vector3(-36,-238,14),
	Vector3(-44,-233,-5), Vector3(-50,-170,-33), Vector3(-42,-60,-49), Vector3(-28,-38,-46),
	Vector3(-5,-78,-24), Vector3(23,-91,-19),
]
const TORSO := [
	Vector3(33,6,-8), Vector3(32,10,-12), Vector3(27,15,-19), Vector3(21,19,-23),
	Vector3(17,20,-25), Vector3(15,19,-22), Vector3(15,16,-17), Vector3(18,9,-9),
	Vector3(21,1,0), Vector3(25,-11,14), Vector3(27,-19,23), Vector3(27,-22,26),
	Vector3(25,-21,23), Vector3(23,-18,18), Vector3(22,-16,12), Vector3(19,-17,13),
	Vector3(17,-15,16), Vector3(19,-13,14), Vector3(23,-10,10), Vector3(36,-1,1),
	Vector3(40,7,-9), Vector3(36,15,-18), Vector3(32,20,-22), Vector3(30,17,-17),
	Vector3(26,6,-5), Vector3(26,-6,8),
]
const DRIVE_LEG := [
	Vector3(51,-86,-54), Vector3(66,-68,-45), Vector3(86,-45,-31), Vector3(99,-30,-21),
	Vector3(103,-23,-17), Vector3(100,-14,-15), Vector3(85,9,-5), Vector3(60,24,-5),
	Vector3(38,19,-15), Vector3(3,-10,-37), Vector3(-26,-40,-58), Vector3(-41,-61,-73),
	Vector3(-42,-69,-76), Vector3(-36,-89,-75), Vector3(-20,-104,-67), Vector3(-23,-97,-63),
	Vector3(-22,-89,-65), Vector3(-15,-90,-68), Vector3(-10,-92,-71), Vector3(5,-98,-80),
	Vector3(25,-106,-82), Vector3(46,-88,-62), Vector3(67,-40,-19), Vector3(62,-18,-3),
	Vector3(39,6,6), Vector3(12,-47,-16),
]
const PUSH_LEG := [
	Vector3(0,-30,-31), Vector3(-15,-26,-54), Vector3(-27,-37,-66), Vector3(-34,-46,-70),
	Vector3(-39,-57,-75), Vector3(-39,-72,-81), Vector3(-33,-95,-82), Vector3(-11,-112,-77),
	Vector3(17,-110,-67), Vector3(60,-75,-43), Vector3(88,-39,-26), Vector3(99,-11,-19),
	Vector3(98,11,-13), Vector3(86,25,-4), Vector3(67,22,-4), Vector3(57,27,1),
	Vector3(49,28,7), Vector3(44,18,5), Vector3(44,6,1), Vector3(43,-45,-1),
	Vector3(12,-72,-28), Vector3(-12,-82,-60), Vector3(-26,-93,-87), Vector3(-11,-109,-85),
	Vector3(28,-103,-72), Vector3(62,-67,-44),
]
const DRIVE_ARM := [
	Vector3(-46,43,24), Vector3(-59,26,23), Vector3(-77,2,22), Vector3(-91,-22,23),
	Vector3(-95,-36,28), Vector3(-94,-41,33), Vector3(-85,-25,38), Vector3(-63,30,44),
	Vector3(-34,82,35), Vector3(9,116,27), Vector3(48,142,27), Vector3(61,149,28),
	Vector3(55,143,30), Vector3(36,123,33), Vector3(15,94,37), Vector3(10,92,31),
	Vector3(8,94,27), Vector3(4,94,25), Vector3(0,93,24), Vector3(-24,78,27),
	Vector3(-51,46,27), Vector3(-72,4,22), Vector3(-88,-20,18), Vector3(-83,-16,20),
	Vector3(-64,13,21), Vector3(-3,74,18),
]
const PUSH_ARM := [
	Vector3(6,97,17), Vector3(23,115,16), Vector3(47,135,15), Vector3(68,149,18),
	Vector3(77,155,24), Vector3(70,151,30), Vector3(37,112,39), Vector3(-34,24,35),
	Vector3(-73,-25,26), Vector3(-86,-36,27), Vector3(-91,-41,30), Vector3(-95,-43,30),
	Vector3(-93,-40,32), Vector3(-87,-33,35), Vector3(-83,-25,39), Vector3(-81,-18,35),
	Vector3(-77,-9,28), Vector3(-78,-9,26), Vector3(-78,-11,26), Vector3(-65,5,26),
	Vector3(-30,51,26), Vector3(2,96,24), Vector3(35,145,15), Vector3(37,149,15),
	Vector3(-3,99,20), Vector3(-56,30,21),
]

var weight := .0
var drive := 1
var shift := Vector3.ZERO
var hip := Vector3.ZERO
var spine := Vector3.ZERO
var turn := .0
var sweep := .0
var effort := .0
var takeoff := .0
var upper: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]
var fore: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]
var _pelvis := Vector3.ZERO
var _torso := Vector3.ZERO
var _offset := Vector3.ZERO
var _upper_leg := .0
var _lower_leg := .0
var _entry := [Vector3.ZERO,Vector3.ZERO]
var _toe := Vector3.INF
var _roll := .0
var _side := 1.
var _age := .0
var _tempo := 1.
var _frame := .0
var _key := 0
var _land := false
var _cut := false


func reset():
	weight = .0
	_land = false
	_cut = false
	_toe = Vector3.INF
	_roll = .0
	_age = .0
	_frame = .0
	_key = 0


func launch(rig: Node3D, kind: int) -> bool:
	var actor: Climber = rig.actor
	_cut = true
	if kind!=Climber.Jump.GROUND or actor.hooked or actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE:
		return false
	var speed: float = -rig.pose_basis().z.dot(actor.velocity.slide(Vector3.UP))
	if speed<.89*actor.run_speed or rig._gait.sprint<.86 or rig._burst>.05:
		return false
	reset()
	weight = 1.
	_tempo = APEX/(FPS*actor.velocity.y/actor.jump_gravity-1.)
	var left: Vector3 = rig._frames[rig._bones.BootL]*TOE
	var right: Vector3 = rig._frames[rig._bones.BootR]*TOE
	drive = int(left.y<right.y) if minf(left.y,right.y)<.18 else int(left.z>right.z)
	_side = 2.*drive-1.
	_upper_leg = -rig._rest[rig._bones.KneeL].y
	_lower_leg = -rig._rest[rig._bones.BootL].y
	var pelvis: Transform3D = rig._frames[rig._bones.Hip]
	_offset = pelvis.origin-rig._rest[rig._bones.Hip]
	_pelvis = pelvis.basis.get_euler()
	_torso = (pelvis.basis.inverse()*rig._frames[rig._bones.Chest].basis).get_euler()
	for i in 2:
		var label: String = rig.LABEL[i]
		upper[i] = rig._frames[rig._bones["Arm"+label]].basis
		fore[i] = rig._frames[rig._bones["Elbow"+label]].basis
		var thigh: Transform3D = rig._frames[rig._bones["Thigh"+label]]
		var knee: Transform3D = rig._frames[rig._bones["Knee"+label]]
		var boot: Transform3D = rig._frames[rig._bones["Boot"+label]]
		var start := Vector3(atan2(thigh.basis.y.z,thigh.basis.y.y),atan2(knee.basis.y.z,knee.basis.y.y),
				boot.basis.get_euler().x)
		_entry[i] = start*(180./PI)-(Vector3(36,-102,-68) if i==drive else Vector3(20,-34,2))
		if i!=drive and actor.grounded and absf((boot*TOE).y)<.04 and boot.origin.z<.32:
			_toe = rig.to_global(boot*TOE)
			_roll = smoothstep(.075,.29,boot.origin.z)
	return true


func landing_lead(lead: int) -> int:
	return 1-drive if weight>.0 and not _cut and _frame>=APEX else lead


func follow(actor: Climber, arrival: float, impact: float, busy: bool, dt: float):
	if weight==.0:
		return
	_cut = _cut or busy or actor.hooked or actor.diving or actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE
	if _cut and _age==.0:
		reset()
		return
	_age += dt
	if actor.grounded:
		_cut = _cut or _frame<EXTENSION
		_land = true
	elif _land or (_age>maxf(1.07,1.07/_tempo) and arrival==INF):
		_cut = true
	if _cut:
		weight = move_toward(weight,.0,dt*11.)
		return
	if _land:
		_frame = CONTACT+impact*FPS
		weight = minf(weight,1.-smoothstep(.165,.305,impact))
		if actor.velocity.slide(Vector3.UP).length()<7.:
			weight = move_toward(weight,.0,dt*9.)
	else:
		_advance(arrival,-actor.velocity.y,actor.air_braking,actor.jump_gravity,dt)
	if weight==.0:
		return
	_key = clampi(FRAMES.bsearch(_frame,false)-1,0,FRAMES.size()-2)
	takeoff = smoothstep(-.012,.093,_age)
	shift = _sample(SHIFT)*.001
	shift.x *= _side
	if _land and impact<.15:
		var downhill := actor.get_floor_normal().dot(actor.velocity.slide(Vector3.UP).normalized())
		shift.y -= .42*clampf(downhill,.0,.32)*(1.-smoothstep(.05,.15,impact))
	if _toe.is_finite():
		shift.y -= .016*_roll*(1.-smoothstep(.0,3.,_frame))
	else:
		shift = _offset.lerp(shift,takeoff)
		shift.y -= .059*(1.-smoothstep(.0,3.,_frame))
	var pose := _sample(TORSO)*(PI/180.)
	hip = _pelvis.lerp(Vector3(-.74*pose.x-.12*absf(pose.y),pose.y*_side,.24*pose.y*_side),takeoff)
	spine = _torso.lerp(Vector3(-.51*pose.x,(pose.z-pose.y)*_side,.10*pose.y*_side),takeoff)
	turn = _side*(1.-2.*smoothstep(13.,31.,_frame))
	sweep = turn*lerpf(.87,.41,smoothstep(43.,60.,_frame))
	effort = .88-.57*smoothstep(4.,20.,_frame)+.54*smoothstep(51.,61.,_frame)*(1.-smoothstep(62.,71.,_frame))


func _advance(arrival: float, down: float, braking: bool, gravity: float, dt: float):
	var beat := (_age*FPS-1.)*_tempo
	if braking and beat>APEX:
		beat = APEX+.68*(beat-APEX)
	beat = minf(beat,EXTENSION)
	var rate := 1.5
	if arrival<.35 and down>.0:
		if not braking:
			arrival = 2.*arrival*down/(down+sqrt(down*down+2.*gravity*arrival*down))
		var remaining := 1.+arrival*FPS*_tempo
		beat = maxf(beat,CONTACT-remaining)
		rate = clampf((CONTACT-1.-_frame)/remaining,rate,2.4)
	var step := dt*FPS
	var drift := .28*step if _frame>=APEX else .0
	_frame = minf(CONTACT-1.,clampf(beat,_frame+drift,_frame+rate*step))


func _sample(track: Array) -> Vector3:
	var a := maxi(_key-1,0)
	var b := mini(_key+2,FRAMES.size()-1)
	var t: float = FRAMES[_key]
	var span: float = FRAMES[_key+1]-t
	var pose: Vector3 = track[_key]
	return pose.cubic_interpolate_in_time(track[_key+1],track[a],track[b],
			clampf((_frame-t)/span,.0,1.),span,FRAMES[a]-t,FRAMES[b]-t)


func arm(i: int) -> Vector3:
	return _sample(DRIVE_ARM if i==drive else PUSH_ARM)*(PI/180.)


func boot(i: int, joint: Vector3, body: Transform3D) -> Vector4:
	var s := 2.*i-1.
	var leg := _sample(DRIVE_LEG if i==drive else PUSH_LEG)
	leg += _entry[i]*pow(maxf(.0,1.-_age/.14),2)
	leg.x = clampf(leg.x,-46.,107.)
	leg.y = minf(leg.y,leg.x-10.)
	leg.z = clampf(leg.z,-88.,12.)
	leg *= PI/180.
	var spread := .067+.029*smoothstep(14.,27.,_frame)*(1.-smoothstep(36.,51.,_frame))
	var thigh := Basis.from_euler(Vector3(leg.x,.0,s*spread))
	var shin := Basis.from_euler(Vector3(leg.y,.0,s*.045))
	var ankle := joint-thigh.y*_upper_leg-shin.y*_lower_leg
	if i!=drive and _toe.is_finite() and _frame<1. and not _cut:
		leg.z = lerpf(deg_to_rad(-31.-32.*_roll),leg.z,_frame)
		var roll := body.affine_inverse()*_toe-TOE.rotated(Vector3.RIGHT,leg.z)
		ankle = roll.lerp(ankle,_frame)
	if i!=drive and _frame>=CONTACT and _frame<=CONTACT+4.:
		ankle.x = .156*s
		ankle.y = maxf(.107,.004-TOE.rotated(Vector3.RIGHT,leg.z).y)
		if _frame==CONTACT:
			ankle.z = -.337
	return Vector4(ankle.x,ankle.y,ankle.z,leg.z)
