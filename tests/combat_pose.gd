extends "./explorer_review.gd"

const Kit := Climber.Arsenal
const Gear := preload("res://scripts/explorer_gear.gd")
const DT := 1./60.
var checks := 0
var least := {}
var minima := {}
var worst := {}
var max_gap := {}
var peak_turn := .0
var _outlet := Vector3.INF


func _frame():
	runner.kit.advance(DT,runner.grounded and not runner.hooked)
	rig._physics_process(DT)
	for joint in rig._frames:
		_expect(joint.is_finite() and absf(joint.basis.determinant()-1.)<.004,"Invalid armature")
	_expect(runner.kit.muzzle.is_finite(),"Invalid muzzle")
	if rig.armed.weapon==Kit.Weapon.SWORD:
		_expect(runner.kit.blade[-1].is_finite(),"Invalid blade tip")
	_harness()
	checks += 1


func _harness():
	var gear := rig.armed.gear
	var chest := rig._frames[rig._bones.Chest]
	var link := gear._strut.transform
	var bearing := link*(Vector3.FORWARD*Gear.STRUT_LENGTH)
	_expect(gear._saddle.position.distance_to(chest*Gear.SADDLE)<.001,"Shoulder pad detached")
	_expect(link.origin.distance_to(chest*Gear.HINGE)<.001,"Swivel disconnected from pad")
	_expect(bearing.distance_to(gear.reel.position)<.001,"Detached grappling reel")
	var start := gear.reel.transform*Gear.SOCKET
	var local := chest.affine_inverse()*start
	if _outlet.is_finite() and not rig.armed.started:
		_expect(_outlet.distance_to(local)<.05,"Harness outlet jumped")
	_outlet = local
	if not runner.hooked:
		return
	var end := rig.to_local(runner.swing_pivot)
	for label in ["L","R"]:
		var from := rig._frames[rig._bones["Arm"+label]].origin
		for joint in ["Elbow","Hand","Grip"]:
			var to := rig._frames[rig._bones[joint+label]].origin
			var gap := Geometry3D.get_closest_points_between_segments(start,end,from,to)
			_expect(gap[0].distance_to(gap[1])>.105,"Cable crosses "+joint+label)
			from = to


func _clearance(name: String, stage: String):
	var center := rig._frames[rig._bones.Head]*Vector3(.0,.14,-.004)
	for label in ["L","R"]:
		var from := rig._frames[rig._bones["Arm"+label]].origin
		for joint in ["Elbow","Hand","Grip"]:
			var to := rig._frames[rig._bones[joint+label]].origin
			var distance := center.distance_to(Geometry3D.get_closest_point_to_segment(center,from,to))
			if distance < least.get(name,1.):
				least[name] = distance
				minima[name] = rig.species+" "+joint+label+" "+stage
			from = to
	if not runner.hooked:
		return
	var reel := rig.armed.gear.reel.transform*Gear.SOCKET
	var near := Geometry3D.get_closest_point_to_segment(center,reel,rig.to_local(runner.swing_pivot))
	var space := center.distance_to(near)
	if space < least.get("cable",1.):
		least.cable = space
		minima.cable = rig.species+" "+stage


func _grip(name: String, side: int, point: Vector3, stage: String):
	var code := &"HandL" if side==0 else &"HandR"
	var glove := rig._frames[rig._bones[code]]
	var now := glove*Vector3(.037 if side==0 else -.037,-.078,.004)
	var error := now.distance_to(point)
	_expect(error<.002,"%s contact off by %.1f mm for %s at %s"%[name,error*1000.,rig.species,stage])
	if not max_gap.has(name) or max_gap[name]<error:
		max_gap[name] = error
		worst[name] = rig.species+" "+stage


func _aim():
	runner.kit.aim(true)
	var rigging := rig.armed.gear
	for f in 180:
		var bearing := f/179.*TAU
		var slope := sin(bearing*2.)*1.12
		runner.kit.aim_dir = -Basis.from_euler(Vector3(slope,bearing,.0)).z
		runner.grounded = f<40 or f>146
		runner.hooked = f>=40 and f<125
		runner.swing_pivot = Vector3(-6,11,-7)
		runner.velocity = Vector3(.0,sin(bearing)*7.,-18.)
		if f==20:
			runner.kit.trigger(true)
		if f==118:
			runner.kit.trigger(false)
		_frame()
		_clearance("rifle",str(f))
		var body := rigging._tool
		_grip("trigger",1,body*Gear.TRIGGER,str(f))
		_grip("foregrip",0,body*Gear.FOREGRIP,str(f))
		_expect(runner.kit.muzzle.distance_to(rig.to_global(body*(Vector3.FORWARD*(.835 if runner.kit.weapon==0 else .754))))<.001,"Barrel mismatch")
		if runner.kit.weapon==1:
			_expect((-(rig.global_basis*body.basis.z)).dot(runner.kit.aim_dir)>.999,"Laser drift")
	runner.kit.aim(false)
	runner.kit.aim_dir = Vector3.FORWARD
	runner.velocity = Vector3.ZERO


func _reload(empty: bool, capture: bool):
	runner.kit.loaded = 0 if empty else 7
	runner.kit.reserve = 10
	runner.kit.reload()
	var rigging := rig.armed.gear
	var fresh := rigging._spare
	for f in (138 if empty else 108):
		_frame()
		_clearance("reload",str(f))
		_grip("reload",1,rigging._tool*Gear.TRIGGER,str(f))
		if (f>=19 and f<=40) or (f>=49 and f<80):
			_grip("magazine",0,rigging._mag.transform*Gear.MAG,str(f))
		if capture and empty and f in [10,19,34,48,67,80,103,109,128]:
			await _view(-72,"load-"+str(f),1.29,1.28,.31)
	_expect(runner.kit.loaded==(10 if empty else 17),"Reload transfer")
	_expect(rigging._mag==fresh,"Reload did not use the fresh magazine")
	_expect(rigging._mag.transform.is_equal_approx(rigging._tool),"Magazine did not seat")


func _swap(index: int, capture: bool):
	var hands := [rig._bones.HandL,rig._bones.HandR]
	var previous := [rig._frames[hands[0]],rig._frames[hands[1]]]
	runner.kit.select(index)
	for f in 24:
		_frame()
		var gear := rig.armed.gear
		if rig.armed.draw==1.:
			if index==Kit.Weapon.SWORD:
				_grip("draw hilt",1,gear._tool.origin,str(f))
			else:
				_grip("draw trigger",1,gear._tool*Gear.TRIGGER,str(f))
				_grip("draw foregrip",0,gear._tool*Gear.FOREGRIP,str(f))
		for i in 2:
			var before: Transform3D = previous[i]
			var pose := rig._frames[hands[i]]
			var angle := before.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())
			peak_turn = maxf(peak_turn,angle)
			_expect(angle<1. and before.origin.distance_to(pose.origin)<.54,"Hand jump drawing weapon %d at %d"%[index,f])
			previous[i] = pose
		_clearance("swap"+str(index),str(f))
		if capture and f in [4,8,12,16,21]:
			await _view(121,"swap-%d-%d"%[index,f],2.25,1.1)
	_expect(runner.kit.weapon==index,"Draw timing")


func _sword(heavy: bool, capture: bool):
	var rigging := rig.armed.gear
	if not heavy and rig.species=="raccoon":
		var sword := rigging._tools[Kit.Weapon.SWORD]
		var vertices: PackedVector3Array = sword.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point in Kit.EDGE:
			var gap := INF
			for vertex in vertices:
				gap = minf(gap,vertex.distance_to(point))
			_expect(gap<.003,"Sword sweep misses the exported cutting edge")
	runner.kit.trigger(true)
	for f in (64 if heavy else 33):
		if f==(23 if heavy else 1):
			runner.kit.trigger(false)
		_frame()
		_clearance("heavy" if heavy else "light",str(f))
		_grip("hilt",1,rigging._tool.origin,str(f))
		if runner.kit.heavy and runner.kit.sword_phase==Kit.Phase.ACTIVE:
			_grip("heavy",0,rigging._tool*(Vector3.BACK*.112),str(f))
		if capture and f in ([4,12,20,24,27,32,47] if heavy else [1,6,9,11,13,16,19,26]):
			await _view(69,("heavy-" if heavy else "light-")+str(f),3.74,1.66,.38)


func _review():
	studio_path = preload("./review_paths.gd").folder("","combat/gear/engine")
	root.add_child(scene)
	if not headless:
		_studio()
	scene.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.make_current()
	camera.near = .05
	runner.player_controlled = true
	runner.kit.enabled = true
	_character("Player",Vector3.ZERO,runner,rig)
	rig.greeting = false
	rig.set_physics_process(false)
	await physics_frame
	await process_frame
	for skin: String in Explorer.MODELS:
		rig.set_species(skin)
		runner.spawn(Vector3.ZERO)
		runner.grounded = true
		var capture := not headless and skin=="raccoon"
		_frame()
		if not headless:
			await _view(37,skin+"-first",1.18,1.43,.19)
		for f in 23:
			_frame()
		if skin in ["raccoon","squirrel","fox"]:
			var emitter := rig.armed.gear._tools[1].transform*Vector3(.0,.0,-.722)
			var brush := rig._frames[rig._bones.Brush].origin
			var flank := Geometry3D.get_closest_point_to_segment(emitter,rig._frames[rig._bones.Tail].origin,brush)
			var plume := Geometry3D.get_closest_point_to_segment(emitter,brush,rig._frames[rig._bones.Tip].origin)
			var gap := minf(emitter.distance_to(flank),emitter.distance_to(plume))
			print(skin," clearance at emitter ",gap)
			_expect(gap>.161,"Stowed emitter against "+skin+" tail")
		if not headless:
			await _view(37,skin+"-front",1.18,1.43,.19)
			await _view(176,skin+"-rack",2.,1.04,.27)
			await _view(90,"hand-"+skin,.32,1.38,.06)
		_aim()
		for f in 25:
			_frame()
		await _reload(false,capture)
		await _reload(true,capture)
		await _swap(1,capture)
		runner.kit.trigger(true)
		for f in 22:
			_frame()
		if capture:
			await _view(65,"laser",1.17,1.42)
		runner.kit.trigger(false)
		_aim()
		await _swap(2,capture)
		await _sword(false,capture)
		await _sword(false,false)
		await _sword(true,capture)
		runner.kit.aim(true)
		for f in 18:
			_frame()
		if capture:
			await _view(18,"guard",3.13,1.46)
		_expect(runner.kit.guarding,"Sword guard failed")
		runner.kit.aim(false)
		for index in [0,2,1,0,2]:
			await _swap(index,false)
		runner.spawn(Vector3.ZERO)
		runner.grounded = true
		_frame()
		_grip("spawn",1,rig.armed.gear._tool*Gear.TRIGGER,"respawn")
		if not headless:
			await _view(37,skin+"-respawn",1.18,1.43,.19)
	print("Clearance ",least," at ",minima)
	print("Peak switch wrist turn ",rad_to_deg(peak_turn))
	for action in least:
		_expect(least[action]>.20,"Head clearance during "+action+" at "+minima[action])
	print("Peak grip error ",max_gap," at ",worst)
	if not failed:
		print("Armed poses passed on ",checks," frames")
	quit(int(failed))
