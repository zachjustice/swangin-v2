extends RefCounted

const Rig := preload("res://scripts/explorer_rig.gd")
const Actor := Rig.Actor
const CONTACT_FADE := Rig.CONTACT_FADE
const FORWARD := Rig.FORWARD
const IK := Rig.IK
const LABEL := Rig.LABEL
const RIGHT := Rig.RIGHT
const UP := Rig.UP


static func pose(rig: Rig, i: int, pelvis: Transform3D, speed: float, hang: float, dt: float):
	var label: String = LABEL[i]
	var s := float(2*i-1)
	var hip := pelvis*rig._rest[rig._bones["Thigh"+label]]
	var ankle := Vector3(s*rig._stance.x,.107,-s*rig._stance.y)
	ankle.z += s*.043*rig._menu
	var angles := Vector3(-.15*rig._pivot.lift[i],rig._pivot.foot[i]-s*rig._stance.z,0)
	if rig._pivot.ready>0:
		ankle.x += s*.021*rig._pivot.guard
		ankle = ankle.rotated(UP,rig._pivot.foot[i])
		ankle.y += .093*rig._pivot.lift[i]
	var cycle := rig._gait.boot(i,angles.x,rig._warning)
	var path := rig._pivot.path(Vector3(cycle.x,cycle.y,cycle.z),s)
	var foot := rig._plant[i]
	ankle = ankle.lerp(path,rig._gait.pace)
	ankle = ankle.lerp(Vector3(.239*s,.107,.264*s),rig._warning*(1-rig._flight))
	angles.x = cycle.w
	if i==1:
		angles.x -= .41*rig._warning
		ankle.y += .071*rig._warning
	angles.y *= 1-.76*rig._gait.pace
	ankle.y += .003
	var ground_step := ankle
	var ground_angles := angles
	var leading := i==rig._lead
	var air := IK.released_foot(s,leading,rig._lead,rig._release_time,rig._air_time,
			.0 if rig._primary else rig._alarm,.0 if rig._primary else rig._drop)
	if hang>0:
		var swing := IK.suspended_foot(s,leading,rig._hold_time,rig._style,rig._flair,rig._descent,rig._tension,rig._through)
		air = air.lerp(swing,hang)
	if rig._leap.weight>.0:
		air = rig._leap.foot(air,s)
	var strike_time := smoothstep(.17,.445,Actor.DASH_PERIOD-rig.actor.dash_cooldown)
	var drive := Vector3(.223,.609-.365*strike_time,-.168-.271*strike_time)
	var trail := Vector3(-.225,.383+.178*strike_time,.661-.051*strike_time)
	air = rig._dive.boot(i,air)
	air = air.lerp(drive if i==1 else trail,rig._burst)
	if rig._air.weight>.0:
		air = air.lerp(rig._air.ankle(s),rig._air.weight)
	if rig._leap.shock>.0 and not rig.actor.hooked:
		var fold := Vector3(.18*s,.43+.14*s,-.22-.075*s)
		air = air.lerp(fold,.76*rig._leap.shock)
	var low_strike := rig._strike.weight*rig._strike.knee
	air = air.lerp(rig._strike.foot(s),low_strike)
	if rig._strike.parry:
		var toward := s==rig._strike.brace_side
		var block := Vector3(s*.29,.687,-.41) if toward else Vector3(s*.24,.39,.385)
		air = air.lerp(block,rig._strike.weight)
	if rig._wall.weight>0:
		air = air.lerp(rig._wall.foot(s),rig._wall.weight)
	var lifted := maxf(rig._flight if not rig.actor.grounded else 0.,hang)
	ankle = ankle.lerp(air,lifted)
	var flex := -.45+.28*rig._swing_arc-.58*rig._through if leading else -.91+.51*rig._through
	flex -= .31*hang*(1-rig._tension)*(1-rig._descent)
	if rig._release_time>0:
		flex += (.34 if leading else .28)*smoothstep(.08,.3,rig._release_time)
	flex = rig._leap.pitch(flex,s)
	flex = lerpf(flex,-.52 if i==1 else -1.11,rig._dive.weight)
	flex = lerpf(flex,-.64+.71*strike_time if i==1 else -.85,rig._burst)
	if rig._air.weight>.0:
		flex = lerpf(flex,rig._air.pitch(s),rig._air.weight)
	flex = lerpf(flex,-.27 if s==rig._strike.side else -.96,low_strike)
	angles = angles.lerp(Vector3(flex,-.28*s,.11*s),lifted)
	var stride := Vector3.ZERO
	if rig._gait.power>.0:
		stride = rig._gait.running_foot(i)
	if rig._gait.power>.0 and rig.actor.grounded:
		ankle = ankle.lerp(Vector3(.128*s,stride.y,-stride.x),rig._gait.power)
		angles.x = lerpf(angles.x,stride.z,rig._gait.power)
	if rig._wall.weight>0:
		angles = angles.lerp(rig._wall.boot(s),rig._wall.weight)
	if rig._preplant>0:
		var reach := Vector3(.19*s,.114,-.25) if leading else Vector3(.21*s,.221,.19)
		ankle = ankle.lerp(reach,rig._preplant)
		angles = angles.lerp(Vector3(.062 if leading else -.49,-s*.075,0),rig._preplant)
	if rig._impact_time<.21:
		if leading:
			var fixed := rig.to_local(rig._support)
			var time := maxf(rig._impact_time,.145*smoothstep(-.1,.56,fixed.z))
			var weight := 1.-smoothstep(.073,.146,time)
			var heel := smoothstep(.035,.102,time)*smoothstep(.3,2.4,speed)
			fixed.z = clampf(fixed.z,-.26,.31)-.049*heel
			fixed.x = clampf(fixed.x*s,.10,.292)*s
			fixed.y = .109+.04*heel
			ankle = ankle.lerp(fixed,weight)
			angles = angles.lerp(Vector3(-.242*heel,-s*.10,0),weight)
		else:
			var t := clampf(rig._impact_time/.119,0,1)
			var weight := 1.-smoothstep(.074,.20,rig._impact_time)
			var recover := Vector3(.21*s,.218+.024*sin(PI*t),.19-.24*t)
			recover.y -= .109*t
			recover.z = lerpf(recover.z,.11,smoothstep(.0,.15,rig._impact_time)*(1.-smoothstep(.4,2.4,speed)))
			ankle = ankle.lerp(recover,weight)
			angles = angles.lerp(Vector3(-.43*(1-t),-s*.13,0),weight)
	var jump := maxf(rig._run_jump.weight,rig._vertical.weight)
	var bound := Vector4.ZERO
	var yaw := .0
	if rig._run_jump.weight>.0:
		bound = rig._run_jump.boot(i,hip,rig.global_transform)
	elif rig._vertical.weight>.0:
		bound = rig._vertical.boot(s,hip,rig._stance)
		yaw = -s*rig._stance.z
	if jump>.0 and rig.actor.grounded:
		ankle = ankle.lerp(Vector3(bound.x,bound.y,bound.z),jump)
		angles = angles.lerp(Vector3(bound.w,yaw,.0),jump)
	if rig.actor.grounded and not rig.actor.hooked and rig._warning<.01 and rig._preplant<.01 and rig._wall.weight<.01:
		var rest := Vector3(s*rig._stance.x,0.,-s*rig._stance.y)
		ankle = foot.place(rig.global_transform,rig.actor.body_scale,ankle,angles,speed,rig._plant[1-i],rest,rig._impact_time,dt,rig._gait.power)
		angles.y = foot.yaw
	else:
		foot.reset()
	var supporting := leading and rig._run_jump.weight==1. and rig._impact_time<.075
	var pressure := .0
	if leading and rig._primary and (rig.actor as Rig.Climber).solo and rig.actor.is_on_floor():
		pressure = (1.-smoothstep(.018,.046,rig._impact_time))*(1.-smoothstep(.82,.96,rig.actor.get_floor_normal().y))
	ankle = rig._ground.place(i,ankle,rig,rig.actor.grounded,dt,supporting or rig._first or rig._impact_time<.002,pressure)
	var offset := ankle-hip
	var pole := (FORWARD+RIGHT*s*.24).rotated(UP,rig._pivot.foot[i]*.66)
	pole = pole.lerp(RIGHT.cross(offset).normalized(),maxf(rig._gait.power,rig._run_jump.weight))
	if rig._air.weight>.0:
		pole = pole.rotated(RIGHT,-2.12*rig._air.pitch_weight*rig._air.weight)
	pole = rig._wall.knee(s,pole)
	if rig._climb.weight>0 or rig._climb.dangle>.0:
		offset = rig._climb.foot(i,ankle)-hip
		angles = rig._climb.boot(i,angles)
		pole = rig._climb.knee(i,s,pole)
	var reaction := maxf(.0,rig._leg_hit*s)
	if reaction>.0:
		pole += Vector3(.49*s,.0,-.27)*reaction
		if not rig.actor.grounded:
			angles.x -= .27*reaction
	var last_boot := rig._frames[rig._bones["Boot"+label]]
	var previous := last_boot.origin
	var sole := rig._ground.orient(i,angles)
	var pivot := maxf(.0,s*rig._heel)
	if pivot>.0:
		var toe := Vector3(0,-.102,-.148)
		var turned := sole*Basis.from_euler(Vector3(-.245,-.19*s,.0)*pivot)
		offset += sole*toe-turned*toe
		sole = turned
	var boot := _solve_leg(rig,label,pelvis,offset,pole,sole,false)
	var stepping := rig._primary and rig.actor.hooked and (rig.actor.grounded or rig._arc.landing>.0)
	var follow := rig._wall.weight<1. and rig._climb.weight==.0 and (rig._strike.weight==.0 or stepping) and rig._dive.weight==.0
	if not rig.actor.grounded and rig._wall.weight<1. and rig._climb.weight<1.:
		var shape := hip+offset
		jump *= 1.-smoothstep(.0,.95,rig._climb.dangle)
		var swing := follow and (hang>.0 or rig._release_time>.0 or rig._arc.brace>.0)
		var stagger := .0
		if swing:
			var weight := maxf(1.-smoothstep(.73,1.,rig._burst),rig._arc.landing if stepping else .0)
			weight *= (1.-rig._air.weight*rig._air.pitch_weight)*(1.-rig._wall.weight)*(1.-rig._leap.weight)
			shape = ankle.lerp(rig._arc.ankle(ankle,s,leading,hip),weight)
			angles.x = lerpf(angles.x,rig._arc.pitch(angles.x,leading),weight)
			stagger = weight*rig._arc.weight*rig._arc.across*(1.-rig._arc.brace)
		if rig._gait.power>.0:
			shape = shape.lerp(Vector3(.128*s,stride.y,-stride.x),rig._gait.power)
			angles.x = lerpf(angles.x,stride.z,rig._gait.power)
		var contact := maxf(maxf(rig._wall.weight,rig._climb.weight),maxf(rig._preplant,rig._arc.landing))
		var free := (1.-contact)*(1.-low_strike)
		shape.x = lerpf(shape.x,hip.x,.82*lifted*(2.-lifted)*free)
		stagger *= free
		var turn := rig._arc.knee_turn()*stagger
		if stagger>.0:
			shape = shape.lerp(hip+rig._arc.trailing(s,leading)+RIGHT*(s*.042),stagger)
			angles.y += turn
			angles.x = lerpf(angles.x,-.54-.46*rig._arc.load-.24*rig._arc.rise,stagger)
		if s==rig._leap.side:
			var swap := rig._leap.second*rig._leap.tuck*(1.-rig._leap.drive)
			shape.y -= .27*swap*(1.-rig._air.weight)*free
		angles += Vector3(0,.19*s,-.07*s)*lifted*free
		if jump>.0:
			shape = shape.lerp(Vector3(bound.x,bound.y,bound.z),jump)
			angles = angles.lerp(Vector3(bound.w,yaw,.0),jump)
		shape += Vector3(.146*s,.139,.199)*reaction*free
		if rig._climb.weight>.0 and not rig._first:
			shape = previous.move_toward(shape,13.*dt)
		elif follow and not rig._first:
			shape = previous.move_toward(shape,(14. if swing else 12.)*dt)
		var across := RIGHT.rotated(UP,turn) if turn!=.0 else RIGHT
		pole = pole.lerp(across.cross(shape-hip).normalized(),(1.-pow(1.-rig._flight,5.))*free)
		if jump>.0:
			pole = pole.lerp(RIGHT.cross(shape-hip).normalized(),jump)
		boot = _solve_leg(rig,label,pelvis,shape-hip,pole,rig._ground.orient(i,angles),true)
	elif follow and (rig.actor.hooked or rig._arc.planted>.0):
		var stance := ankle
		var boot_angles := angles
		if rig.actor.hooked:
			var weight := smoothstep(.025,.105,rig._arc.contact)
			stance = rig._arc.landing_step(s,leading).lerp(ground_step,weight)
			stance.y += rig._ground.slope[i].y*(weight if rig._arc.rim!=.0 else 1.)
			var plant := -rig._arc.rim*.51 if rig._arc.rim!=.0 else (.0 if leading else -.44)
			boot_angles = Vector3(plant,-s*.08,.0).lerp(ground_angles,weight)
		var desired := rig._ground.orient(i,boot_angles)
		if rig._arc.planted>.0:
			var support := rig._arc.footing.place(i,ground_step,rig,true,dt,true)
			stance = stance.lerp(support,rig._arc.planted)
			if rig.actor.hooked:
				stance.y += .04*sin(PI*rig._arc.planted)
			desired = desired.slerp(rig._arc.footing.orient(i,ground_angles),rig._arc.planted)
		if not rig._first:
			stance = previous.move_toward(stance,14.*dt)
		boot = _solve_leg(rig,label,pelvis,stance-hip,pole,desired,true)
	if leading and rig._swing_toe.is_finite() and not rig.actor.hooked and rig._impact_time<.14:
		var toe := boot*Vector3(0,-.102,-.148)
		if rig._impact_time==.0:
			rig._swing_toe = rig.to_global(toe)
		else:
			var lock := rig.to_local(rig._swing_toe)-toe
			var hold := (1.-smoothstep(.07,.14,rig._impact_time))*(1.-smoothstep(.05,.16,lock.length()))
			if hold>.0:
				boot = _solve_leg(rig,label,pelvis,boot.origin+lock*hold-hip,pole,boot.basis,true)
	var carry := rig._strike.weight>.0
	if rig.actor.grounded:
		carry = carry or (rig._flight>.0 and rig._impact_time>.21 and not rig.actor.hooked)
	else:
		carry = carry or rig._burst>.0 or (rig.actor.hooked and rig._arc.contact>.0)
	if not rig._first and (rig._arc.toe_time>.0 or (rig._primary and carry)):
		var span := dt
		if rig._arc.toe_time>.0 and not (rig.actor.grounded or rig.actor.hooked):
			span /= 1.+minf(rig._contact_blend,dt*CONTACT_FADE)
		var leaving := rig._arc.toe_off(last_boot,boot,span)
		if leaving!=boot:
			boot = _solve_leg(rig,label,pelvis,leaving.origin-hip,pole,leaving.basis,true)
	rig.tips[i*2+1] = rig.to_global(boot*Vector3(0,-.038,-.177))


static func _solve_leg(rig: Rig, label: String, pelvis: Transform3D, offset: Vector3, pole: Vector3,
		desired: Basis, visual: bool) -> Transform3D:
	var mid := IK.bend(offset,pole,-rig._rest[rig._bones["Knee"+label]].y,-rig._rest[rig._bones["Boot"+label]].y)
	var axis := offset.cross(pole).normalized()
	var thigh := IK.along(mid,axis)
	var calf := IK.along(offset-mid,axis)
	if visual:
		rig._skin("Thigh"+label,pelvis.basis.inverse()*thigh)
		rig._skin("Knee"+label,thigh.inverse()*calf)
		return rig._skin("Boot"+label,calf.inverse()*desired)
	rig._set_pose("Thigh"+label,pelvis.basis.inverse()*thigh)
	rig._set_pose("Knee"+label,thigh.inverse()*calf)
	return rig._set_pose("Boot"+label,calf.inverse()*desired)
