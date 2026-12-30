extends RefCounted

const Rig := preload("res://scripts/explorer_rig.gd")
const Kit := preload("res://scripts/arsenal.gd")
const Gear := preload("res://scripts/explorer_gear.gd")
var kit: Kit
var gear := Gear.new()
var cut := preload("res://scripts/explorer_cut.gd").new()
var enabled := false
var started := false
var carrying := false
var pitch := .0
var yaw := .0
var kick := .0
var load := .0
var draw := 1.
var weapon := 0
var _raised := 1.
var stance := .0
var _travel := .0
var _side := 1.
var _pain := .0
var _blow := Vector3.ZERO
var _roll := .0
var _shock := .0
var _shoulder := .0
var _leg := .0
var _brace := .0
var _lean_side := 1.
var _body := .0
var _planted := .0
var _forward_foot := 1.
var _previous_hit := .0
var _marks: Array[Transform3D] = []
var _bones: Array[int] = []
var _slots: Array[StringName] = [&"scar_a",&"scar_b",&"scar_c"]


func prepare(rig: Rig, dt: float):
	var actor := rig.actor as Rig.Climber
	enabled = actor!=null and actor.kit.enabled and not rig.greeting and not rig.celebrating
	started = enabled and kit!=actor.kit
	if gear.model:
		gear.model.visible = enabled
	if not enabled:
		if kit!=null:
			_clear(rig)
		carrying = false
		stance = .0
		kit = null
		return
	if started:
		_clear(rig)
		kit = actor.kit
		_raised = .0 if rig._menu>.05 else 1.
		gear.setup(rig)
	gear.heat = move_toward(gear.heat,float(kit.beam),dt*(4.4 if kit.beam else 1.48))
	cut.follow(kit,dt)
	_planted = (1.-rig._gait.pace)*(1.-rig._flight) if actor.grounded and not actor.hooked else .0
	_forward_foot = 1. if rig._stance.y>=.0 else -1.
	rig._heel = -_forward_foot*_planted*cut.front
	carrying = not actor.dead and not _climbing(rig)
	weapon = kit.pending if kit.switch_left>.0 and kit.switch_left<.2 else kit.weapon
	draw = .0
	kick = (1.-smoothstep(.014,.081,kit.shot_age))*float(weapon==Kit.Weapon.RIFLE)
	gear.recoil = kick
	load = gear.reload_pose(rig,kit,dt)
	_shoulder = move_toward(_shoulder,float(kit.aiming or kit.firing),dt*7.1)
	gear.firm = _shoulder if weapon!=Kit.Weapon.SWORD else .0
	_react(rig,dt)
	rig._pain = _pain
	rig._resolve = maxf((.54 if weapon==Kit.Weapon.LASER else .36)*_shoulder,.8*cut.weight)
	if kit.hit_left>_previous_hit and kit.hit_zone!="head" and kit.hit_at.is_finite():
		_mark(rig)
	_previous_hit = kit.hit_left


func _react(rig: Rig, dt: float):
	var age := Kit.HIT_TIME-kit.hit_left
	var beam := kit.hit_kind=="laser"
	if not beam or _brace==.0:
		_lean_side = kit.hit_side
	_brace = move_toward(_brace,.48 if beam and age<.052 else .0,dt*5.8)
	var force := .0 if beam else minf(1.,kit.hit_power*2.15)
	var first := force*(1.-smoothstep(.022,.094,age))
	var delay := .0 if kit.hit_zone=="torso" else .022
	var recovery := age*.54 if kit.hit_kind=="sword" else age
	var response := smoothstep(delay,delay+.04,age)*(1.-smoothstep(.045,.11,recovery))
	_body = lerpf(_body,maxf(_brace,force*response),1.-exp(-58.*dt))
	_pain = lerpf(_pain,maxf(_body,first),1.-exp(-67.*dt))
	_shock = maxf(first,_body*.64)*float(kit.hit_zone=="head")
	var limb := maxf(first,_brace)
	_leg = limb*float(kit.hit_zone=="leg")
	gear.arm_hit = limb*kit.hit_side*float(kit.hit_zone=="arm")
	_blow = rig.global_basis.inverse()*kit.hit_dir*_body
	_roll = lerpf(_roll,_lean_side*_body,1.-exp((-13. if beam else -62.)*dt))
	rig._leg_hit = _leg*kit.hit_side


func _climbing(rig: Rig) -> bool:
	if kit.firing or kit.aiming or kit.sword_phase!=Kit.Phase.IDLE:
		return false
	var grip := (rig.actor as Rig.Climber).grip
	return grip.mode!=Rig.Climber.SurfaceGrip.Mode.FREE or rig._climb.grip_load>.0


func support(rig: Rig, dt: float):
	if not enabled:
		return
	carrying = not _climbing(rig)
	_raised = move_toward(_raised,float(carrying),dt*(9. if kit.aiming else 7.5))
	if kit.firing or kit.sword_phase==Kit.Phase.ACTIVE:
		_raised = 1.
	var follow := maxf(rig._arc.weight,rig._air.weight)*(1.-_shoulder)*(1.-cut.weight)
	_travel = move_toward(_travel,follow,dt*7.)
	var ready := smoothstep(.0,1.,_raised)
	stance = ready*(1.-.91*_travel)
	draw = smoothstep(.006,.2,absf(kit.switch_left-.2))*ready
	gear.reach_dt = dt if carrying and ready<1. else .0
	gear.switch_dt = dt if kit.switch_left>.0 else .0


func _clear(rig: Rig):
	_marks.clear()
	_bones.clear()
	for slot in _slots:
		rig._animal.set_instance_shader_parameter(slot,Vector4.ZERO)
	_previous_hit = .0
	_pain = .0
	_body = .0
	_brace = .0
	_roll = .0
	gear.arm_hit = .0
	gear.trigger(.0)
	rig._pain = .0
	rig._resolve = .0
	rig._leg_hit = .0
	rig._heel = .0
	cut = preload("res://scripts/explorer_cut.gd").new()
	gear.heat = .0
	_travel = .0
	_shoulder = .0
	_side = 1.


func _mark(rig: Rig):
	var point := Basis(Vector3.UP,-rig._old_yaw-rig.rotation.y)*(kit.hit_at-rig._old_position)
	var label := "R" if kit.hit_side>0 else "L"
	var joints := ["Chest","Waist","Hip"]
	if kit.hit_zone=="leg":
		joints = ["Thigh"+label,"Knee"+label,"Boot"+label]
	if kit.hit_zone=="arm":
		joints = ["Arm"+label,"Elbow"+label]
	var selected: int = rig._bones[joints[0]]
	for key in joints:
		var i: int = rig._bones[key]
		if point.distance_squared_to(rig._frames[i].origin)<point.distance_squared_to(rig._frames[selected].origin):
			selected = i
	_marks.push_front(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.066+.055*kit.hit_power)),
			rig._frames[selected].affine_inverse()*point))
	_bones.push_front(selected)
	if _marks.size()>_slots.size():
		_marks.pop_back()
		_bones.pop_back()


func finish(rig: Rig, dt: float):
	if not enabled:
		return
	for i in _marks.size():
		var entry := rig._frames[_bones[i]]*_marks[i]
		var p := entry.origin
		rig._animal.set_instance_shader_parameter(_slots[i],Vector4(p.x,p.y,p.z,entry.basis.x.length()))
	if not carrying and draw>.0 and not rig.actor.dead:
		gear.stow(rig,weapon,draw)
	gear.attach(rig,kit,weapon,draw,dt)
	var press := .86 if kit.firing else 1.
	gear.trigger(draw*press if carrying and weapon!=Kit.Weapon.SWORD else .0)
	if rig._first or started:
		gear.model.reset_physics_interpolation()


func turn(rig: Rig, planned: float, dt: float) -> float:
	if not carrying:
		return planned
	var actor := rig.actor
	var d := kit.aim_dir
	if d.length_squared()<.1:
		d = -actor.global_basis.z
	var azimuth := atan2(-d.x,-d.z)
	var motion := actor.velocity
	var speed := Vector2(motion.x,motion.z).length()
	var angle := actor.rotation.y+planned
	if speed>1.:
		var travel := atan2(-motion.x,-motion.z)
		var delta := angle_difference(azimuth,travel)
		if absf(delta)<2.77:
			_side = signf(delta) if delta!=.0 else _side
		else:
			delta = absf(delta)*_side
		var heading := azimuth+clampf(delta,-.94,.94)
		var previous := rig._old_yaw+rig.rotation.y
		angle = lerp_angle(angle,rotate_toward(previous,heading,dt*8.6),smoothstep(1.,4.,speed))
	var gap := clampf(angle_difference(azimuth,angle),-1.08,1.08)
	pitch = asin(clampf(d.y,-1.,1.))
	yaw = -gap
	return angle_difference(actor.rotation.y,azimuth+gap)


func hips(original: Vector3) -> Vector3:
	var hip := original
	hip.y = .37*hip.y+.48*yaw-.085+.46*cut.twist
	hip.y += .256*cut.drive-.16*cut.rear
	hip.y += .098*_roll
	hip.x = clampf(.73*hip.x+.17*pitch-.047*cut.weight,-.69,.34)
	hip.z += .068*_roll
	hip.z -= .12*_forward_foot*(cut.front-cut.rear)*_planted
	return hip


func shift() -> Vector3:
	var sink := .06*_body+.07*_leg+.034*cut.weight+.047*cut.give
	sink += (.068*cut.rear+.123*cut.front)*_planted
	var transfer := (cut.front-cut.rear)*_planted
	var recoil := _blow*.139 if kit.hit_kind=="sword" else Vector3.ZERO
	return recoil+Vector3(.031*_roll+.096*_forward_foot*transfer,-sink,.016*kick+.042*cut.give-.079*transfer)


func spine(pelvis: Transform3D, motion: Vector3, burst: float, tension: float) -> Basis:
	var heading := yaw-.406+.043*kick-.11*load
	var drive := smoothstep(.0,.33,burst)
	var lean := lerpf(.37,.8,drive)*motion.x+.54*pitch-.093-.06*_shoulder+.029*kick
	lean -= .081*drive
	var roll := motion.z*.28-.059*load-.045*_shoulder-.23*tension
	if weapon==Kit.Weapon.LASER:
		heading += .174*_shoulder
		lean = lerpf(lean,.51*pitch-.075,.7*_shoulder)
		roll += .055*_shoulder
	elif weapon==Kit.Weapon.SWORD:
		heading = yaw-.09+cut.twist
		lean += .17*cut.lift-.096*cut.weight+.116*cut.give-.172*cut.front
		roll += -.129*cut.twist
	var local := Basis(Vector3.UP,-yaw)*_blow
	lean += .217*local.z+.04*_shock
	roll += -.165*local.x-.228*_roll
	heading += .146*_roll*local.z+.188*_roll
	var relative := pelvis.basis.inverse()*Basis.from_euler(Vector3(lean,heading,roll))
	var joints := relative.get_euler()
	joints.x = clampf(joints.x,-.79,.83)
	joints.y = clampf(joints.y,-1.09,.98)
	joints.z = clampf(joints.z,-.49,.49)
	return Basis.from_euler(joints)


func gaze() -> Vector3:
	var tuck := _shoulder if weapon==Kit.Weapon.RIFLE else .0
	var tilt := .028*kick-.076*tuck+.245*_shock+.08*_blow.z
	return Vector3(pitch+tilt-.18*load,yaw-.126*_roll,.112*tuck-.33*_shock*_lean_side-.086*_roll)


func carry(rig: Rig, chest: Transform3D):
	var axis := Basis.from_euler(Vector3(pitch,yaw,.0))
	if kit.aim_dir.length_squared()>.1 and (kit.firing or kit.beam_time>.0):
		var target := (rig.global_basis.inverse()*kit.aim_dir).normalized()
		axis = Basis(Quaternion(-axis.z.normalized(),target))*axis
	if _travel>.0 and not kit.firing and kit.beam_time==.0 and kit.sword_phase==Kit.Phase.IDLE:
		var low := chest.basis*Basis.from_euler(Vector3(-.17,.31,.0))
		axis = Rig.IK.follow_arm(axis,low,false,_travel*.028)
	var socket := chest*Vector3(rig._rest[rig._bones.ArmR].x+.061,.151,.0)
	var tool: Transform3D
	if weapon==Kit.Weapon.SWORD:
		tool = Transform3D(axis*Basis.from_euler(cut.angles),chest.origin+axis*cut.point)
	else:
		var rise := kick*smoothstep(.0,.019,kit.shot_age)
		var free := .0 if kit.firing else load
		var turn := Vector3(.033*rise+.11*free,.004*rise*signf(kit.recoil.x)+.23*free,-.43*load)
		var run := rig._gait.pace*(1.-rig._flight)*(1.-_shoulder)*(1.-load)
		if weapon==Kit.Weapon.RIFLE and not kit.firing:
			turn += Vector3(-.23,.035,-.065)*run
		var basis := axis*Basis.from_euler(turn)
		var side := .034*smoothstep(.37,1.2,pitch)
		var stock := Vector3(-.009+side,.017+.022*_shoulder,-.027+.038*kick)
		if weapon==Kit.Weapon.RIFLE:
			stock.y -= .086*run
			stock += Vector3(.042,.057,-.017)*_shoulder*rig._arc.weight
		else:
			stock.z -= .032*_shoulder
		stock.y -= .073*load
		tool = Transform3D(basis,socket+basis*stock)
	gear.hold(rig,kit,chest,tool,weapon,draw,cut)
