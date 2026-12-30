extends Node3D

const Plant := preload("res://scripts/explorer_plant.gd")
const CANVAS := preload("res://shaders/explorer.gdshader")
const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const IK := preload("res://scripts/explorer_ik.gd")
const Strike := preload("res://scripts/explorer_strike.gd")
const Fall := preload("res://scripts/explorer_fall.gd")
const MODELS := {
	"raccoon": preload("res://assets/models/explorer.glb"),
	"panda": preload("res://assets/models/explorer_panda.glb"),
	"squirrel": preload("res://assets/models/explorer_hunter.glb"),
	"bear": preload("res://assets/models/explorer_scout.glb"),
	"fox": preload("res://assets/models/explorer_iris.glb"),
}
const COSTUMES := {
	&"Sunny": {
		"species":"squirrel",
		"coil_walk":Vector3(.026,.012,-.041), "coil_run":Vector3(-.017,.004,.0),
		"phase":.37, "style":.91, "steps":1,
		"stance":Vector3(.139,-.129,.24), "rest":Vector3(-.31,.254,.62),
	},
	&"Plum": {
		"species":"fox",
		"purse_walk":Vector3(-.018,.005,.0),
		"phase":1.9, "style":-.93, "steps":4,
		"stance":Vector3(.149,-.150,.108), "rest":Vector3(-.33,.302,.51),
	},
	&"Mint": {
		"species":"bear",
		"purse_walk":Vector3(-.041,.015,-.017), "purse_run":Vector3(-.031,.040,-.002),
		"coil_walk":Vector3(.024,.022,-.04), "coil_run":Vector3(-.024,.018,.0),
		"phase":3.16, "style":.40, "steps":2,
		"stance":Vector3(.216,.072,.325), "rest":Vector3(-.198,.294,.52),
	},
}
const LABEL := ["L","R"]
const RIGHT := Vector3.RIGHT
const UP := Vector3.UP
const PALM := Vector3(-.028,-.082,.004)
const FORWARD := Vector3.FORWARD
const CONTACT_FADE := 15.
const GRIP_RELEASE := .2


var actor: Actor
var model: Node3D
var skeleton: Skeleton3D
var species: String
var greeting := false
var celebrating := false
var focus := Vector3.INF
var tracking := false
var hand := Vector3.ZERO
var tips: Array[Vector3] = []
var _primary := false

var _arc := preload("res://scripts/explorer_swing.gd").new()
var _vertical := preload("res://scripts/explorer_vertical.gd").new()
var _air := preload("res://scripts/explorer_air.gd").new()
var _leap := preload("res://scripts/explorer_leap.gd").new()
var _run_jump := preload("res://scripts/explorer_running_jump.gd").new()
var _gait := preload("res://scripts/explorer_stride.gd").new()
var _pivot := preload("res://scripts/explorer_stance.gd").new()
var _wall := preload("res://scripts/explorer_hang.gd").new()
var _climb := preload("res://scripts/explorer_climb.gd").new()
var _grasp := Vector3.UP
var _animal: MeshInstance3D
var _face: MeshInstance3D
var _bones := {}
var _parents := PackedInt32Array()
var _rest := PackedVector3Array()
var _frames: Array[Transform3D] = []
var _pose_from: Array[Transform3D] = []
var _pose_to: Array[Transform3D] = []
var _contact_blend := .0
var _capsules: Array[Transform3D] = []
var _previous: Array[Transform3D] = []
var _ko: Fall
var _strike := Strike.new()
var _dive := preload("res://scripts/explorer_dive.gd").new()
var _blink_index: int
var _joy_index: int
var _effort_index: int
var _alarm_index: int
var _dazed_index: int
var _gaze_indices := PackedInt32Array()
var _eyes := Vector2.ZERO
var _clock := 0.0
var _flight := 0.0
var _grip := 0.0
var _burst := 0.0
var _extend := .0
var _land := 0.0
var _shoulder_drop := .0
var _air_time := 0.0
var _fall := 0.0
var _old_position := Vector3.ZERO
var _old_yaw := 0.0
var _turned := 0.0
var _inertia := Vector3.ZERO
var _look := Vector3.ZERO
var _joy := 0.0
var _effort := 0.0
var _last_hook := Vector3.ZERO
var _plant: Array[Plant] = [Plant.new(-1.),Plant.new(1.)]
var _ground := preload("res://scripts/explorer_ground.gd").new()
var _tail := IK.Spring.new()
var _brush := IK.Spring.new()
var _tip := IK.Spring.new()
var _scarf := IK.Spring.new()
var _pack := IK.Spring.new()
var _purse := IK.Spring.new()
var _coil := IK.Spring.new()
var _purse_walk := Vector3(-.031,.005,0.)
var _purse_run := Vector3(-.009,.010,0.)
var _coil_walk := Vector3(.043,.001,-.026)
var _coil_run := Vector3.ZERO
var _probe := PhysicsRayQueryParameters3D.new()
var _first := true
var _cheer := 0.0
var _portrait := preload("res://scripts/explorer_portrait.gd").new()
var _menu := 0.0
var _preplant := 0.0
var _brace := 0.0
var _lead := 1
var _swing_lead := 1
var _hold_time := 0.0
var _release_time := 0.0
var _swing_arc := 0.0
var _overhead := 0.0
var _tension := 0.0
var _support_load := 0.0
var _assist := 0.0
var _descent := 0.0
var _through := 0.0
var _flair := 0.0
var _impact_time := 1.0
var _support := Vector3.ZERO
var _swing_toe := Vector3.INF
var _warning := 0.0
var _stagger := 0.0
var _recover := 0.0
var _style := 0.0
var _stance := Vector3(.161,.094,.18)
var _carriage := Vector3(-.15,.231,.27)
var _steps := 0
var _leg_hit := .0
var _heel := .0
var _pain := .0
var _resolve := .0
var _alarm := 0.0
var _drop := 0.0
var _spin := Vector3.ZERO


func _launch(kind: int):
	var running := _run_jump.launch(self,kind)
	if kind==Climber.Jump.GROUND:
		_lead = _run_jump.drive if running else _gait.jump_lead(_swing_lead)
	_vertical.launch(actor,kind,-_land)
	_leap.launch(kind,_climb.push_off(self) if kind==Climber.Jump.WALL else .0)


func setup(subject: Actor, scene: PackedScene = MODELS.raccoon) -> void:
	actor = subject
	_primary = actor is Climber and actor.player_controlled
	if _primary:
		actor.launched.connect(_launch)
		actor.struck.connect(_leap.contact)
	var palette: Dictionary = COSTUMES.get(actor.name,{})
	if not palette.is_empty():
		scene = MODELS[palette.species]
		_clock = palette.phase
		_style = palette.style
		_stance = palette.stance
		_carriage = palette.rest
		_steps = palette.steps
		_purse_walk = palette.get("purse_walk",_purse_walk)
		_purse_run = palette.get("purse_run",_purse_run)
		_coil_walk = palette.get("coil_walk",_coil_walk)
		_coil_run = palette.get("coil_run",_coil_run)
	model = scene.instantiate()
	add_child(model)
	skeleton = model.get_node("Windrunner/Skeleton3D")
	_animal = skeleton.get_node("Animal")
	_face = skeleton.get_node("Expression")
	for i in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i
		_parents.append(skeleton.get_bone_parent(i))
		_rest.append(skeleton.get_bone_rest(i).origin)
		_frames.append(skeleton.get_bone_global_rest(i))
		_capsules.append(_frames[i])
		_previous.append(_frames[i])
	var material := ShaderMaterial.new()
	material.shader = CANVAS
	material.set_shader_parameter("woodcut",preload("res://assets/explorer/woodcut.png"))
	material.set_shader_parameter("wear",preload("res://assets/explorer/wear.png"))
	for mesh: MeshInstance3D in skeleton.get_children():
		mesh.material_override = material
		mesh.extra_cull_margin = .6
		mesh.lod_bias = .64 if actor.name == &"Player" else .44
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bind_animal()
	_probe.collision_mask = 1
	_old_position = actor.global_position
	_old_yaw = actor.rotation.y
	hand = actor.chest()
	tips.assign([hand,hand,hand,hand])


func _bind_animal() -> void:
	var coat: Dictionary = _animal.get_meta("extras")
	species = coat.species
	var material := _animal.material_override as ShaderMaterial
	for area in ["neck", "arms", "paws"]:
		var rgb: Array = coat[area]
		material.set_shader_parameter(area, Vector3(rgb[0], rgb[1], rgb[2]))
	_blink_index = _face.find_blend_shape_by_name("Blink")
	_joy_index = _face.find_blend_shape_by_name("Joy")
	_effort_index = _face.find_blend_shape_by_name("Effort")
	_alarm_index = _face.find_blend_shape_by_name("Alarm")
	_dazed_index = _face.find_blend_shape_by_name("Dazed")
	_gaze_indices.clear()
	for label: StringName in [&"Left",&"Right",&"Up",&"Down"]:
		_gaze_indices.append(_face.find_blend_shape_by_name(label))


func set_species(choice: String) -> void:
	if choice == species:
		return
	var source: Node = MODELS[choice].instantiate()
	var rig := source.get_node("Windrunner/Skeleton3D")
	for part: MeshInstance3D in [_animal, _face]:
		var swap: MeshInstance3D = rig.get_node(NodePath(part.name))
		part.mesh = swap.mesh
		part.skin = swap.skin
	_animal.set_meta("extras", rig.get_node("Animal").get_meta("extras"))
	_bind_animal()
	source.free()


func foot_phase() -> float:
	return _gait.phase


func running_sole() -> Vector3:
	if _run_jump.weight<1.:
		return Vector3.INF
	var boot := _frames[_bones["Boot"+LABEL[1-_run_jump.drive]]]
	return to_global(boot*_run_jump.TOE)


func landing_sole() -> Vector3:
	if _primary and (actor as Climber).solo and actor.grounded and _impact_time<.075 and _swing_toe.is_finite():
		return _swing_toe
	if _vertical.weight<1.:
		return running_sole()
	var left := _frames[_bones.BootL]*_vertical.TOE
	var right := _frames[_bones.BootR]*_vertical.TOE
	return to_global((left+right)*.5)


func climb_phase() -> float:
	return _climb.phase


func interpolated_face() -> Vector3:
	var head := skeleton.get_bone_global_pose(_bones[&"Head"])
	return get_global_transform_interpolated()*(head*Vector3(0.,.16,-.04))


func pose_basis() -> Basis:
	return global_basis.scaled(Vector3.ONE/actor.body_scale)


func interpolated_hand() -> Vector3:
	var palm := get_global_transform_interpolated()*_grasp
	return palm+actor.anchor.direction_to(palm)*(.059+.132*smoothstep(.75,1.,_assist))*actor.body_scale


func _skin(key: StringName, basis: Basis, shift := Vector3.ZERO) -> Transform3D:
	var i: int = _bones[key]
	var local := Transform3D(basis,_rest[i]+shift)
	skeleton.set_bone_pose(i,local)
	_frames[i] = _frames[_parents[i]]*local if _parents[i]>=0 else local
	return _frames[i]


func _set_pose(key: StringName, basis: Basis, shift := Vector3.ZERO) -> Transform3D:
	var i: int = _bones[key]
	_previous[i] = _capsules[i]
	_capsules[i] = _skin(key,basis,shift)
	return _frames[i]


func _capsule(key: StringName, basis: Basis, shift := Vector3.ZERO) -> Transform3D:
	var i: int = _bones[key]
	_capsules[i] = _capsules[_parents[i]]*Transform3D(basis,_rest[i]+shift)
	return _capsules[i]


func _angles(key: StringName, euler: Vector3, shift := Vector3.ZERO) -> Transform3D:
	return _set_pose(key,Basis.from_euler(euler),shift)


func _retire_fall():
	if _ko!=null:
		_ko.queue_free()
		_ko = null
		actor.ragdoll_active = false


func _sample_pose():
	_pose_to.resize(_frames.size())
	for i in _frames.size():
		_pose_to[i] = skeleton.get_bone_pose(i)


func _capture_pose(snap: bool) -> void:
	var swap := _pose_from
	_pose_from = _pose_to
	_pose_to = swap
	_sample_pose()
	if snap or _pose_from.is_empty():
		_pose_from.assign(_pose_to)
	if not get_tree().process_frame.is_connected(_present_pose):
		get_tree().process_frame.connect(_present_pose)


func _exit_tree() -> void:
	_end_pose()


func _end_pose() -> void:
	if not _pose_to.is_empty():
		if get_tree().process_frame.is_connected(_present_pose):
			get_tree().process_frame.disconnect(_present_pose)
		_pose_to.clear()
		_pose_from.clear()
		_contact_blend = .0


func _present_pose() -> void:
	if (get_tree().paused and
			skeleton.get_global_transform_interpolated().is_equal_approx(skeleton.global_transform)):
		for i in _pose_to.size():
			skeleton.set_bone_pose(i,_pose_to[i])
		get_tree().process_frame.disconnect(_present_pose)
		return
	var t := lerpf(1.,Engine.get_physics_interpolation_fraction(),_contact_blend)
	for i in _pose_to.size():
		skeleton.set_bone_pose(i,_pose_from[i].interpolate_with(_pose_to[i],t))


func _gaze(chest: Transform3D, hang: float, dt: float, aim := Vector3.INF):
	var look := Vector3(0,-_pivot.lag*.58,0)
	var eye_line := _pivot.threat if _pivot.threat.is_finite() else focus
	if eye_line.is_finite() or actor.hooked:
		var target := actor.anchor if actor.hooked else eye_line
		var direction := to_local(target)-chest*Vector3(0,.33,0)
		if direction.length_squared()>.2:
			direction = direction.normalized()
			if direction.z>.74 and absf(direction.x)<.23:
				look.y = -.71 if _look.y<-.02 else .71
			else:
				look.y = clampf(atan2(-direction.x,-direction.z),-.71,.71)
			look.x = clampf(asin(clampf(direction.y,-1,1)),-.45,.69)
			if actor.hooked:
				look *= 1-smoothstep(-.10,.54,direction.z)
	if _menu>0:
		_portrait.advance(dt)
	if greeting or celebrating:
		look += _portrait.head
	elif not actor.hooked:
		if actor.name==&"Player" and not focus.is_finite():
			var scan := smoothstep(.03,.5,.54+.5*cos(_clock*1.10))
			var calm := (1-_gait.pace)*(1-_flight)*(1-hang)
			look.y = lerpf(look.y,-.26-.09*sin(_clock*2.04),calm*(.75+.25*scan))
			look.x = lerpf(look.x,.13+.053*sin(_clock*1.27)-.23*_ground.effort,calm)
		else:
			look.y *= .5+.5*_gait.pace
	look.y = lerpf(clampf(look.y-_turned*.049,-.80,.80),_pivot.looking,_pivot.ready)
	if _primary and actor.grounded and not tracking and not actor.hooked:
		look.y = clampf(look.y-.45*_gait.toward.x*_gait.pace,-.8,.8)
		look.x -= .073*_gait.sprint*_gait.pace
	if not actor.hooked:
		look.x = lerpf(look.x,-.14+.36*_gait.reach,_gait.power)
	look.z += .035*sin(_clock*1.82)-.088*hang+.056*_warning-.10*_stagger+.058*_cheer
	look.x += .04 + .028*cos(_clock*2.68)+.95*_land-.071*_warning+.23*_stagger
	look.x = lerpf(look.x,-.18,smoothstep(.035,.144,-_land))
	look.x = lerpf(look.x,-.048,.86*_warning*(1.-_dive.weight)+.41*_burst)
	look.x = lerpf(look.x,-.38,_alarm)
	look.x += .22*_drop*cos(_air_time*5.4)
	look.x += .15*_leap.drive-.17*_leap.tuck
	look.z -= .108*_leap.drive*_leap.side
	if _run_jump.weight>.0:
		look.x = lerpf(look.x,-.085+1.15*_land,_run_jump.weight)
		look.z = lerpf(look.z,-.06*_run_jump.turn,_run_jump.weight)
	look.z -= .055*_arc.rise
	var horizon := Vector3(.06+.18*_arc.load+.11*_arc.rise,-.27*_arc.pull.x,.08)
	look = look.lerp(horizon,_arc.weight*(1.-_wall.weight)*smoothstep(.12,.42,_hold_time))
	if _release_time>.0:
		look.x = lerpf(look.x,-.18,smoothstep(.0,.24,_release_time)*_flight)
	look.x = lerpf(look.x,_air.look,_air.weight)
	look.z += .19*_air.bank*_air.weight
	look.x = lerpf(look.x,_vertical.look,_vertical.weight)
	look = look.lerp(_strike.gaze,.95*_strike.weight)
	look.y = _pivot.watch(look.y)
	look = look.lerp(_climb.look,_climb.weight)
	look.x -= .36*_leap.shock
	look.y -= .22*_leap.recoil.x
	look.z += .16*_leap.recoil.z
	look *= 1-smoothstep(0,.12,_fall)
	if aim.is_finite():
		look = aim
		_look = aim if _first else _look.lerp(aim,1.-exp(-29.*dt))
		hang = .0
	else:
		_look = look if _first else _pivot.follow_point(_look,look,dt)
	var gaze := _look
	if _climb.weight>.0:
		gaze.x = minf(gaze.x,chest.basis.get_euler().x+.93)
	var local := (chest.basis.inverse()*Basis.from_euler(gaze)).get_euler()
	local.x = clampf(local.x,-.62,.74)
	local.y = clampf(local.y,-.83,.83)
	local.z = clampf(local.z,-.45,.45)
	var release := local
	var arm_up := maxf(hang,_cheer*_portrait.reach)
	local.z = lerpf(local.z,maxf(local.z,-.11-.22*_arc.weight),arm_up)
	local.z = lerpf(local.z,minf(local.z,.11),hang*_support_load)
	local.x = lerpf(local.x,maxf(local.x,-.15),hang*_support_load)
	local.y *= 1.-.93*hang*_assist
	local.z *= 1.-.89*hang*_assist
	local.x = lerpf(local.x,maxf(local.x,-.31),hang*_assist)
	_angles("Neck",local*.32)
	_angles("Head",local*.68)
	if release!=local:
		_capsule("Neck",Basis.from_euler(release*.32))
		_capsule("Head",Basis.from_euler(release*.68))

	_expression(look,hang,dt)


func _expression(look: Vector3, hang: float, dt: float):
	var t := fposmod(_clock+.76,3.73)
	var blink := 1.0-smoothstep(.015,.097,absf(t-1.81))
	blink = maxf(blink,smoothstep(.05,.162,-_land)*.92)
	blink = maxf(blink,.87*_leap.shock)
	var dazed := maxf(_stagger,maxf(_recover*.83,smoothstep(.12,.60,_fall)))
	dazed *= 1-_alarm
	var effort := maxf(maxf(_burst,.76*_warning),.38*hang)
	effort = maxf(effort,(.71*_air.pitch_weight+.39*_air.reach)*_air.weight)
	effort = maxf(effort,_vertical.effort*_vertical.weight)
	effort = maxf(effort,_strike.weight)
	effort = maxf(effort,_climb.weight*(.36+.49*sin(PI*_climb.mantle)))
	var joy := .024*hang+.36*_arc.rise
	joy += .54*_leap.second*(_leap.weight-_leap.drive)
	effort = maxf(effort,.81*_leap.tuck+.41*_leap.drive)
	effort = maxf(effort,.88*_leap.shock)
	effort = maxf(effort,_run_jump.effort*_run_jump.weight)
	effort = maxf(effort,.37*_gait.sprint*_gait.pace*(1.-_flight)+.23*_gait.stop)
	effort = maxf(effort,.64*_arc.load+.29*_arc.force+.51*_arc.brace)
	if _menu>0:
		joy += _portrait.warmth*_menu
		blink = lerpf(blink,_portrait.lids,_menu)
	elif celebrating:
		joy += _portrait.warmth
		blink = _portrait.lids
	blink = maxf(blink,.73*_pain)
	effort = maxf(effort,maxf(_resolve,.88*_pain))
	dazed = maxf(dazed,.36*_pain)
	_joy = minf(1,joy) if _first else lerpf(_joy,minf(1,joy),1-exp(-10*dt))
	_effort = lerpf(_effort,effort,1-exp(-11*dt))
	blink *= (1-_alarm)*(1-dazed)
	_face.set_blend_shape_value(_dazed_index,dazed)
	_face.set_blend_shape_value(_blink_index,blink)
	_face.set_blend_shape_value(_alarm_index,_alarm)
	_face.set_blend_shape_value(_joy_index,_joy*(1-_effort)*(1-_alarm)*(1-dazed))
	_face.set_blend_shape_value(_effort_index,_effort*(1-_alarm)*(1-dazed)*(1-blink))
	var glance := Vector2(_look.y-look.y,look.x-_look.x)*2.9
	if greeting or celebrating:
		glance += _portrait.gaze
	else:
		glance += Vector2(-.21*look.y-.39*_pivot.lead,.28*look.x)
		glance += Vector2(.10*sin(_clock*2.57),.08*cos(_clock*3.1))
	_eyes = _eyes.lerp(glance.limit_length(1),1-exp(-31*dt))
	var offset := _eyes*(1-smoothstep(.064,.62,blink))*(1-dazed)
	_face.set_blend_shape_value(_gaze_indices[0],maxf(0,-offset.x))
	_face.set_blend_shape_value(_gaze_indices[1],maxf(0,offset.x))
	_face.set_blend_shape_value(_gaze_indices[2],maxf(0,offset.y))
	_face.set_blend_shape_value(_gaze_indices[3],maxf(0,-offset.y))
	for i in 2:
		var s := i*2-1
		var closeup := 1. if celebrating else _menu
		var rise := .0015*_joy-.002*_effort+.004*_alarm+.003*s*dazed
		rise += (.001*sin(2.43*_clock+.67*s))*(1.-closeup)
		rise += (_portrait.brow_height+(.0037 if i==1 else -.00052)*_portrait.brow)*closeup
		var roll := .18*_effort-.087*_joy-.15*_alarm+.12*dazed+_portrait.brow_tilt*closeup
		_angles("Brow"+LABEL[i],Vector3(0,0,s*roll),UP*rise)


func _tail_clearance(swing: Basis) -> Basis:
	var frame := _frames[_bones.Hip].affine_inverse()*_frames[_bones.Pack]
	var along := swing*_rest[_bones.Brush]
	var start := frame.affine_inverse()*_rest[_bones.Tail]
	var travel := frame.basis.inverse()*along
	var t := clampf((.268-start.z)/maxf(.04,travel.z),.35,1.)
	var pass_by := start+travel*t
	var near := smoothstep(-.78,-.55,pass_by.y)
	pass_by.x = lerpf(pass_by.x,clampf(pass_by.x,-.038,.02),near)
	pass_by.y = minf(pass_by.y,-.54)
	pass_by.z = maxf(pass_by.z,.22)
	var goal := frame.basis*(pass_by-start)
	return Basis(Quaternion(along.normalized(),goal.normalized()))*swing


func _secondary(wind: float, hang: float, dt: float, mounted := false):
	var wave := sin(_clock*5.4)+.34*sin(_clock*9.2)
	var bob := _gait.pace*(1.-_flight)*cos(_gait.phase*TAU*2)
	var load := clampf(_inertia.y*.005,-.18,.24)
	var sway := sin(_clock*2.6+.6*_style)
	var pitch := .13*wind+.37*load+.044*bob+.025*wave-.14*_drop
	pitch += .23*_leap.drive-.24*_leap.tuck-.19*_gait.stop
	var turn := -.036*_turned-.002*_inertia.x+.11*sway-.012*_spin.y
	turn += .16*sin(TAU*_gait.phase-.46)*_gait.pace*(1.-_flight)
	var flare := .0
	if actor.name==&"Player":
		turn += .23*(1.-_gait.pace)*(1.-_flight)
		if species=="squirrel":
			flare = (.17+.22*wind)*(1.-_menu)*(1.-_cheer)
	turn = clampf(turn,-.21,.27)-.43*_lead*maxf(_arc.load,_arc.force)
	turn -= .64*(_lead*2.-1.)*_arc.rise
	turn -= _leap.side*(.36*_leap.drive-.22*_leap.tuck)
	if _leap.wall_jump():
		turn -= .52*_leap.side*_leap.weight
	turn -= .22*_arc.cast
	turn += _air.weight*(.43*(_lead*2.-1.)+.12*sway-.18*_air.bank)
	if _climb.weight>.0:
		turn += (-.565-1.52*_climb.balance)*_climb.weight
		pitch += .11*_climb.weight*sin(PI*_climb.mantle)
	pitch = clampf(pitch,-.11,.15)+_air.weight*(.69*_air.pitch_weight+.37*_air.reach)
	var released := smoothstep(.015,.15,_release_time)*(1.-_air.dive)*(1.-_burst)*(1.-_leap.weight)
	turn -= (.28+.75*_air.weight)*released*_air.rush*(_lead*2.-1.)
	pitch += .48*released*(1.-.8*_air.rush)
	pitch += .35*_climb.weight
	pitch += .38*_climb.dangle
	pitch -= .56*_arc.weight*_arc.hip.x
	if _run_jump.weight>.0:
		turn = lerpf(turn,-_run_jump.sweep,_run_jump.weight)
		pitch = lerpf(pitch,.19+.46*load+.04*wave,_run_jump.weight)
	if _vertical.weight>.0:
		turn = lerpf(turn,_vertical.tail.y,_vertical.weight)
		pitch = lerpf(pitch,_vertical.tail.x,_vertical.weight)
	var pack := _pack.follow(Vector3(-load*.25+.025*bob,.014*_turned,.0017*_inertia.x),19,dt)
	_angles("Pack",pack,Vector3(.0,.13*pack.x,-.012-.17*absf(pack.x)))
	if mounted:
		var rack := _frames[_bones.Chest]*Vector3(.0,-.36,.34)
		var lane := _frames[_bones.Hip].affine_inverse()*rack-_rest[_bones.Tail]
		var heading := clampf(atan2(lane.x,lane.z)-.30,-1.33,.78)
		turn = lerpf(turn,heading,.86-.11*_flight)
		turn += .24*_arc.knee_turn()*_arc.across*_arc.weight
		pitch = maxf(-.094,pitch+.226+.152*_flight)
	var root := _tail.follow(Vector3(pitch,turn,.04*wave-.25*flare),17,dt)
	var bend := _brush.follow(Vector3(.75*root.x+.04*wave,.59*root.y,.06*sway-flare),13,dt)
	var swing := Basis.from_euler(root)
	if mounted:
		swing = _tail_clearance(swing)
	_set_pose("Tail",swing)
	_angles("Brush",bend)
	_angles("Tip",_tip.follow(bend*.7+Vector3(.046*wave,.084*sway,.029*bob),10,dt))
	for i in 2:
		var side := float(i*2-1)
		var perk := .09*_alarm-.10*_effort-.09*_stagger-.37*_pain
		var flick := pow(maxf(0.,sin(2.12*_clock+side)),18.)*(1.-wind)
		_angles("Ear"+LABEL[i],Vector3(.11*wind+.16*load+.031*bob-.06*flick+.49*_pain,
				-.088*_look.y+side*.12*flick,side*(perk-.036*sway-.08*flick)))
	var flutter := Vector3(
		-.29*hang + .080*wave,.09+wind*(.48-.19*hang)-.036*_turned,
		.095*wave + .075*load + .041 - .12*hang)
	flutter += Vector3(.102*_style,.17*_style,.12*_style+.09*_flair)
	flutter.x += -.22*_gait.pace*(1-_flight)-.79*_drop
	flutter += Vector3(.27*_leap.drive,.28*_leap.tuck*_leap.side,.16*_leap.shock)
	flutter.y += .21*_arc.cast
	if mounted:
		flutter.y += .56*_arc.knee_turn()*_arc.across*_arc.weight
		flutter.x -= .29*_arc.harness()
	flutter.z -= .32*_drop+.044*_spin.z
	if greeting:
		flutter += Vector3(.043,.264,.048)
	_angles("Silk",_scarf.follow(flutter,16,dt))
	var reach := Vector3(-.008,.0,.008+.014*wind)*(0.25 if greeting else 1.0)
	_angles("Frill",Vector3(.05*wave,.06*wind,.28*sin(_clock*6.3-1)+.08),reach)
	_angles("Hem",Vector3(.12*wave,.11*wave,.36*sin(_clock*6.3-2.1)),reach)


func _belt(local: Transform3D, tilt: float, step: float, dt: float, travel := .0, running := .0):
	var pace := maxf(running,travel)
	var walking := pace-running
	var lift := _arc.weight*_arc.rise
	var swing := lift-.52*_arc.take_up+2.*_land
	for i in 2:
		var side := float(i*2-1)
		var thigh := &"ThighR" if i==1 else &"ThighL"
		var leg := local*_frames[_bones[thigh]]
		var up := leg.basis.y
		var bend := smoothstep(.994,.38,up.y)*smoothstep(.06,.49,up.z-.32*side*up.x)
		var spread := smoothstep(.0,.43,-side*up.x)
		if i==1:
			var tuck := smoothstep(.55,-.49,up.y)*bend
			var sway := _purse.follow(Vector3(.05*bend-.12*swing,-.09*tilt,.045*bend+.04*step+.13*lift),26,dt)
			sway += Vector3(.28,-.14,.10)*bend+Vector3(.0,-.31,.40)*spread*bend
			sway -= Vector3(.29,.89,.07)*tuck
			var offset := Vector3(-.004+.034*spread,.002,-.010)*bend
			sway += Vector3(.30,-.12,.02)*running+Vector3(.414,.07,-.43)*walking
			sway += (Vector3(.17,-.02,-.18)*bend+Vector3(.36,-.09,.10)*tuck)*pace
			offset += _purse_run*running+_purse_walk*walking
			offset += (Vector3(-.023,.013,.011)*bend+Vector3(-.002,.008,.003)*tuck)*pace
			_angles("Purse",sway,offset+Vector3(-.006,-.001,.024)*tuck)
		else:
			var lean := smoothstep(.031,.085,-leg.origin.z)
			bend = maxf(bend,.70*lean)
			spread = maxf(spread,.63*lean)
			var rope := _coil.follow(Vector3(.07*bend-.15*swing,-.11*tilt,-.05*bend+.06*step-.14*lift),19,dt)
			var pitch := .75-.18*smoothstep(.0,-.12,up.x)
			rope += Vector3(pitch,.0,-.04)*bend+Vector3(-.33,.51,-.38)*spread*bend
			var tuck := smoothstep(.12,-.43,up.y)*smoothstep(.07,.25,up.x)*bend
			rope += Vector3(-.48,.47,-.73)*tuck
			var offset := Vector3(.008-.036*spread,.001,-.016)*bend
			rope += Vector3(.24,-.15,.19)*walking
			offset += _coil_run*running+_coil_walk*walking
			rope.x += .23*bend*running*smoothstep(-.055,.06,up.x)
			_angles("Coil",rope,offset+Vector3(-.006,.0,.029)*tuck)


func _ragdoll(dt: float) -> void:
	var to_actor := pose_basis().inverse()
	var hip := _set_pose("Hip",to_actor*_ko.orientation("Hip"))
	var waist := _set_pose("Waist",hip.basis.inverse()*to_actor*_ko.orientation("Waist"))
	var spine := _ko.initial("Waist","Chest")
	var chest := _set_pose("Chest",spine)
	var head := to_actor*_ko.orientation("Head")
	var relative := chest.basis.inverse()*head
	var neck := _set_pose("Neck",Basis.IDENTITY.slerp(relative,.34))
	_set_pose("Head",neck.basis.inverse()*head)
	_look = _look.lerp(Vector3.ZERO,1-exp(-11*dt))
	_expression(Vector3.ZERO,0.,dt)
	_secondary(.45,0.,dt)
	var relax := smoothstep(.012,.28,_fall)
	for i in 2:
		var label: String = LABEL[i]
		var s := float(2*i-1)
		var parent := _set_pose("Clavicle"+label,_ko.initial("Chest","Clavicle"+label))
		for joint in ["Arm","Elbow"]:
			var limb: String = joint+label
			var angle := parent.basis.inverse()*to_actor*_ko.orientation(limb)
			if joint=="Elbow":
				angle = IK.flexion(angle,1.)
			parent = _set_pose(limb,angle)
		var start := _ko.initial("Elbow"+label,"Hand"+label)
		var rest := Basis.from_euler(Vector3(-.23,0,.13*s))
		var wrist := _set_pose("Hand"+label,start.slerp(rest,relax))
		_angles("Thumb"+label,Vector3(-.185,0,-s*.089))
		_angles("Grip"+label,Vector3(0,0,-s*.55))
		var ends := _angles("Fingers"+label,Vector3(0,0,-s*.45))
		tips[i*2] = to_global(ends*Vector3(0,-.033,0))
		if i==1:
			_grasp = wrist*PALM
			hand = to_global(_grasp)
		parent = hip
		for joint in ["Thigh","Knee","Boot"]:
			var limb: String = joint+label
			var angle := parent.basis.inverse()*to_actor*_ko.orientation(limb)
			if joint=="Knee":
				angle = IK.flexion(angle,-1.)
			parent = _set_pose(limb,angle)
		tips[i*2+1] = to_global(parent*Vector3(0,-.038,-.177))
	_belt(waist.affine_inverse(),.0,.0,dt)
