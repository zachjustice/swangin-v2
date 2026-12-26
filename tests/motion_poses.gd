extends "./motion_lab.gd"
## Measure the visible joints on the same 60 Hz inputs as the gameplay reel.

var _last := {}
var _reach := {}
var _steady := 0


func _joint(name: StringName) -> Transform3D:
	var bones := world.rigs[0].skeleton
	return bones.get_bone_global_pose(bones.find_bone(name))


func _climbing():
	var rig := world.rigs[0]
	var smallest := INF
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
			smallest = minf(smallest,at.distance_to(_last[label]))
		_last[i] = limb
		_last[label] = at
		if drill=="trunk":
			var span: Vector2 = _reach.get(label,Vector2(INF,-INF))
			_reach[label] = Vector2(minf(span.x,point.y),maxf(span.y,point.y))
	_steady += int(smallest<.025)
	if drill=="trunk" and tick==63:
		for label: StringName in _reach:
			var span: Vector2 = _reach[label]
			_expect(span.y-span.x>.55,"short stroke in "+label)
		_expect(_steady>=16,"no stable palm or toe during the ascent")
		print("Trunk  ",_steady,"/31 ticks with a palm or toe under 2.5 cm travel")


func _sample():
	super()
	if tick==0:
		_last.clear()
		_reach.clear()
		_steady = 0
	if (drill=="trunk" and tick>=32 and tick<=63) or (drill=="mantle" and tick>=22 and tick<=85):
		_climbing()
