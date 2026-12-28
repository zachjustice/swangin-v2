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
	elif drill=="stride" and tick>=76 and tick<=78:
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
	if tick==31:
		_expect(_touch>=0,"missing dash collision")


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
	var hip := _joint(&"Hip").origin
	var left := _joint(&"BootL").origin
	var right := _joint(&"BootR").origin
	var feet := right.z-left.z
	if tick>=13 and tick<=84:
		_follow([&"Head",&"HandL",&"HandR",&"BootL",&"BootR"],tick>13,.95)
	if tick==24:
		_expect(_joint(&"KneeL").origin.y>hip.y+.05 and feet>.75,"drive the left knee above the belt on takeoff")
		_expect(_joint(&"HandR").origin.y>_joint(&"ArmR").origin.y,"lift the opposite fist with the knee")
	if tick>=24 and tick<=74:
		if _lead*feet<.0:
			_steady += 1
			_expect(abs(tick-43)<=3 and right.y-left.y>.39,"pass the bent leg above the long leg near the apex")
		if feet!=.0:
			_lead = feet
	if tick==52:
		_expect(_joint(&"KneeR").origin.y>hip.y+.03,"drive the other knee through after the exchange")
	if tick==58:
		_expect(feet< -1.17,"open the stride on the way down")
	if tick>=66 and tick<=75:
		var hands := _joint(&"HandR").origin.z-_joint(&"HandL").origin.z
		_expect(hands*feet<-.14,"lost opposing arm drive before touchdown")
	if tick==75:
		_expect(_steady==1 and feet<-.6,"land on the right after one airborne step")
		_hip = hip
	if tick==78:
		_expect(_hip.y-hip.y>.075,"absorb the landing over the planted boot")
	if tick==84:
		_expect(hip.y>_hip.y+.035 and feet>.55,"push through into the next running step")
	if tick>=86 and tick<=94:
		_low = minf(_low,_joint(&"Hip").origin.y)
	if tick==106:
		_expect(_joint(&"Hip").origin.y-_low>.055,"abrupt stop without weight transfer")


func _follow(labels: Array, check: bool, turn_limit: float):
	for label: StringName in labels:
		var limb := _joint(label)
		if check and _last.has(label):
			var last: Transform3D = _last[label]
			var turn := limb.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion())
			_expect(turn<turn_limit and last.origin.distance_to(limb.origin)<.32,"sudden change in "+label)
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
		_lead = .0
		_fist = .0
	if drill in ["jump","swing","relay","dash"]:
		_airborne_legs()
	if drill=="jump":
		_jump()
	if drill=="crash" and tick<=31:
		_collision()
	if drill=="footwork":
		_footwork()
	if drill=="stride":
		_stride()
	var dashing := drill=="dash" and tick>=15 and tick<51
	if dashing:
		_dash()
	if drill in ["swing","dash","relay","yellow","blue"]:
		_follow([&"HandL",&"HandR"],hero.hooked or dashing,.8)
	if drill in ["swing","relay"]:
		_release()
	if drill in ["swing","blue"]:
		_follow([&"BootL",&"BootR",&"KneeL",&"KneeR"],true,.95)
	if (drill=="trunk" and tick>=32 and tick<=86) or (drill=="mantle" and tick>=22 and tick<=85):
		_climbing()
