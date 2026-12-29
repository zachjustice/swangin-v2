extends RefCounted

const Rig := preload("res://scripts/explorer_rig.gd")
const Climber := Rig.Climber
const FORWARD := Rig.FORWARD
const GRIP_RELEASE := Rig.GRIP_RELEASE
const IK := Rig.IK
const LABEL := Rig.LABEL
const PALM := Rig.PALM
const RIGHT := Rig.RIGHT
const UP := Rig.UP


static func pose(rig: Rig, i: int, run: float, hang: float, dt: float, physical := false):
	var label: String = LABEL[i]
	var s := float(i*2-1)
	var assist := rig._support_load if physical else rig._assist
	var reaching := hang if i==1 else 0.0
	var swing := rig._gait.swing(s)
	var sway := .017*sin(rig._clock*2.61-.3*s)
	var load := hang if i==1 else hang*assist
	var shoulders := rig._frames[rig._bones[&"Chest"]].basis
	var shoulder_lift := (.041*rig._arc.cast+.031*rig._extend)*i
	if rig.celebrating:
		shoulder_lift = .012*rig._portrait.breath-.017*rig._portrait.exhale
		shoulder_lift += .026*rig._portrait.reach if i==1 else -.008*rig._cheer
	var roll := Vector3(-.02*run,.075*swing*run,.13*reaching+.16*s*hang*rig._tension)
	var strain := rig._climb.shoulder(i) if rig._climb.weight>.0 else Vector3.ZERO
	var clavicle: Transform3D
	var clavicle_shift := Vector3.ZERO
	var take_up := Vector3.ZERO
	if physical:
		var lift := shoulder_lift+.034*reaching+.26*sway+.039*hang*assist
		clavicle = rig._capsule("Clavicle"+label,Basis.from_euler(roll),UP*lift+strain)
	else:
		var local_pull := shoulders.inverse()*rig._arc.pull
		var shift := Vector3(s*.04,.016,-.016)+local_pull*(.058+.021*rig._arc.force)
		shift.x += s*.013*rig._arc.weight
		shift = shift.lerp(Vector3(s*.071,.061+s*.025,-.060),assist)
		if load>0 and rig._arc.take_up>0:
			take_up = local_pull*.035*rig._arc.take_up*pow(1.-rig._wall.weight,2.)*load
		shift = shift.lerp(UP*(.034*float(i)+.039),rig._wall.weight)
		clavicle_shift = UP*(shoulder_lift+.26*sway)+RIGHT*.037*rig._cheer*i+shift*load+strain
		if rig._climb.weight>.0:
			var base := rig._rest[rig._bones["Clavicle"+label]]+clavicle_shift
			var arm := base+Basis.from_euler(roll)*rig._rest[rig._bones["Arm"+label]]
			var span := -rig._rest[rig._bones["Elbow"+label]].y-rig._rest[rig._bones["Hand"+label]].y
			var joint := rig._frames[rig._bones.Chest]*arm
			clavicle_shift += shoulders.inverse()*rig._climb.extend(i,joint,span-.006)
		clavicle = rig._angles("Clavicle"+label,roll,clavicle_shift)
	var shoulder := clavicle*rig._rest[rig._bones["Arm"+label]]
	if take_up!=Vector3.ZERO and (i==1 or rig._support_load>0):
		shoulder += shoulders*take_up
	var weight := 1.-.58*s*rig._style
	var upper := Vector3(rig._carriage.x*weight+sway,-s*.08,s*(rig._carriage.y+sway))
	var elbow := Vector3(rig._carriage.z*weight+sway,.07*s,-s*.062)
	upper = upper.lerp(Vector3(-.24-.12*s,.16*s,.36*s),rig._pivot.ready)
	elbow = elbow.lerp(Vector3(.77-.14*s,.06*s,-.13*s),rig._pivot.ready)
	var footing := smoothstep(.28,.68,rig._ground.incline.length())
	if footing>0:
		var bank := rig._ground.incline
		var brace := clampf(.91*bank.z-.55*bank.x*s,.0,.76)
		upper = upper.lerp(Vector3(-.29+brace+s*.125,-s*.12,(.91+.26*s*bank.x+.15*s)*s),footing)
		elbow = elbow.lerp(Vector3(.54+.74*brace-.36*s*bank.x,.16*s,-.18*s),footing)
	upper = upper.lerp(rig._gait.upper(s,swing),run)
	elbow = elbow.lerp(rig._gait.elbow(s,swing),run)
	if rig._gait.stop>.001:
		var check := s==rig._gait.arm_ahead
		upper = upper.lerp(Vector3(.39 if check else -.99,-.12*s,.64*s),rig._gait.stop)
		elbow = elbow.lerp(Vector3(1.52 if check else .64,.1*s,-.12*s),rig._gait.stop)
	var flight := maxf(hang,rig._flight)
	var spread := .87+.19*rig._style+.29*(1.0-smoothstep(-9,1,rig.actor.velocity.y))
	upper = upper.lerp(Vector3(-.38+.18*s+.1*sin(rig._clock*4.82),.14*s,s*spread),flight)
	elbow = elbow.lerp(Vector3(.39,.11*s,-.095*s),flight)
	if rig._leap.stride>.001:
		var forward := i!=rig._lead
		var reach := .73-.34*rig._leap.fall if forward else -1.26+.31*rig._leap.fall
		var open := .82-.29*rig._leap.fall+.21*rig._leap.bank*s
		upper = upper.lerp(Vector3(reach,-.131*s,open*s),rig._leap.stride)
		elbow = elbow.lerp(Vector3(1.56 if forward else .53,.08*s,-.12*s),rig._leap.stride)
	if rig._release_time>0:
		var lift := smoothstep(.025,.19,rig._release_time)*(1-smoothstep(.20,.54,rig._release_time))
		upper = upper.lerp(Vector3(-.48+.33*s,-.18*s,s*(1.43+.19*s)),lift)
		if not rig._primary:
			var beat := rig._release_time*9.1+s*1.4
			upper = upper.lerp(Vector3(.61*sin(beat),-.16*s,s*(1.74+.39*sin(beat))),rig._alarm)
			elbow = elbow.lerp(Vector3(.67+.26*cos(beat),0,-.09*s),rig._alarm)
		upper = upper.lerp(Vector3(.51-.14*s,-.08*s,1.03*s),rig._wall.release)
		elbow = elbow.lerp(Vector3(1.08,.1*s,-.19*s),rig._wall.release)
	if rig._drop>0 and not rig._primary:
		var beat := rig._air_time*8.8+s*1.58
		upper = upper.lerp(Vector3(.58*sin(beat),-.16*s,s*(1.91+.43*cos(beat))),rig._drop)
		elbow = elbow.lerp(Vector3(.56+.3*cos(beat),0,-.074*s),rig._drop)
	if rig._air.weight>.0:
		upper = upper.lerp(rig._air.upper(s),rig._air.weight)
		elbow = elbow.lerp(rig._air.elbow(s),rig._air.weight)
	if rig._leap.weight>.0:
		upper = rig._leap.upper(upper,s)
		elbow = rig._leap.forearm(elbow,s)
	if rig._leap.shock>.0:
		upper = upper.lerp(Vector3(-.52,-.12*s,.54*s),rig._leap.shock)
		elbow = elbow.lerp(Vector3(1.94,.09*s,-.13*s),rig._leap.shock)
	var absorb := rig._brace*(1.-.84*maxf(rig._leap.stride,rig._gait.sprint*rig._gait.pace))
	upper = upper.lerp(Vector3(-.67+s*.23,-s*.11,.61*s),absorb)
	elbow = elbow.lerp(Vector3(.84-.16*s,.10*s,-.091*s),absorb)
	var windup := Vector3(-.32-.74*s,-.22*s,.53*s)
	upper = upper.lerp(windup,rig._warning)
	elbow = elbow.lerp(Vector3(1.75-.40*s,0,-.19*s),rig._warning)
	upper = upper.lerp(Vector3(-.94+.36*s,-s*.10,.72*s),rig._burst)
	elbow.x = lerpf(elbow.x,.58,rig._burst)
	if i==0:
		upper.z += .24*rig._extend
		elbow.x += .38*rig._extend
	upper = upper.lerp(Vector3(.42+.17*s,-.21*s,1.08*s),rig._stagger)
	elbow.x = lerpf(elbow.x,1.05,rig._stagger)
	var cast := not physical and i==1 and rig.actor.hooked
	if cast and reaching<1.:
		elbow.x = maxf(elbow.x,1.64)
	var upper_basis := Basis.from_euler(upper)
	var fore_basis := Basis.from_euler(elbow)
	if rig._air.reach>.0 and rig._air.weight>.0:
		var arm := clavicle.basis*upper_basis
		var high := rig._air.extend(arm,s,false)
		var fore := rig._air.extend(arm*fore_basis,s,true)
		upper_basis = clavicle.basis.inverse()*high
		fore_basis = high.inverse()*fore
	if rig._gait.power>.0:
		var drive := rig._gait.running_arm(i)
		var high := Basis.from_euler(Vector3(drive.x,.0,s*drive.z))
		var spread_out := lerpf(.14,.025,smoothstep(-.7,.76,drive.x))
		var fore := Basis.from_euler(Vector3(drive.y,.0,spread_out*s))
		var level := Basis.IDENTITY.slerp(clavicle.basis.inverse(),rig._gait.power)
		upper_basis = level*Basis.from_euler(upper.lerp(Vector3(drive.x,.0,s*drive.z),rig._gait.power))
		fore_basis = fore_basis.slerp(high.inverse()*fore,rig._gait.power)
	var fingers := clampf(.26+(.26+.61*rig._gait.sprint)*run-.21*flight+rig._warning+1.15*rig._burst,0,1.45)
	fingers = lerpf(fingers,1.28,rig._leap.reach if rig._leap.side!=s else rig._leap.tuck)
	var guard := rig._pivot.guard*(1.-rig._flight)*(1.-rig._burst)*(1.-rig._warning)*(1.-rig._stagger)
	if guard>0:
		var block := IK.guard(rig._frames[rig._bones[&"Chest"]],clavicle.basis,shoulder,s)
		upper_basis = upper_basis.slerp(block[0],guard)
		fore_basis = fore_basis.slerp(block[1],guard)
		fingers = lerpf(fingers,1.47,guard)
	var palm := Vector3(-.053,0,.04*s)
	palm += Vector3(-.082+.175*s*cos(TAU*rig._gait.phase-1.1),-.078*s,.04*s)*run
	if rig._run_jump.weight>.0:
		var drive := rig._run_jump.arm(i)
		var open := lerpf(.29,.072,smoothstep(-.74,.87,drive.x))
		var high := Basis.from_euler(Vector3(drive.x,.0,s*drive.z))
		var fore := Basis.from_euler(Vector3(drive.y,.0,s*open))
		high = rig._run_jump.upper[i].slerp(high,rig._run_jump.takeoff)
		fore = rig._run_jump.fore[i].slerp(fore,rig._run_jump.takeoff)
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*high,rig._run_jump.weight)
		fore_basis = fore_basis.slerp(high.inverse()*fore,rig._run_jump.weight)
		fingers = lerpf(fingers,1.12+.2*rig._run_jump.effort,rig._run_jump.weight)
		palm = palm.lerp(Vector3(-.09,-.045*s,.032*s),rig._run_jump.weight)
	if rig._vertical.weight>.0:
		var lift := rig._vertical.arm(s)
		var arm := Basis.from_euler(Vector3(lift.x,-rig._vertical.sweep*s,lift.z*s))
		var bend := Basis.from_euler(Vector3(lift.y,.04*s,-.12*s))
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*arm,rig._vertical.weight)
		fore_basis = fore_basis.slerp(bend,rig._vertical.weight)
		fingers = lerpf(fingers,rig._vertical.fingers,rig._vertical.weight)
		palm = palm.lerp(Vector3(-.13,-.14*s,.08*s),rig._vertical.weight)
	if footing>0:
		palm += Vector3(-.45,s*.85,.34*s)*footing*maxf(.0,-rig._ground.incline.x*s)
	if i==1 and rig._burst>0:
		palm.y += .48*rig._burst
		var strike := IK.along(Vector3(.12,-.18,-.98),RIGHT)
		var follow := IK.along(Vector3(-.07,.12,-.98),RIGHT)
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*rig._pivot.reach(strike),rig._burst)
		fore_basis = fore_basis.slerp(strike.inverse()*follow,rig._burst)
	if rig._strike.weight>0:
		var aim := rig._strike.aim(s,shoulder,clavicle.basis,upper_basis,fore_basis,shoulders,physical)
		upper_basis = aim[0]
		fore_basis = aim[1]
		fingers = lerpf(fingers,1.60,rig._strike.weight)
	if rig._dive.weight>0:
		var tuck := rig._dive.reach*(1.-smoothstep(.0,.95,rig._strike.weight))
		upper_basis = upper_basis.slerp(rig._dive.arm(i),tuck)
		fore_basis = fore_basis.slerp(rig._dive.elbow(s),tuck)
	var palm_basis := Basis.from_euler(palm)
	if reaching>0 or assist>0:
		var toward := rig.to_local(rig._last_hook)-shoulder
		var d := toward.normalized()
		if rig._overhead>0 and rig._hold_time<.22:
			var sling := rig._overhead*(1.-smoothstep(.058,.22,rig._hold_time))
			d = d.lerp(Vector3(.51,.80,-.31),sling).normalized()
		if physical:
			d = IK.capsule_reach(d,rig._through,assist)
		else:
			var head := rig._frames[rig._bones.Head]*Vector3(0,.16,-.015)
			var clear := IK.around_head(d,head-shoulder,shoulders.x)
			d = (shoulders*IK.clear_temple(shoulders.inverse()*d,rig._through,assist)).lerp(
					clear,rig._arc.weight*(1.-rig._wall.weight)).normalized()
		var humerus := -rig._rest[rig._bones["Elbow"+label]].y
		var radius := -rig._rest[rig._bones["Hand"+label]].y
		var length := minf(toward.length(),humerus+radius-.006)
		if not physical and i==1:
			length -= .157*rig._arc.transfer
		var target := d*maxf(.08,length)
		var cuff := Basis.IDENTITY
		if assist>0:
			var grip := rig._wall.grip(rig._frames[rig._bones[&"Chest"]],rig.to_local(rig._last_hook),s,PALM,
					rig._descent,physical,rig._arc.weight)
			cuff = grip.basis
			var stack := grip.origin-shoulder
			var joining := assist if physical else smoothstep(.14,1.,assist)
			target = target.lerp(stack,joining) if i==1 else stack
			reaching = hang if i==1 else assist*hang
		if not physical and reaching>=.999 and not rig._first:
			var last := rig._frames[rig._bones["Hand"+label]].origin-shoulder
			target = last.move_toward(target,13.*dt)
		var pole := Vector3.ZERO if physical else shoulders*Vector3(s*1.3,-.48,-.43)
		var arm := IK.reach(clavicle.basis*upper_basis,fore_basis,target,s,
				reaching,humerus,radius,rig._wall.weight,rig._wall.release,pole)
		fingers = lerpf(fingers,1.12,smoothstep(.0,.13,reaching) if cast else reaching)
		palm_basis = Basis.from_euler(palm.lerp(Vector3(-.62,.14*s,-.123*s),reaching))
		if cast:
			var grip := IK.handle((toward-target).normalized(),s,true,1.)
			palm_basis = palm_basis.slerp(arm[1].inverse()*grip,reaching*rig._arc.weight)
		if not physical and not rig.actor.hooked and rig._strike.weight==.0:
			var elapsed := rig._release_time if rig._release_time>.0 else GRIP_RELEASE*(1.-rig._grip)
			var release := (1.-rig._burst)*(1.-rig._climb.weight)
			release *= 1.-smoothstep(.12,GRIP_RELEASE,elapsed)
			var open := release*smoothstep(.0,.021,elapsed)
			reaching *= 1.-open
			fingers = lerpf(fingers,.09,open)
			if i==1 and rig._release_time>.0 and rig._arc.rise<.15:
				release *= (1.-rig._wall.release)*(1.-rig._leap.shock)
				var sweep := -arm[1].y
				sweep.y = minf(sweep.y,-.43)
				arm[1] = arm[1].slerp(IK.along(sweep,UP),release*smoothstep(.018,.088,rig._release_time))
		upper_basis = clavicle.basis.inverse()*arm[0]
		fore_basis = arm[0].inverse()*arm[1]
		if assist>0:
			palm_basis = palm_basis.slerp(arm[1].inverse()*cuff,assist*hang)
	if not physical and rig._release_time>.0 and rig._release_time<.51:
		var elapsed := rig._release_time
		var lift := maxf(smoothstep(.1,.76,rig._arc.rise),smoothstep(.23,.95,rig._air.rush))
		var carry := lift*smoothstep(.0,.066,elapsed)
		carry *= (1.-smoothstep(.20,.51,elapsed))*(1.-rig._arc.brace)*(1.-rig._burst)*(1.-rig._leap.weight)
		var unfold := smoothstep(.052,.409-.12*rig._air.rush,elapsed)
		var front := i!=rig._lead
		var reach := Vector3(s*.24,rig._arc.pull.y,rig._arc.pull.z)
		var height := .18+.36*rig._air.rush if front else .18
		reach = reach.lerp(Vector3(s*.71,height,-.87 if front else .49),unfold)
		var high := IK.along(reach,RIGHT)
		var fore := IK.along(reach+Vector3(.0,.31+.44*unfold*float(not front),-.53*unfold),RIGHT)
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*high,carry)
		fore_basis = fore_basis.slerp(high.inverse()*fore,carry)
		palm_basis = palm_basis.slerp(Basis.IDENTITY,carry)
		fingers = lerpf(fingers,.055,carry)
	if rig.actor.name==&"Plum" and i==1 and rig._flight<1.:
		var calm := (1.-run)*(1.-rig._flight)*(1.-rig._warning)*(1.-rig._stagger)*(1.-absorb)*(1.-guard)*(1.-footing)
		var hip := rig._frames[rig._bones[&"Hip"]]
		var toward := hip*Vector3(.211,.162,-.063)-shoulder
		var mid := IK.bend(toward,Vector3(.61,-.15,.27),.304,.258)
		var a := IK.along(mid,RIGHT)
		var b := IK.along(toward-mid,RIGHT)
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*a,calm)
		fore_basis = fore_basis.slerp(a.inverse()*b,calm)
		palm_basis = palm_basis.slerp(b.inverse()*IK.along(Vector3(-.42,-.69,-.57),RIGHT),calm)
	if rig._menu>0:
		if i==1:
			var chest := rig._frames[rig._bones[&"Chest"]]
			var strap := chest*Vector3(.134,.005,-.159)
			var mid := IK.bend(strap-shoulder,chest.basis*Vector3(.50,-1,-.28),
					-rig._rest[rig._bones[&"ElbowR"]].y,-rig._rest[rig._bones[&"HandR"]].y)
			var axis := chest.basis*Vector3(.70,0,-.48)
			var a := IK.along(mid,axis)
			var b := IK.along(strap-shoulder-mid,axis)
			var grasp := chest.basis*IK.along(Vector3(-.44,1,-.09),FORWARD)
			upper_basis = upper_basis.slerp(clavicle.basis.inverse()*a,rig._menu)
			fore_basis = fore_basis.slerp(a.inverse()*b,rig._menu)
			palm_basis = palm_basis.slerp(b.inverse()*grasp,rig._menu)
			fingers = lerpf(fingers,.90,rig._menu)
		else:
			upper_basis = upper_basis.slerp(Basis.from_euler(Vector3(-.25,.13,-.24)),rig._menu)
			fore_basis = fore_basis.slerp(Basis.from_euler(Vector3(.54,.04,.13)),rig._menu)
			fingers = lerpf(fingers,.49,rig._menu)
	if rig._cheer>0 and not rig.actor.dead:
		if i==1:
			var pump := rig._portrait.reach
			var upstroke := Vector3(.43+.19*pump,-.64+1.57*pump,-.46+.18*pump)
			var raised := Vector3(-.42+.51*pump,.95,-.46+.22*pump)
			var a := IK.along(upstroke,RIGHT)
			var b := IK.along(raised,RIGHT)
			upper_basis = upper_basis.slerp(clavicle.basis.inverse()*a,rig._cheer)
			fore_basis = fore_basis.slerp(a.inverse()*b,rig._cheer)
			palm_basis = palm_basis.slerp(b.inverse()*IK.along(raised,Vector3.BACK),rig._cheer)
			fingers = lerpf(fingers,1.54,rig._cheer)
		else:
			upper_basis = upper_basis.slerp(Basis.from_euler(Vector3(-.54,.05,-.52)),rig._cheer)
			fore_basis = fore_basis.slerp(Basis.from_euler(Vector3(.66,.24,.72)),rig._cheer)
	if rig._climb.grip_load>0:
		var pose := rig._climb.arm(i,shoulder,clavicle.basis,upper_basis,fore_basis,palm_basis,
				-rig._rest[rig._bones["Elbow"+label]].y,-rig._rest[rig._bones["Hand"+label]].y)
		upper_basis = pose[0]
		fore_basis = pose[1]
		palm_basis = pose[2]
		fingers = lerpf(fingers,.19,rig._climb.grip_load)
	if physical:
		rig._capsule("Arm"+label,upper_basis)
		rig._capsule("Elbow"+label,fore_basis)
		return
	var wall: bool = rig._primary and rig._climb.on_wall()
	var smooth := rig._primary or rig._arc.weight>.0
	if not rig._first and smooth and (wall or rig._climb.weight<1. or rig.actor.grip.mode==Climber.SurfaceGrip.Mode.FREE):
		var pinned := rig.actor.hooked and reaching>=.999
		var sweep := dt
		if rig._vertical.weight==1.:
			sweep *= 1.-.36*rig._vertical.push
		if cast and not pinned:
			var trailing := rig._frames[rig._bones.HandR].origin.z-rig._frames[rig._bones.ArmR].origin.z
			sweep *= lerpf(1.14,1.,smoothstep(.1,.2,trailing))
		if wall:
			sweep *= 1.7 if rig.actor.grip.mode==Climber.SurfaceGrip.Mode.WALL else 1.35
		elif rig._leap.wall_jump():
			sweep *= .68
		var target := clavicle.basis*upper_basis
		var arm := IK.follow_arm(rig._frames[rig._bones["Arm"+label]].basis,target,pinned,sweep,rig._strike.weight>.0)
		var fore := IK.follow_arm(rig._frames[rig._bones["Elbow"+label]].basis,target*fore_basis,pinned,sweep,rig._strike.weight>.0)
		if i==1 and rig._burst>.0 and not pinned and rig._primary:
			var stop := rig._leap.stop_fist(rig.global_transform,shoulder,arm,fore,
					-rig._rest[rig._bones[&"ElbowR"]].y,-rig._rest[rig._bones[&"HandR"]].y,
					rig.actor,.058)
			arm = stop[0]
			fore = stop[1]
		if wall:
			palm_basis = fore.inverse()*(target*fore_basis)*palm_basis
		elif hang>.0 or rig._strike.weight>.0 or rig._climb.grip_load>.0 or rig._leap.wall_jump() or rig._burst>.0:
			var axis := target*fore_basis if pinned and assist>=.999 else fore
			var turn := dt*(1.05 if hang>0 else 1.23)
			var cuff := IK.follow_arm(rig._frames[rig._bones["Hand"+label]].basis,axis*palm_basis,false,turn)
			palm_basis = fore.inverse()*cuff
		if rig._primary and rig.actor.grip.mode in [Climber.SurfaceGrip.Mode.WALL,Climber.SurfaceGrip.Mode.LEDGE]:
			var clear := rig._climb.clear_glove(rig,i,shoulder,arm,fore,fore*palm_basis,
					-rig._rest[rig._bones["Elbow"+label]].y,-rig._rest[rig._bones["Hand"+label]].y)
			if clear:
				arm = clear[0]
				fore = clear[1]
				palm_basis = clear[2]
		if i==0 and hang>.0 and rig._strike.weight>.0 and not pinned:
			var head := rig._frames[rig._bones.Head]*Vector3(0,.14,-.004)
			var joint := shoulder+arm*rig._rest[rig._bones.ElbowL]
			var fist := (fore*(rig._rest[rig._bones.HandL]+palm_basis*rig._rest[rig._bones.GripL])).normalized()
			var clear := IK.around_head(fist,head-joint,-shoulders.x)
			fore = Basis(Quaternion(fist,clear))*fore
		upper_basis = clavicle.basis.inverse()*arm
		fore_basis = arm.inverse()*fore
	var offset := take_up+UP*rig._shoulder_drop
	if not offset.is_zero_approx():
		rig._skin("Clavicle"+label,Basis.from_euler(roll),clavicle_shift+offset)
	rig._set_pose("Arm"+label,upper_basis)
	rig._set_pose("Elbow"+label,fore_basis)
	var wrist := rig._set_pose("Hand"+label,palm_basis)
	if not offset.is_zero_approx():
		rig._capsule("Arm"+label,upper_basis)
		rig._capsule("Elbow"+label,fore_basis)
		rig._capsule("Hand"+label,palm_basis)
	var curl := lerpf(smoothstep(.18,1.41,fingers),.94,reaching)
	rig._angles("Thumb"+label,Vector3(-.09-.63*curl,-.081*s*curl,-s*(.043+.502*curl)))
	rig._angles("Grip"+label,Vector3(0,0,-s*fingers))
	var ends := rig._angles("Fingers"+label,Vector3(0,0,-s*(.048+1.017*fingers+.18*reaching)))
	var tip := ends*Vector3(0,-.033,0)
	rig.tips[i*2] = rig.to_global(tip)
	if i==1:
		rig._grasp = wrist*PALM
		rig.hand = rig.to_global(rig._grasp)
