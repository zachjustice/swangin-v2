extends "./motion_lab.gd"

const PoseWatch := preload("./pose_watch.gd")

var _last := {}
var _reach := {}
var _steady := 0
var _lead := .0
var _fist := .0
var _touch := -1
var _hip := Vector3.ZERO
var _low := INF
var _watch: PoseWatch
var _held := Vector3.INF


func _start():
	if _watch:
		_watch.process_mode = Node.PROCESS_MODE_DISABLED
	await super()
	if not _watch:
		_watch = PoseWatch.new(_sample_pose)
		root.add_child(_watch)
	_watch.process_mode = Node.PROCESS_MODE_INHERIT
	_held = Vector3.INF


func _planted():
	var point: Vector3
	if drill=="trunk" and tick>=52 and tick<=54:
		point = _joint(&"HandL")*Vector3(.024,-.08,0)
	elif drill=="footwork" and tick>=59 and tick<=60:
		point = _joint(&"BootL")*Vector3(0,-.106,.045)
	elif drill in ["single","fall"] and _touch>=0 and tick>_touch and tick<=_touch+9:
		point = _joint(&"BootL")*Vector3(0,-.102,-.148)
	elif drill=="stride" and tick>=60 and tick<=62:
		point = _joint(&"BootR")*Vector3(0,-.102,-.148)
	else:
		return
	var at := world.rigs[0].skeleton.get_global_transform_interpolated()*point
	if _held.is_finite():
		_expect(_held.distance_to(at)<.03,"planted joint slipped between draws")
	_held = at


func _joint(name: StringName) -> Transform3D:
	var bones := world.rigs[0].skeleton
	return bones.get_bone_global_pose(bones.find_bone(name))


func _bark_gap(point: Vector3) -> float:
	var back := world.rigs[0].global_basis.z
	var hit := world.session._ray(point+back*.6,point-back)
	if not hit or not hit.collider.has_meta(&"bark"):
		return INF
	var wood: TriangleMesh = hit.collider.get_meta(&"bark")
	var local: Vector3 = point-hit.collider.global_position
	var surface := wood.intersect_segment(local+back*.6,local-back)
	return (local-surface.position).dot(back) if surface else INF


func _climbing():
	var rig := world.rigs[0]
	var smallest := INF
	var closest := INF
	for i in 4:
		var label: StringName = [&"HandL",&"HandR",&"BootL",&"BootR"][i]
		var limb := _joint(label)
		var tip := Vector3(.024 if i==0 else -.024,-.08,0) if i<2 else Vector3(0,-.079,-.212)
		var point := limb*tip
		var at := rig.to_global(point)
		if _last.has(i):
			var last: Transform3D = _last[i]
			var turn := limb.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion())
			_expect(turn<.95 and limb.origin.distance_to(last.origin)<.30,"sudden turn or skip in "+label)
			var moved := at.distance_to(_last[label])
			smallest = minf(smallest,moved)
			if drill=="trunk" and (i<2 or moved<.025):
				var gap := absf(_bark_gap(at))
				if moved<.025:
					_expect(gap<.055,"stationary "+label+" missed visible bark")
				if i<2:
					closest = minf(closest,gap)
		_last[i] = limb
		_last[label] = at
		if drill=="trunk":
			var span: Vector2 = _reach.get(label,Vector2(INF,-INF))
			_reach[label] = Vector2(minf(span.x,point.y),maxf(span.y,point.y))
	_steady += int(smallest<.025)
	if drill=="trunk" and tick>=55:
		var nose := rig.to_global(_joint(&"Head")*Vector3(0,.065,-.249))
		var clearance := _bark_gap(nose)
		_expect(closest<.11 and clearance>.0 and is_finite(clearance),"lost contact or clipped face above the bough")
	if drill=="trunk" and tick==63:
		for label: StringName in _reach:
			var span: Vector2 = _reach[label]
			_expect(span.y-span.x>.55,"short stroke in "+label)
		_expect(_steady>=16,"no stable palm or toe during the ascent")
		print("Trunk  ",_steady,"/31 ticks with a palm or toe under 2.5 cm travel")


func _airborne_legs():
	var rig := world.rigs[0]
	if drill=="swing" and tick>=7 and tick<=12:
		var width := _joint(&"KneeR").origin.x-_joint(&"KneeL").origin.x
		_expect(width<.31,"knees flared on takeoff")
	if rig._air_time<.15 or rig._preplant>.0 or rig._arc.landing>.0:
		return
	for s in ["L","R"]:
		var hip := _joint("Thigh"+s).origin.x
		_expect(absf(_joint("Knee"+s).origin.x-hip)<.045,"knee swung outside hip "+s)
		_expect(absf(_joint("Boot"+s).origin.x-hip)<.075,"boot splayed out "+s)


func _vertical():
	var hip := _joint(&"Hip").origin
	var head := _joint(&"Head").origin
	var lean := atan2(hip.z-head.z,head.y-hip.y)
	if drill=="single" and tick==25:
		for s in ["L","R"]:
			_expect(_joint("Hand"+s).origin.y>_joint("Arm"+s).origin.y+.1,"drive both arms up")
	if drill=="single" and tick==41:
		for s in ["L","R"]:
			_expect(_joint("Knee"+s).origin.y>hip.y-.27,"gather both knees at the top")
		var split := _joint(&"BootL").origin.z-_joint(&"BootR").origin.z
		_expect(absf(split)<.35 and absf(split)>.12,"read both boots without a running split")
	if drill=="fall" and tick==9:
		var split := _joint(&"BootL").origin.z-_joint(&"BootR").origin.z
		_expect(absf(split)<.42,"avoid a running step at the start of a drop")
	if drill=="fall" and tick in [23,50]:
		var balance := _joint(&"HandL").origin.y-_joint(&"HandR").origin.y
		_expect(balance>.33 if tick==23 else balance<-.33,"shift balance as the fall picks up speed")
	if drill=="fall" and tick>=42 and tick<=54:
		var boots := _joint(&"BootR").origin-_joint(&"BootL").origin
		_expect(absf(boots.dot(Vector3(1,0,1).normalized()))>.23,"separate the boots from behind the left shoulder")
		_expect(_joint(&"HandR").origin.z>head.z-.065,"keep the near glove clear of the eyes in profile")
	if hero.velocity.y< -4.:
		_expect(lean<deg_to_rad(42.),"passive descent tipped into a dive")
		if not hero.air_braking:
			_expect(_joint(&"HandL").origin.distance_to(_joint(&"HandR").origin)>.92,"open the arms for balance")
		_hip = hip
	if hero.grounded and _touch<0 and _hip!=Vector3.ZERO:
		_touch = tick
	if _touch<0:
		return
	var age := tick-_touch
	_low = minf(_low,hip.y)
	if age<=9:
		for s in ["L","R"]:
			var toe := _joint("Boot"+s)*Vector3(.0,-.102,-.148)
			_expect(absf(toe.y)<.025,"both toes should bear weight on contact")
			if age==0: _last[s] = toe
			_expect(toe.distance_to(_last[s])<.023,"toe slid through compression")
	if age==6:
		_expect(_hip.y-_low>.14 and lean>deg_to_rad(25.),"absorb the landing")
	if age==30:
		_expect(hip.y>_low+.14 and absf(lean)<.12,"settle back into stance")


func _jump():
	var head := _joint(&"Head").origin
	var hip := _joint(&"Hip").origin
	if tick>=13 and tick<=85:
		for label: StringName in [&"HandL",&"HandR",&"BootL",&"BootR"]:
			var at := _joint(label).origin
			if _last.has(label):
				_expect(at.distance_to(_last[label])<.31,"jump skipped a pose in "+label)
			_last[label] = at
		var split := _joint(&"BootL").origin.z-_joint(&"BootR").origin.z
		if tick<40 and absf(split)>absf(_lead):
			_lead = split
		if tick>=45 and signf(split)!=signf(_lead) and absf(split)>.5:
			var fist := _joint(&"HandR" if split<.0 else &"HandL").origin
			_fist = maxf(_fist,fist.y-head.y)
		if tick==85:
			_expect(absf(_lead)>.58 and _fist>.15,"air jump needs the opposite knee and a high fist")
	if tick<=85:
		return
	if _touch<0:
		if hero.grounded:
			_touch = tick
		else:
			_hip = hip
	if _last.has(&"Head"):
		_expect(head.distance_to(_last[&"Head"])<.14,"head snapped across the landing")
	_last[&"Head"] = head
	if _touch>=0:
		_low = minf(_low,hip.y)
		var lean := atan2(hip.z-head.z,head.y-hip.y)
		if tick==_touch:
			_expect(lean>deg_to_rad(10),"chest stayed upright on landing")
		if tick==_touch+5:
			_expect(lean>deg_to_rad(29),"shoulders did not follow the knees into compression")
		if tick==_touch+10:
			_expect(lean<deg_to_rad(21),"chest stayed folded over the next stride")
		if tick==_touch+16:
			_expect(_hip.y-_low>.13 and hip.y>_low+.09,"missing landing compression or rebound")


func _dash():
	_follow([&"Head",&"BootL",&"BootR",&"KneeL",&"KneeR"],tick>15,.95)
	var spine := _joint("Head").origin-_joint("Hip").origin
	var lean := atan2(-spine.z,spine.y)
	_lead = maxf(_lead,lean)
	if tick==41:
		_expect(_lead-lean>deg_to_rad(8),"shoulders did not drive and recover during the dash")


func _release():
	var elapsed := tick-(80 if drill=="relay" else 184)
	var hand := _joint(&"HandR")
	var curl := hand.basis.y.angle_to(_joint(&"GripR").basis.y)
	if elapsed==-1:
		_expect(hero.hooked and curl>.9,"opened the grip before leaving the line")
	if elapsed==0:
		_expect(not hero.hooked and curl<.88,"kept a closed fist on release")
	if elapsed==3:
		_expect(curl<.3,"fingers stayed curled after release")
	if drill=="swing" and elapsed>=6 and elapsed<=11:
		var tip := _joint(&"FingersR")*Vector3(0,-.033,0)
		_expect(hand.basis.x.y>.5 and tip.y<_joint(&"Head").origin.y,"palm flipped up across the face")


func _run_up():
	var hip := _joint(&"Hip").origin
	if tick>=7 and tick<=22:
		var spine := .5*(_joint(&"ArmR").origin+_joint(&"ArmL").origin)-hip
		_expect(absf(atan2(-spine.z,spine.y)-deg_to_rad(30.))<deg_to_rad(3.),
				"hold the forward lean through both halves of the stride")
		for side in ["L","R"]:
			_expect(_joint("Knee"+side).origin.y<hip.y-.035,"keep each running knee below the belt")
	if tick in [9,22]:
		var arm := "R" if tick==9 else "L"
		var leg := "L" if tick==9 else "R"
		var fist := _joint("Hand"+arm).origin-_joint("Arm"+arm).origin
		_expect(fist.z<-.25 and absf(fist.y)<.09,"drive the hand forward near shoulder height")
		var knee := _joint("Knee"+leg).origin
		_expect(knee.z<hip.z-.35 and knee.y>hip.y-.20,"drive the opposite knee forward")
		_expect(_joint("Boot"+arm).origin.z>hip.z+.39,"stretch the pushing leg behind the hips")
	if tick==15:
		var split := _joint(&"KneeR").origin.z-_joint(&"KneeL").origin.z
		_expect(split>.10 and _joint(&"BootR").origin.y>.55,"let the heel follow through the front foot's landing")
	if tick>=17 and tick<=20:
		var reach := _joint(&"ThighL").origin.distance_to(_joint(&"BootL").origin)
		_expect(hip.y>.82 and reach>.72,"stay tall over the planted boot")
		if tick>17:
			_expect(reach>=_last[&"push"]-.003,"extend the pushing leg without a second dip")
		_last[&"push"] = reach
	if tick==25:
		_expect(_joint(&"HandL").origin.y>_joint(&"ArmL").origin.y+.13,"lift the hand into the reach off the edge")
	if tick==RUNNING_CAST-1:
		for side in ["L","R"]:
			_expect(_joint("Hand"+side).origin.z<hip.z-.61,"reach ahead before the line appears")
			_expect(_joint("Boot"+side).origin.z>hip.z+.16,"let the boots trail into the cast")


func _running_swing():
	var rig := world.rigs[0]
	var elapsed := tick-RISING_RELEASE
	if tick<RUNNING_CAST:
		_run_up()
	if hero.hooked and hero.rope_acceleration>.0:
		var high := _joint("HandR")*rig.PALM
		var low := _joint("HandL")*(rig.PALM*Vector3(-1,1,1))
		var line := high.direction_to(rig.to_local(hero.swing_pivot))
		var spread := (high-low).dot(line)
		for side in ["L","R"]:
			var hand := _joint("Hand"+side)
			_expect((-hand.basis.z).angle_to(line)<.23,"wrist follows the loaded line")
		_expect(spread>.065 and spread<.15 and (high-low).slide(line).length()<.025,
				"both gloves stay on the loaded rope")
	if tick==145:
		var split := _joint("KneeR").origin.y-_joint("KneeL").origin.y
		_expect(absf(split)>.06 and absf(split)<.18,"lift both knees with a small lead")
		_lead = signf(split)
	if drill=="held" and elapsed>=0:
		_held_swing()
		return
	for side in ["L","R"]:
		var hip := _joint("Thigh"+side).origin
		var knee := _joint("Knee"+side).origin
		var boot := _joint("Boot"+side).origin
		if tick in [71,98,123]:
			_expect(boot.z>hip.z+.25 and hip.distance_to(boot)>.76,"stretch both legs behind the hips")
		if tick==145:
			_expect(knee.z<hip.z-.33 and knee.y>hip.y-.22,"both thighs swing forward together")
		if elapsed>=-1 and elapsed<=3:
			_expect(knee.y>hip.y+.015 and hip.distance_to(boot)<.47,"carry the tuck across release")
			var curl := _joint("Hand"+side).basis.y.angle_to(_joint("Grip"+side).basis.y)
			_expect(curl>1. if elapsed<0 else curl<.35,"open both hands on release")
		if elapsed==14 and (side=="R")==(_lead>.0):
			_expect(boot.z<hip.z-.44 and hip.distance_to(boot)>.60,"unfold the leading leg into flight")


func _held_swing():
	var apex := before.y>.0 and hero.velocity.y<=.0
	if apex:
		_steady += 1
	if tick==LENGTH.held-1:
		_expect(_steady==4,"four uninterrupted reversals")
	var travel := hero.velocity.slide(Vector3.UP).normalized()
	for side in ["L","R"]:
		var curl := _joint("Hand"+side).basis.y.angle_to(_joint("Grip"+side).basis.y)
		_expect(curl>.9,"hand opened while holding")
		var hip := _joint("Thigh"+side).origin
		var leg := world.rigs[0].global_basis*(_joint("Boot"+side).origin-hip)
		if _last.has(side):
			_expect(leg.distance_to(_last[side])<.12,"boot snapped through a reversal")
		_last[side] = leg
		if apex:
			_expect(_joint("Knee"+side).origin.y>hip.y+.04,"lost the tuck before the apex")
		if before.y> -5. and hero.velocity.y<= -5.:
			_expect(leg.y<-.6,"leg did not drop into the return")
		if hero.velocity.y< -12. or (before.y<.0 and hero.velocity.y>=.0):
			_expect(leg.dot(travel)<-.28,"boots must trail in the new direction")


func _collision():
	var rig := world.rigs[0]
	if _touch<0:
		for i in hero.get_slide_collision_count():
			var hit := hero.get_slide_collision(i)
			var normal := hit.get_normal()
			if -before.dot(normal)<12. or absf(normal.y)>.6:
				continue
			var hand := rig.to_global(_joint(&"HandR")*Vector3(-.028,-.082,.004))
			_expect(normal.dot(hand-hit.get_position())>-.015,"fist sank into bark on contact")
			_touch = tick
			_last[&"normal"] = normal
			break
		if _touch<0:
			_hip = _joint(&"Hip").origin
	elif tick==_touch+4:
		var recoil := rig.global_basis*(_joint(&"Hip").origin-_hip)
		_expect(recoil.dot(_last[&"normal"])>.06,"no recoil away from bark")
	if tick>=14 and tick<=19:
		var nose := _joint(&"Head")*Vector3(0,.065,-.249)
		var palm := _joint(&"HandR")*Vector3(-.024,-.08,.0)
		_expect(nose.distance_to(palm)>.17,"keep the folding fist outside the muzzle")
	if _touch>=0 and tick==_touch+3:
		_low = _joint(&"Hip").origin.y
		_expect(_low<_hip.y-.09,"compress into a fast impact")
	if _touch>=0 and tick==_touch+9:
		var hip := _joint(&"Hip").origin
		_expect(hip.y>_low+.08 and _joint(&"Head").origin.z>hip.z+.085,"recover away from the trunk")
	if tick==31:
		_expect(_touch>=0,"missing dash collision")


func _wall_launch():
	var rig := world.rigs[0]
	var left := _joint(&"KneeL").origin
	var right := _joint(&"KneeR").origin
	if tick>=18 and tick<=45:
		_expect(right.x-left.x<.51,"knees spread across the trunk")
		for knee in [left,right]:
			var gap := _bark_gap(rig.to_global(knee))
			_expect(gap>.055 and is_finite(gap),"knee enters bark")
	if tick==25:
		var reach := _joint(&"HandR").origin-_joint(&"HandL").origin
		_expect(reach.y>.26 and left.y-right.y>.31,"show the high hand and opposite driving knee")
	if tick==45:
		_held = rig.to_global(_joint(&"BootL")*Vector3(0,-.079,-.212))
	if tick==46:
		var toe := rig.to_global(_joint(&"BootL")*Vector3(0,-.079,-.212))
		_expect(_held.distance_to(toe)<.05,"pushing boot slipped on takeoff")
	if tick==56:
		var chest := _joint(&"Head").origin-_joint(&"Hip").origin
		var leg := _joint(&"ThighL").origin.distance_to(_joint(&"BootL").origin)
		_expect(chest.z>.085 and right.y-left.y>.27 and leg>.77,"drive away through one extended leg")
		var hands := _joint(&"HandL").origin-_joint(&"HandR").origin
		_expect(hands.y>.32 and hands.z>.6,"open one arm above and behind the shoulders")
		_expect(_joint(&"BootL").origin.z>_joint(&"BootR").origin.z+.1,"show both boots in profile on the wall jump")
	_follow([&"HandL",&"HandR",&"BootL",&"BootR"],tick>=43 and tick<=70,1.05,.30)


func _clear_lip():
	if hero.grip.mode==Mode.LEDGE:
		_last.lip = hero.grip.lip
		_last.normal = hero.grip.normal
		_last.hold = tick
	elif _last.has("hold") and tick-_last.hold<=14:
		for side in ["L","R"]:
			var tip := world.rigs[0].to_global(_joint("Fingers"+side)*Vector3(0,-.033,0))
			_expect(tip.y>_last.lip.y or (tip-_last.lip).dot(_last.normal)>.02,"pull the fingers clear of the lip")


func _hold_through_stop():
	var rig := world.rigs[0]
	var palm := rig.to_global(_joint(&"HandL")*Vector3(.024,-.08,0))
	var pause := 65 if drill=="bend" else 103
	var drop := 114 if drill=="bend" else 135
	if tick==pause:
		_last.plant = palm
	if tick>pause and tick<=(84 if drill=="bend" else 116):
		_expect(palm.distance_to(_last.plant)<.025,"loaded palm slipped as the shimmy stopped")
	if drill=="bend" and tick>=99 and tick<drop:
		var right := rig.to_global(_joint(&"HandR")*Vector3(-.024,-.08,0))
		if tick==99:
			_last.right_plant = right
		_expect(right.distance_to(_last.right_plant)<.025,"right palm slipped after reversal")
	if tick==drop-1:
		_last.release = palm
	if tick==drop+6:
		_expect(palm.distance_to(_last.release)>.18 and not hero.grip.hold.body,"release the hand on drop")


func _mantle_contact():
	var grip := hero.grip
	if grip.mode==Mode.MANTLE:
		_expect(grip.hold.body!=null and grip.footing.body!=null and not hero.grounded,"retain both supports until footing")
		_last.target = grip.landing
		if grip.progress>.94:
			var toe := world.rigs[0].to_global(_joint(&"BootL")*Vector3(0,-.079,-.212))
			_expect(absf(grip.footing.normal.dot(toe-grip.footing.point))<.025,"load the boot on the landing surface")
	elif _last.has("target"):
		_expect(hero.grounded and hero.position.distance_to(_last.target)<.05,"stand on the accepted landing")
		var toe := world.rigs[0].to_global(_joint(&"BootL")*Vector3(0,-.079,-.212))
		_expect(absf(toe.y-_last.target.y)<.055,"plant the leading toe at the handoff")
		_last.erase("target")


func _hanging():
	var rig := world.rigs[0]
	var hip := _joint(&"Hip").origin
	var left := _joint(&"BootL").origin
	var right := _joint(&"BootR").origin
	var boots := .5*(left+right)
	if tick==14:
		_hip = hip
	if tick==32:
		_expect(hip.y-_hip.y>.034 and hip.y<.79,"load the hands, then settle below them")
		_expect(left.z-right.z>.28 and hip.y-maxf(left.y,right.y)>.7,"both boots dangle below the hips")
		_expect(_joint(&"Tip").origin.y<hip.y-.29,"let the tail fall under its own weight")
		for side in ["L","R"]:
			var reach := _joint("Hand"+side).origin-_joint("Arm"+side).origin
			_expect(reach.length()>.54 and reach.y>.46,"extend through the shoulders and elbows")
		_last.boots = boots
	if tick==51:
		_expect(boots.z>_last.boots.z+.27,"swing back under the hands after catching the lip")
	if tick>=134 and tick<=145:
		var heights := Vector2(rig.to_global(left).y,rig.to_global(right).y)
		if _last.has("heights"):
			var rise: Vector2 = heights-_last.heights
			_expect(maxf(rise.x,rise.y)<.013,"drop both boots with the body on release")
		_last.heights = heights
	if tick<18 or tick>=135:
		return
	var a := _joint(&"HandL")*Vector3(.024,-.08,0)
	var b := _joint(&"HandR")*Vector3(-.024,-.08,0)
	_expect(b.x-a.x>.205,"hands crossed during transfer")
	var step := INF
	var lip := rig.to_local(hero.grip.lip)
	for i in 2:
		var palm := a if i==0 else b
		var point := rig.to_global(palm)
		if _last.has(i) and absf(palm.y-lip.y)<.035 and absf(palm.z-lip.z)<.065:
			step = minf(step,point.distance_to(_last[i]))
		_last[i] = point
		if palm.y>lip.y+.05:
			_reach[i] = true
	if tick>18:
		_expect(step<.025,"both hands moved off their holds")
	if tick==63:
		_expect(boots.x<hip.x-.09,"boots should trail the rightward reach")
	if tick==84:
		_expect(boots.x>hip.x+.09 and _reach.size()==2,"reverse under alternating hands")
	if tick==109:
		_expect(boots.x>hip.x+.11 and absf(hip.x)<.05,"let the hips lead the boots back under the hands")
	if tick==130:
		_expect(absf(boots.x-hip.x)<.07,"sway did not damp after stopping")


func _coast():
	var elapsed: int = tick-RELEASES[drill]
	if elapsed<0:
		return
	var hip := _joint(&"Hip").origin
	var head := _joint(&"Head").origin
	var pitch := atan2(hip.z-head.z,head.y-hip.y)
	if drill=="flyout":
		if elapsed>=6 and elapsed<=15:
			_expect(_joint(&"HandL").origin.y>hip.y+.48,"keep the forward glove high as the line opens")
		if elapsed>=23 and elapsed<=32:
			var lead := _joint(&"HandL").origin
			var trail := _joint(&"BootL").origin
			_expect(pitch>.75 and lead.z<head.z-.28,"carry the reach through the fast exit")
			_expect(trail.z>hip.z+.65 and trail.y>_joint(&"BootR").origin.y+.18,"extend one leg into the slipstream")
		if tick>=210 and tick<=222:
			var facing := world.rigs[0].global_basis.z
			if _last.has("facing"):
				_expect(facing.angle_to(_last.facing)<.14,"turn toward the trunk before the catch")
			_last.facing = facing
		if tick>=220 and tick<=225:
			var rig := world.rigs[0]
			var palm := _joint(&"HandL")*Vector3(.024,-.08,0)
			var boot := _joint(&"BootR")*Vector3(0,-.079,-.212)
			_expect(absf(_bark_gap(rig.to_global(palm)))<.09,"reach the sloping bark")
			_expect(absf(_bark_gap(rig.to_global(boot)))<.08,"keep a supporting toe against the trunk")
		if elapsed==54:
			_expect(pitch>1.07 and _joint(&"HandL").origin.y<head.y,"open out of the reach as the path turns down")
	else:
		if elapsed==5:
			_expect(pitch<-.44 and _joint(&"HandR").origin.y>head.y,"lost the last of the upward swing")
		if elapsed>=30 and elapsed<88:
			var span := _joint(&"HandL").origin.distance_to(_joint(&"HandR").origin)
			_expect(pitch>.1 and pitch<.76 and span>1.,"balance under a quiet release")
			_expect(maxf(_joint(&"BootL").origin.y,_joint(&"BootR").origin.y)<hip.y-.25,"boots trailed into a dive")
	_follow([&"Head"],true,.64,.16)
	_follow([&"HandL",&"HandR",&"BootL",&"BootR"],true,1.15,.30)


func _walk_off():
	var step := _joint(&"BootL").origin.z-_joint(&"BootR").origin.z
	var span := _joint(&"HandL").origin.distance_to(_joint(&"HandR").origin)
	if tick==47:
		_lead = signf(step)
		_fist = span
	if tick>=48 and tick<=58:
		_expect(_lead*step>.24,"last stride reversed in midair")
	if tick==66:
		var gaze := -_joint(&"Head").basis.z
		_expect(span>_fist+.42 and gaze.y<-.22,"look down and spread the arms as support disappears")
	if tick==86:
		_expect(maxf(_joint(&"BootL").origin.y,_joint(&"BootR").origin.y)<.20,"bring the feet down before landing")
	_follow([&"HandL",&"HandR",&"BootL",&"BootR"],tick>=48 and tick<=85,.86,.20)


func _footwork():
	if tick>=8 and tick<=35:
		var gap := INF
		for key: StringName in [&"BootL",&"BootR"]:
			var boot := _joint(key)
			gap = minf(gap,(boot*Vector3(.0,-.106,.045)).y)
			gap = minf(gap,(boot*Vector3(.0,-.102,-.148)).y)
			_expect(boot.origin.y<.26,"walk folded into a sprint")
		_steady += int(gap<.03)
		if tick==35:
			_expect(_steady>=19,"both boots floating through the walk")
			print("Walk  ",_steady,"/28 ticks with a sole within 3 cm of the boards")
	if tick>=48 and tick<=60:
		var split := _joint(&"BootL").origin.z-_joint(&"BootR").origin.z
		_lead = maxf(_lead,absf(split))
		if tick==60:
			_expect(_lead>.6,"hips did not open into the run")


func _stride():
	match tick:
		14: _expect(hero.velocity.y>16.,"spring up from the sprint")
		36: _expect(absf(hero.velocity.y)<.4 and hero.position.y>7.6,"exchange legs at the peak above the fork")
		58: _expect(not hero.grounded and hero.velocity.y< -16.,"return promptly to the fork")
		59: _expect(hero.grounded,"touch down on the fork")
		60: _expect(hero.grounded and hero.velocity.x>9.,"carry the stride through landing")
	var hip := _joint(&"Hip").origin
	var left := _joint(&"BootL").origin
	var right := _joint(&"BootR").origin
	var feet := right.z-left.z
	if tick>=13 and tick<=84:
		_follow([&"Head",&"HandL",&"HandR",&"BootL",&"BootR"],tick>13,.95)
	if tick==22:
		_expect(_joint(&"KneeL").origin.y>hip.y+.05 and feet>.75,"drive the left knee above the belt on takeoff")
		_expect(_joint(&"HandR").origin.y>_joint(&"ArmR").origin.y,"lift the opposite fist with the knee")
	if tick>=22 and tick<=58:
		if _lead*feet<.0:
			_steady += 1
			_expect(abs(tick-36)<=2 and right.y-left.y>.39,"pass the bent leg above the long leg near the apex")
		if feet!=.0:
			_lead = feet
	if tick==43:
		_expect(_joint(&"KneeR").origin.y>hip.y+.03,"drive the other knee through after the exchange")
	if tick==47:
		_expect(feet< -1.17,"open the stride on the way down")
	if tick>=50 and tick<=59:
		var hands := _joint(&"HandR").origin.z-_joint(&"HandL").origin.z
		_expect(hands*feet<-.14,"lost opposing arm drive before touchdown")
	if tick==59:
		_expect(_steady==1 and feet<-.6,"land on the right after one airborne step")
		_hip = hip
	if tick==62:
		_expect(_hip.y-hip.y>.075,"absorb the landing over the planted boot")
	if tick==68:
		_expect(hip.y>_hip.y+.035 and feet>.55,"push through into the next running step")
	if tick>=85 and tick<=90:
		_low = minf(_low,_joint(&"Hip").origin.y)
	if tick==92:
		_expect(_joint(&"Hip").origin.y-_low>.055,"push through the last braking step")


func _follow(labels: Array, check: bool, turn_limit: float, step_limit := .32):
	for label: StringName in labels:
		var limb := _joint(label)
		if check and _last.has(label):
			var last: Transform3D = _last[label]
			var turn := limb.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion())
			_expect(turn<turn_limit and last.origin.distance_to(limb.origin)<step_limit,"sudden change in "+label)
		_last[label] = limb


func _sample_pose(draw: bool):
	if draw:
		_planted()
		return
	if tick==0:
		_last.clear()
		_reach.clear()
		_steady = 0
		_touch = -1
		_low = INF
		_hip = Vector3.ZERO
		_lead = .0
		_fist = .0
	if drill in ["single","fall"]:
		_vertical()
	if drill=="drift":
		_follow([&"BootL",&"BootR"],tick>=36 and tick<=47,.55,.12)
	if drill in ["single","fall","jump","swing","grapple","held","relay","dash"]:
		_airborne_legs()
	if drill in ["grapple","held"]:
		_running_swing()
	if drill=="jump":
		_jump()
	if drill=="crash" and tick<=31:
		_collision()
	if drill=="kickoff":
		_wall_launch()
	if drill in ["shimmy","drop","leap","mantle"]:
		_clear_lip()
	if drill in ["bend","shimmy"]:
		_hold_through_stop()
	if drill=="trunk" and tick in [90,91]:
		var toe := world.rigs[0].to_global(_joint(&"BootR")*Vector3(0,-.079,-.212))
		if tick==90:
			_last.floor_point = hero.grip.footing.point
		_expect(toe.distance_to(_last.floor_point)<.08,"take weight on the bough before running")
	if drill=="mantle":
		_mantle_contact()
	if drill=="shimmy":
		_hanging()
	if drill=="stepoff":
		_walk_off()
	if drill in ["flyout","apex"]:
		_coast()
	if drill=="footwork":
		_footwork()
	if drill=="stride":
		_stride()
	var dashing := drill=="dash" and tick>=15 and tick<51
	if dashing:
		_dash()
	if drill in ["swing","grapple","held","dash","relay","yellow","blue"]:
		_follow([&"HandL",&"HandR"],hero.hooked or dashing,.8)
	if drill in ["swing","relay"]:
		_release()
	if drill in ["swing","grapple","held","blue"]:
		_follow([&"BootL",&"BootR",&"KneeL",&"KneeR"],true,.95)
	if (drill=="trunk" and tick>=32 and tick<=86) or (drill=="mantle" and tick>=22 and tick<=85):
		_climbing()
