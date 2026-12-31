extends RefCounted

const Kit := preload("res://scripts/arsenal.gd")
const Rig := preload("res://scripts/explorer_rig.gd")
const Cut := preload("res://scripts/explorer_cut.gd")
const IK := Rig.IK
const MODEL := preload("res://assets/models/armory.glb")
const FINISH := preload("res://shaders/armory.gdshader")
const TRIGGER := Vector3(.0,-.106,-.286)
const FOREGRIP := Vector3(.0,-.103,-.516)
const MUZZLES := [Vector3.FORWARD*.835,Vector3.FORWARD*.754,Vector3.FORWARD*.754]
const MAG := Vector3(.0,-.144,-.43)
const RELEASE := Vector3(-.038,.0,-.36)
const SOCKET := Vector3(.0,.0,-.02)
const SADDLE := Vector3(-.166,.138,.055)
const HINGE := SADDLE+Vector3(-.018,.067,.016)
const GUIDE := Vector3(-.314,.26,.161)
const IDLE := Vector3(-.69,.54,-.48)
const STROKE := .28
const STRUT_LENGTH := .1
const RETURN_TIME := 5./60.
var model: Node3D
var _coat: MeshInstance3D
var _index: int
var _press := .0
var _stored := [-1.,-1.,-1.]
var heat := .0
var arm_hit := .0
var recoil := .0
var firm := .0
var reach_dt := .0
var switch_dt := .0
var reel: MeshInstance3D
var _saddle: MeshInstance3D
var _strut: MeshInstance3D
var _guide := GUIDE
var _gimbal := Basis.looking_at(IDLE,Vector3.RIGHT)
var _tools: Array[MeshInstance3D] = []
var _rack: MeshInstance3D
var _scabbard: MeshInstance3D
var _keepers: Array[MeshInstance3D] = []
var _mag: MeshInstance3D
var _spare: MeshInstance3D
var _slot := 0
var _loading := false
var _tilt := .0
var _return := 1.
var _released := Transform3D.IDENTITY
var _open := .0
var _bolt: MeshInstance3D
var _vents: MeshInstance3D
var _tool := Transform3D.IDENTITY
var _magazine := Transform3D.IDENTITY
var _stow: Array[Transform3D] = []
var _drop := Transform3D.IDENTITY
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _probe := PhysicsRayQueryParameters3D.new()
var _loose := false
var _fade := .0


func setup(rig: Rig):
	_loose = false
	_slot = 0
	_loading = false
	_return = 1.
	_tilt = .0
	_guide = GUIDE
	_gimbal = Basis.looking_at(IDLE,Vector3.RIGHT)
	if model:
		return
	_coat = rig.skeleton.get_node("Explorer")
	_index = _coat.find_blend_shape_by_name("Trigger")
	model = MODEL.instantiate()
	rig.add_child(model)
	var surface := ShaderMaterial.new()
	surface.shader = FINISH
	surface.set_shader_parameter("wear",preload("res://assets/explorer/wear.png"))
	for mesh: MeshInstance3D in model.get_children():
		mesh.material_override = surface
		mesh.layers = 2
		mesh.lod_bias = .85 if rig._primary else .36
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tools.assign([model.get_node("Rifle"),model.get_node("Laser"),model.get_node("Sword")])
	_mag = model.get_node("Magazine")
	_spare = _mag.duplicate()
	_spare.name = "Spare"
	model.add_child(_spare)
	_bolt = model.get_node("Bolt")
	_vents = model.get_node("Vents")
	_rack = model.get_node("Rack")
	_scabbard = model.get_node("Scabbard")
	_keepers.append(model.get_node("Keeper"))
	_keepers.append(_keepers[0].duplicate())
	model.add_child(_keepers[1])
	_saddle = model.get_node("Saddle")
	_strut = model.get_node("Strut")
	reel = model.get_node("Reel")
	_probe.collision_mask = 1
	for s in [-1.,1.]:
		var muzzle := Vector3(s*.168,-1.,.194).normalized()
		var axis := Basis.looking_at(muzzle,Vector3.BACK)
		_stow.append(Transform3D(axis,Vector3(.102*s,.334,-.014)))
	var sword := Basis.looking_at(Vector3(-.943,-.333,.01).normalized(),Vector3(-.333,.943,0))
	_stow.append(Transform3D(sword,Vector3(.198,.078,.132)))
	for i in _tools.size():
		_tools[i].set_instance_shader_parameter("handle",2. if i==Kit.Weapon.SWORD else 1.)
	obscure(_fade)


func trigger(amount: float):
	if _coat and amount!=_press:
		_press = amount
		_coat.set_blend_shape_value(_index,amount)


func obscure(amount: float):
	_fade = amount
	if model:
		for mesh: MeshInstance3D in model.get_children():
			mesh.set_instance_shader_parameter("occlusion",amount)


func _back(rig: Rig) -> Transform3D:
	var pack := rig._frames[rig._bones.Pack]
	var depth := .205 if rig.species!="bear" else .25
	return pack.translated_local(Vector3(.0,-.102,depth))


func stow(rig: Rig, weapon: int, draw: float):
	var home := _back(rig)*_stow[weapon]
	_tool = home.interpolate_with(_tool,draw)
	_tool.origin += rig._frames[rig._bones.Chest].basis.x*(-.092 if weapon==0 else .092)*sin(PI*draw)


func _harness(rig: Rig, chest: Transform3D, dt: float):
	var direction := IDLE.normalized()
	var guide := GUIDE
	if rig.actor.hooked:
		var inv := chest.affine_inverse()
		var end := inv*rig.to_local(rig.actor.swing_pivot)
		var spread := .127 if rig.species=="fox" else .088
		guide.x -= spread*smoothstep(.48,.86,guide.direction_to(end).y)
		var head := inv*(rig._frames[rig._bones.Head]*Vector3(.0,.14,-.004))
		var away := Geometry3D.get_closest_point_to_segment(head,guide,end)-head
		if away.length_squared()<.242*.242:
			var out := away.normalized() if not away.is_zero_approx() else Vector3.LEFT
			guide += out*(.244-away.length())
		var arm := (guide-HINGE).limit_length(STROKE)
		_guide = _guide.move_toward(HINGE+arm,dt*2.1)
		if _guide.distance_squared_to(end)>.00001:
			direction = _guide.direction_to(end)
	else:
		_guide = _guide.lerp(guide,1.-exp(-18.*dt))
	var swing := Basis(Quaternion(-_gimbal.z.normalized(),direction))
	_gimbal = IK.follow_arm(_gimbal,(swing*_gimbal).orthonormalized(),false,dt*1.14)
	reel.transform = chest*Transform3D(_gimbal,_guide)
	_saddle.transform = chest.translated_local(SADDLE)
	var span := _guide-HINGE
	var link := Basis.looking_at(span.normalized(),Vector3.UP)
	link = link.scaled_local(Vector3(1,1,span.length()/STRUT_LENGTH))
	_strut.transform = chest*Transform3D(link,HINGE)


func outlet() -> Vector3:
	return reel.get_global_transform_interpolated()*SOCKET


func muzzle(weapon: int) -> Vector3:
	return _tools[weapon].get_global_transform_interpolated()*MUZZLES[weapon]


func reload_pose(rig: Rig, kit: Kit, dt: float) -> float:
	var elapsed := kit.reload_duration-kit.reload_left
	var loading := kit.reload_left>.0
	var retrieved := loading and elapsed>=Kit.RELOAD_TIMES[1]
	var slot := (kit.reloads+int(retrieved))%2
	if slot!=_slot:
		var previous := _mag
		_mag = _spare
		_spare = previous
		_slot = slot
		_stored[Kit.Weapon.RIFLE] = -1.
	_magazine = Transform3D.IDENTITY
	if loading:
		_return = 1.
		_tilt = smoothstep(.0,.22,elapsed)*smoothstep(.0,.31,kit.reload_left)
	elif _loading and _tilt>.015 and not rig.actor.dead:
		_released = rig._frames[rig._bones.HandL]
		var grip := rig._frames[rig._bones.GripL]
		_open = (_released.basis.inverse()*grip.basis).get_euler().z
		_return = .0
	_loading = loading
	_return = minf(1.,_return+dt/RETURN_TIME)
	return _tilt if loading else _tilt*(1.-smoothstep(.0,1.,_return))


func _pouch(rig: Rig, slot: int) -> Transform3D:
	var waist := rig._frames[rig._bones.Waist]
	var at := Vector3(-.211,-.042,.026) if slot==0 else Vector3(-.223,-.042,-.083)
	var facing := Basis.from_euler(Vector3(-.21,.08,.09))
	return waist*Transform3D(facing,at-facing*MAG)


func attach(rig: Rig, kit: Kit, weapon: int, draw: float, dt: float):
	_harness(rig,rig._frames[rig._bones.Chest],dt)
	_rack.transform = _back(rig)
	_scabbard.transform = _rack.transform*_stow[Kit.Weapon.SWORD]
	for i in _keepers.size():
		_keepers[i].transform = _pouch(rig,i)
	if rig.actor.dead:
		_fall(rig,weapon,dt)
	else:
		_loose = false
	for i in _tools.size():
		_tools[i].transform = _tool if i==weapon and (draw>.0 or _loose) else _rack.transform*_stow[i]
		var stored := 1.-draw if i==weapon else 1.
		if _stored[i]==stored:
			continue
		_stored[i] = stored
		_tools[i].set_instance_shader_parameter("stored",stored)
		if i==Kit.Weapon.RIFLE:
			_mag.set_instance_shader_parameter("stored",stored)
			_spare.set_instance_shader_parameter("stored",.46)
			_bolt.set_instance_shader_parameter("stored",stored)
		if i==Kit.Weapon.LASER:
			_vents.set_instance_shader_parameter("stored",stored)
	_mag.transform = _tools[0].transform*_magazine if weapon==0 and draw>.0 else _tools[0].transform
	_spare.transform = _keepers[_slot].transform
	var bolt := 1.-smoothstep(.018,.081,kit.shot_age)
	if kit.loaded==0:
		bolt = 1.-smoothstep(1.826,1.891,kit.reload_duration-kit.reload_left) if kit.reload_left>.0 else 1.
	_bolt.transform = _tools[0].transform.translated_local(Vector3.BACK*(.058*bolt))
	_vents.transform = _tools[1].transform.translated_local(Vector3(.0,.036,.022)*heat)
	_tools[1].set_instance_shader_parameter("heat",heat)
	_tools[1].set_instance_shader_parameter("charge",kit.charge)
	_tools[1].set_instance_shader_parameter("locked",float(kit.locked))
	var world := rig.global_transform*_tools[weapon].transform
	kit.muzzle = world*MUZZLES[weapon]
	kit.ejection = world*Vector3(.034,.0,-.353)
	if weapon==Kit.Weapon.SWORD:
		kit.blade = world*PackedVector3Array(Kit.EDGE)


func _fall(rig: Rig, weapon: int, dt: float):
	var center := Vector3.FORWARD*(.56 if weapon==2 else .39)
	if not _loose:
		_drop = _tools[weapon].global_transform.translated_local(center)
		_velocity = rig.actor.velocity+rig.global_basis*Vector3(1.12,1.95,-.4)
		_spin = rig.global_basis*Vector3(3.7,-1.1,1.7)
		_loose = true
	_velocity.y -= Rig.Actor.GRAVITY*dt
	_probe.from = _drop.origin
	_probe.to = _drop.origin+_velocity*dt+Vector3.DOWN*.071
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if hit:
		_drop.origin = hit.position+hit.normal*.072
		_velocity = _velocity.bounce(hit.normal)*.38
		_spin *= .37
		var tangent := (-_drop.basis.z).slide(hit.normal)
		if tangent.length_squared()>.0001:
			var flat := Basis.looking_at(tangent.normalized(),hit.normal.cross(tangent).normalized())
			_drop.basis = _drop.basis.orthonormalized().slerp(flat,1.-exp(-22.*dt))
	else:
		_drop.origin += _velocity*dt
	if not _spin.is_zero_approx():
		_drop.basis = (Basis(_spin.normalized(),_spin.length()*dt)*_drop.basis).orthonormalized()
	_tool = rig.global_transform.affine_inverse()*_drop.translated_local(-center)


func deflect(rig: Rig, kit: Kit, cut: Cut, pose: Transform3D):
	hold(rig,kit,rig._frames[rig._bones.Chest],pose,Kit.Weapon.SWORD,1.,cut)
	_tools[Kit.Weapon.SWORD].transform = _tool


func hold(rig: Rig, kit: Kit, chest: Transform3D, pose: Transform3D, weapon: int, draw: float, cut: Cut):
	var sword := weapon==Kit.Weapon.SWORD
	var grip := Vector3.ZERO if sword else TRIGGER
	_tool = pose
	if draw<1.:
		var home := _back(rig)*_stow[weapon]
		var arc := -.34 if weapon==Kit.Weapon.RIFLE else .34
		var lift := .195 if sword else .085
		var sweep := chest.basis*Vector3(arc,lift,-.019)*sin(PI*draw)
		_tool.basis = home.basis.slerp(pose.basis,draw)
		_tool.origin = (home*grip).lerp(pose*grip,draw)+sweep-_tool.basis*grip
	var palm := _tool*grip
	var line := -_tool.basis.z if sword else _tool.basis*Vector3(.0,.968,-.25)
	var right := _tool.basis.x
	var support := _tool*FOREGRIP
	var shaft := _tool.basis*Vector3(.0,.996,.092)
	var left := _tool.basis.x
	var curl := 1.14
	var brace := 1.
	if sword:
		brace = cut.brace
		support = _tool*(Vector3.BACK*.112)
		shaft = line
	elif kit.reload_left>.0:
		var elapsed := kit.reload_duration-kit.reload_left
		var grasp := smoothstep(.074,.32,elapsed)
		var drop := smoothstep(.32,.56,elapsed)
		var retrieve: float = Kit.RELOAD_TIMES[1]
		var pocket := smoothstep(.47,.695,elapsed)*(1.-smoothstep(retrieve,1.125,elapsed))
		var pull := drop*(1.-smoothstep(1.117,1.34,elapsed))
		var belt := _pouch(rig,1-_slot)
		var socket := _tool*MAG+_tool.basis*Vector3(-.058,-.177,.0)*pull
		var center := socket.lerp(belt*MAG,pocket)
		var roll := Basis(Vector3.BACK,.18*pull).slerp(_tool.basis.inverse()*belt.basis,pocket)
		var local := _tool.affine_inverse()*center
		_magazine = Transform3D(roll,local-roll*MAG)
		if elapsed<retrieve:
			var pass_over := smoothstep(.695,retrieve,elapsed)
			center = center.lerp(_pouch(rig,_slot)*MAG,pass_over)
			center -= rig._frames[rig._bones.Waist].basis.x*.046*sin(PI*pass_over)
		var bolt := smoothstep(1.42,1.819,elapsed) if kit.loaded==0 else .0
		var release := smoothstep(.0,.35,kit.reload_left)
		var latch := _tool*RELEASE
		support = support.lerp(center.lerp(latch,bolt),grasp*release)
		shaft = shaft.lerp(_tool.basis*roll*Vector3.UP,grasp)
		var open := sin(PI*grasp)+sin(PI*release)+.86*smoothstep(.0,.11,.11-absf(elapsed-.78))
		curl = 1.06-.74*open-.55*bolt*release
	var ready := chest*Vector3(-.235,.005,-.304)
	var near := weapon==Kit.Weapon.RIFLE
	var join := smoothstep(.076,.49,draw)*brace if near else smoothstep(.33,.89,draw)*brace
	var handoff := smoothstep(.128,.272,kit.switch_left)
	var side := lerpf(float(kit.pending==Kit.Weapon.RIFLE),float(kit.weapon==Kit.Weapon.RIFLE),handoff)
	ready = ready.lerp(chest*Vector3(-.311,.131,.137),side*(1.-smoothstep(.0,.32,draw)))
	if sword:
		ready += chest.basis*Vector3(-.134,-.042,.23)*cut.weight
	support = ready.lerp(support,join)
	curl = lerpf(.47,curl,join)
	var passing := smoothstep(.37,.87,draw) if near else smoothstep(.0,.35,draw)
	var off := Vector3(.318,.177,.116).lerp(Vector3(.195,.034,-.21),side)
	palm = (chest*off).lerp(palm,passing)
	_hand(rig,chest,1,palm,line,right,.36+.84*passing,.041*cut.lift,passing)
	if sword and draw==1.:
		var distance := rig._grasp-palm
		_tool.origin += distance
		support += distance*join
	_hand(rig,chest,0,support,shaft,left,curl,.021*cut.lift+.032*rig._arc.harness(),join)


func _hand(rig: Rig, chest: Transform3D, i: int, target: Vector3, shaft: Vector3,
		across: Vector3, curl: float, lift: float, contact: float):
	var label: String = Rig.LABEL[i]
	var s := float(i*2-1)
	var axis := shaft.normalized() if not shaft.is_zero_approx() else chest.basis.y
	var lateral := across.slide(axis)
	if lateral.length_squared()<.001:
		lateral = (chest.basis.z if absf(axis.dot(chest.basis.z))<.9 else chest.basis.x).slide(axis)
	lateral = lateral.normalized()
	var basis := Basis(lateral,lateral.cross(axis),-axis)
	if contact<1.:
		var open := Basis(chest.basis.x,chest.basis.z,-chest.basis.y)
		basis = open.slerp(basis,contact)
	basis *= Basis(Vector3.BACK,-s*.19)
	if switch_dt>.0:
		var previous := rig._frames[rig._bones["Hand"+label]]
		basis = IK.follow_arm(previous.basis,basis,false,switch_dt*1.25)
	var grip := Vector3(-.037*s,-.078,.004)
	var wrist := target-basis*grip
	if i==0 and _return<1.:
		var t := lerpf(_return,smoothstep(.0,1.,_return),.54)
		var arch := sin(PI*t)
		wrist = _released.origin.lerp(wrist,t)+chest.basis*Vector3(-.052,.042,-.031)*arch
		basis = _released.basis.slerp(basis,t)
		curl = maxf(.13,lerpf(_open,curl,t)-.49*arch)
	if reach_dt>.0:
		var old := rig._frames[rig._bones["Hand"+label]]
		wrist = old.origin.move_toward(wrist,reach_dt*11.6)
		basis = IK.follow_arm(old.basis,basis,false,reach_dt*1.65)
	var base := rig._rest[rig._bones["Clavicle"+label]]+rig._rest[rig._bones["Arm"+label]]
	var flinch := maxf(.0,arm_hit*s)
	var shoulder := Vector3(-s*.022,-.087,.105)*flinch+Vector3.UP*lift
	if i==1:
		shoulder += Vector3(.0,.019,.034)*recoil
	base += shoulder
	var joint := chest*base
	var reach := wrist-joint
	if reach.length_squared()<.003:
		reach = -chest.basis.z*.056
	var a := -rig._rest[rig._bones["Elbow"+label]].y
	var b := -rig._rest[rig._bones["Hand"+label]].y
	var offset := reach-reach.limit_length(a+b-.01)
	var slide := offset.limit_length(.077)
	var clavicle := rig._angles("Clavicle"+label,Vector3.ZERO,chest.basis.inverse()*slide+shoulder)
	reach = (reach-slide).limit_length(a+b-.002)
	var pole := chest.basis*Vector3((.76+.84*flinch)*s,-1.+.53*flinch,.17+.53*flinch)
	pole += chest.basis*Vector3(.26,.22*s,.0)*contact*firm
	var mid := IK.bend(reach,pole,a,b)
	var hinge := mid.cross(reach).normalized()
	var upper := IK.along(mid,hinge)
	var fore := IK.along(reach-mid,hinge)
	rig._set_pose("Arm"+label,clavicle.basis.inverse()*upper)
	rig._set_pose("Elbow"+label,upper.inverse()*fore)
	var glove := rig._set_pose("Hand"+label,fore.inverse()*basis)
	var close := smoothstep(.06,1.12,curl)
	rig._angles("Thumb"+label,Vector3(-.09-.63*close,-.081*s*close,-s*(.043+.502*close)))
	rig._angles("Grip"+label,Vector3(.0,.0,-s*curl))
	var end := rig._angles("Fingers"+label,Vector3(.0,.0,-s*(.048+1.017*curl+.18*close)))
	rig.tips[i*2] = rig.to_global(end*Vector3(.0,-.033,.0))
	if i==1:
		rig._grasp = glove*grip
		rig.hand = rig.to_global(rig._grasp)
