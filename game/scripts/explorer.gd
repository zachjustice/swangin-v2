extends Node3D
## Solve the rig and its palm attachment together in actor space each physics tick.

const Plant := preload("res://scripts/explorer_plant.gd")
const CANVAS := preload("res://shaders/explorer.gdshader")
const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const IK := preload("res://scripts/explorer_ik.gd")
const Strike := preload("res://scripts/explorer_strike.gd")
const Fall := preload("res://scripts/explorer_fall.gd")
# The animal and its expressions fit any of the four tailored rigs.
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
		"phase":.37, "style":.91, "steps":1,
		"stance":Vector3(.139,-.129,.24), "rest":Vector3(-.31,.254,.62),
	},
	&"Plum": {
		"species":"fox",
		"phase":1.9, "style":-.93, "steps":4,
		"stance":Vector3(.149,-.150,.108), "rest":Vector3(-.33,.302,.51),
	},
	&"Mint": {
		"species":"bear",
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
var aiming := false
var tracking := false
var nearby: Array[Actor] = []
var hand := Vector3.ZERO
var tips: Array[Vector3] = []
var _primary := false

var _arc := preload("res://scripts/explorer_swing.gd").new()
var _air := preload("res://scripts/explorer_air.gd").new()
var _leap := preload("res://scripts/explorer_leap.gd").new()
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
# Keep the release poses of the physical capsules independent of the
# animal's wider stance and head clearance. A fall drives the chase camera.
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
var _land_rate := 0.0
var _air_time := 0.0
var _fall := 0.0
var _old_velocity := Vector3.ZERO
var _old_position := Vector3.ZERO
var _old_yaw := 0.0
var _turned := 0.0
var _inertia := Vector3.ZERO
var _look := Vector3.ZERO
var _joy := 0.0
var _effort := 0.0
var _last_hook := Vector3.ZERO
var _catch_point := Vector3.ZERO
var _reach_from := Vector3.ZERO
var _handoff := 1.
var _plant: Array[Plant] = [Plant.new(-1.),Plant.new(1.)]
var _ground := preload("res://scripts/explorer_ground.gd").new()
var _tail := IK.Spring.new()
var _brush := IK.Spring.new()
var _tip := IK.Spring.new()
var _scarf := IK.Spring.new()
var _pack := IK.Spring.new()
var _purse := IK.Spring.new()
var _coil := IK.Spring.new()
var _probe := PhysicsRayQueryParameters3D.new()
var _arrival := KinematicCollision3D.new()
var _first := true
var _celebration := 0.0
var _cheer := 0.0
var _portrait := preload("res://scripts/explorer_portrait.gd").new()
var _menu := 0.0
var _preplant := 0.0
var _brace := 0.0
var _held := false
var _lead := 1
var _launches := 0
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
var _impact_load := .0
var _landing_fold := .0
var _support := Vector3.ZERO
var _warning := 0.0
var _stagger := 0.0
var _recover := 0.0
var _style := 0.0
var _stance := Vector3(.161,.094,.18)
var _carriage := Vector3(-.15,.231,.27)
var _steps := 0
var _missed := false
var _alarm := 0.0
var _drop := 0.0
var _spin := Vector3.ZERO


func setup(subject: Actor, scene: PackedScene = MODELS.raccoon) -> void:
	actor = subject
	_primary = actor is Climber and actor.player_controlled
	if _primary:
		actor.launched.connect(_leap.launch)
		actor.struck.connect(_leap.contact)
	var palette: Dictionary = COSTUMES.get(actor.name,{})
	if not palette.is_empty():
		scene = MODELS[palette.species]
		_clock = palette.phase
		_style = palette.style
		_stance = palette.stance
		_carriage = palette.rest
		_steps = palette.steps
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
	for mesh: MeshInstance3D in skeleton.get_children():
		mesh.material_override = material
		mesh.extra_cull_margin = .6
		# Preserve all portrait detail. Use imported LODs for distant fighters.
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
	# Keep the live joints, animated pose, lighting and tether attachment.
	for part: MeshInstance3D in [_animal, _face]:
		var swap: MeshInstance3D = rig.get_node(NodePath(part.name))
		part.mesh = swap.mesh
		part.skin = swap.skin
	_animal.set_meta("extras", rig.get_node("Animal").get_meta("extras"))
	_bind_animal()
	source.free()


## Normalized gait cycle. Left heel strike is zero, right heel strike is .5.
func foot_phase() -> float:
	return _gait.phase


## Left and right glove contacts are half a cycle apart.
func climb_phase() -> float:
	return _climb.phase


func interpolated_face() -> Vector3:
	var head := skeleton.get_bone_global_pose(_bones[&"Head"])
	return get_global_transform_interpolated()*(head*Vector3(0.,.16,-.04))


func interpolated_hand() -> Vector3:
	# A cast ends the contact blend. The skin uses this tick's grasp immediately.
	var palm := get_global_transform_interpolated()*_grasp
	return palm+actor.anchor.direction_to(palm)*(.034+.116*smoothstep(.75,1.,_assist))


# Rest axes are identity. Cache poses for IK, gear and rope to avoid skeleton readbacks.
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


func _physics_process(dt: float) -> void:
	if actor==null:
		return
	if not actor.visible:
		_end_pose()
		_retire_fall()
		_first = true
		return
	var returned := _ko!=null and not actor.dead
	var reset := returned or _old_position.distance_squared_to(actor.global_position)>9.0
	if reset or _first:
		_reset_motion()
	if returned:
		_retire_fall()
		_recover = 1
		_land_rate = -3.7
	if not actor.dead:
		var goal := focus if aiming and not (greeting or celebrating) else Vector3.INF
		var facing := _old_yaw+rotation.y
		var planned := _pivot.follow(actor,_old_yaw,rotation.y,goal,tracking,nearby,dt)
		rotation.y = _wall.follow(actor,_old_yaw+rotation.y,planned,_pivot,dt)
		_climb.follow(actor,self,facing,actor.global_position-_old_position,_clock,dt)
	if actor.dead:
		if _ko==null:
			_ko = Fall.new()
			add_child(_ko)
			_ko.release(global_transform,_bones,_capsules,_previous,actor.velocity,dt,_frames)
		_ko.sync(actor)
		_spin = actor.global_basis.inverse()*_ko.spin()
	var velocity := actor.velocity
	var speed := Vector2(velocity.x,velocity.z).length()
	_clock += dt
	_impact_time += dt
	if actor.dead:
		_fall += dt
	elif actor.grounded:
		if _air_time>.08 and _old_velocity.y < -2.5:
			_impact_load = smoothstep(2.5,17.,-_old_velocity.y)
			_land_rate = -lerpf(2.46,7.7,_impact_load)
			_gait.phase = .5*_lead
			_impact_time = 0
			_support = to_global(Vector3(.19*(_lead*2-1),0,-.245))
			_preplant = 0
		_air_time = 0
	else:
		_air_time += dt
		_impact_time = 1
	_swing(dt)
	_gestures(dt)
	_strike.follow(actor,global_transform,nearby,dt)
	_support_load *= 1.-_strike.weight*(1.-_strike.knee)
	# A recast can start with both gloves stacked. Peel the lower glove
	# away at the unload rate while the throwing hand takes the new line.
	# Keep the original load on the fall capsules.
	var hold := _support_load*(1.-maxf(_arc.rise,_arc.transfer)*(1.-_wall.weight))
	var rate := 5. if _arc.transfer>.0 else 8.
	_assist = minf(_support_load,move_toward(_assist,hold,dt*rate))
	var landing := _prepare_landing(dt)

	# Blend poses across ticks to avoid snapping from a run to a full hang.
	_flight = move_toward(_flight,0.0 if actor.grounded else 1.0,dt*(10 if actor.grounded else 7))
	_grip = move_toward(_grip,float(actor.hooked),dt*(10. if actor.hooked else 1./GRIP_RELEASE))
	var falling := smoothstep(7.8,17.,-velocity.y)*_flight*(1-_grip)*(1-_preplant)
	_drop = lerpf(_drop,falling if not actor.dead else 0.,1-exp(-13*dt))
	# Hold the attack pose until the climber veers off or plants a foot.
	var elapsed := Actor.DASH_PERIOD-actor.dash_cooldown
	var thrust := 1.-smoothstep(.15,.33,elapsed)
	var drive := (1.-smoothstep(.405,.624,elapsed))*smoothstep(11.,22.,speed)
	var dash := maxf(thrust,drive*(1.-_preplant))*(1.-_stagger)
	if _primary:
		_leap.follow(actor,global_basis,_lead,_preplant,dt)
		dash *= _leap.attack
	_burst = move_toward(_burst,dash,dt*(10.5 if dash>_burst else 7.9))
	if _primary:
		# Drive the shoulder beyond the hips, then unwind it as the
		# high knee extends, even when the dash keeps its full speed.
		_extend = _burst*smoothstep(.025,.17,elapsed)*(1.-smoothstep(.19,.44,elapsed))
		var busy := maxf(maxf(landing,_burst),maxf(_leap.weight,_leap.shock))
		_air.follow(actor,global_basis,_lead,_release_time>.0,maxf(busy,_arc.brace),dt)
	_gait.follow(global_basis,velocity,actor.grounded,tracking,_flight,dt)
	_land_rate += (-_land*286-_land_rate*18)*dt
	_land = clampf(_land+_land_rate*dt,-.185,.055)
	var target_accel := global_basis.inverse()*((velocity-_old_velocity)/dt)
	var turn := clampf(_pivot.turn,-8.,8.)
	_turned = lerpf(_turned,turn,1-exp(-13*dt))
	_inertia = _inertia.lerp(target_accel.limit_length(110),1-exp(-11*dt))
	if actor.dead:
		_ragdoll(dt)
	else:
		_locomotion(speed,dt)
	if (_primary and visible and not (actor.dead or greeting or celebrating or actor.hooked)
			and actor.dash_cooldown<Actor.DASH_PERIOD and is_physics_interpolated_and_enabled()):
		# Return to immediate aerial posing over the first four ticks off a contact.
		var supported: bool = actor.grounded or actor.grip.mode!=Climber.SurfaceGrip.Mode.FREE
		_contact_blend = 1. if supported else move_toward(_contact_blend,.0,dt*CONTACT_FADE)
	else:
		_contact_blend = .0
	if _contact_blend>.0:
		_capture_pose(reset or _first)
	elif not _pose_to.is_empty():
		_end_pose()
	_old_yaw = actor.rotation.y
	_old_position = actor.global_position
	_old_velocity = velocity
	if reset or _first:
		reset_physics_interpolation()
	_first = false


# Godot interpolates the parent transform, but bones retain their last pose.
# Match both clocks while a hand or boot is planted on the timber.
func _capture_pose(snap: bool) -> void:
	var swap := _pose_from
	_pose_from = _pose_to
	_pose_to = swap
	_pose_to.resize(_frames.size())
	for i in _frames.size():
		_pose_to[i] = skeleton.get_bone_pose(i)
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
	# A pause between ticks can finish drawing the current frame. Once
	# the body stops at its latest tick, keep the joints there too.
	if (get_tree().paused and
			skeleton.get_global_transform_interpolated().is_equal_approx(skeleton.global_transform)):
		for i in _pose_to.size():
			skeleton.set_bone_pose(i,_pose_to[i])
		get_tree().process_frame.disconnect(_present_pose)
		return
	var t := lerpf(1.,Engine.get_physics_interpolation_fraction(),_contact_blend)
	for i in _pose_to.size():
		skeleton.set_bone_pose(i,_pose_from[i].interpolate_with(_pose_to[i],t))


func _swing(dt: float):
	var tension := 0.
	var lift := .0
	var catch := 0.
	var taken := 0.
	if actor.hooked:
		# The new cast takes effect at once. While the line pays out, let
		# the shoulder follow the throw instead of teleporting the palm.
		if not _held:
			_handoff = 1.
		elif _catch_point!=actor.anchor:
			_reach_from = actor.chest().direction_to(_last_hook)
			_handoff = .0
		_catch_point = actor.anchor
		_last_hook = actor.anchor
		if _handoff<1.:
			_handoff = minf(1.,_handoff+dt/.145)
			var offset := actor.anchor-actor.chest()
			var arc := _reach_from.slerp(offset.normalized(),smoothstep(.0,1.,_handoff))
			_last_hook = actor.chest()+arc*offset.length()
		if not _held:
			_missed = false
			_hold_time = 0
			# Preserve momentum on recasts. Vary foot, shoulders and amplitude on takeoff.
			if _flight<.15:
				_lead = 1 if (_launches+_steps)%5 in [0,2,3] else 0
				_flair = sin(_launches*2.4+_style*1.73)
				_launches += 1
		_hold_time += dt
		_release_time = 0
		var line := _last_hook-actor.chest()
		var radius := maxf(Actor.MIN_ROPE,line.length())
		var direction := Vector3.UP if line.is_zero_approx() else line.normalized()
		var toward := global_basis.inverse()*direction
		if not _held:
			_overhead = smoothstep(-.37,.69,toward.z)
		# Tangential speed predicts line tension.
		# Reach with the free hand before the overhead catch.
		var tangential := actor.velocity.slide(direction)
		var load := tangential.length_squared()/radius+Actor.GRAVITY*direction.y
		lift = load*direction.y-Actor.GRAVITY
		tension = smoothstep(15.,47.,load)*smoothstep(.09,.22,_hold_time)
		catch = smoothstep(21.,41.,load)*smoothstep(.21,.61,direction.y)
		catch *= (1.-smoothstep(.36,.76,absf(toward.x)))*smoothstep(.18,.39,_hold_time)
		taken = smoothstep(-.33,.48,toward.z)
		var pull := smoothstep(-.93,.45,toward.z)
		_swing_arc = lerpf(_swing_arc,pull,1.-exp(-16*dt))
	elif actor.grounded:
		_missed = false
		_hold_time = 0
		_release_time = 0
		_swing_arc = 0
	elif _hold_time>0:
		if _held:
			_missed = actor is Climber and actor.released and not actor.good_release
		_release_time += dt
	_held = actor.hooked
	_arc.follow(actor,_handoff,_hold_time,_release_time,lift,dt)
	catch = maxf(catch,_wall.load)
	_tension = lerpf(_tension,tension,1.-exp(-15.*dt))
	_support_load = move_toward(_support_load,catch,dt*(3.85 if catch>_support_load else 5.0))
	_through = lerpf(_through,taken,1.-exp(-16.*dt))
	_descent = lerpf(_descent,smoothstep(-1.,9.,-actor.velocity.y),1.-exp(-12.*dt))
	var surprise := 1.-smoothstep(.38,.79,_release_time) if _missed else 0.
	if actor.dead:
		surprise = 1.-smoothstep(.25,.55,_fall)
	_alarm = lerpf(_alarm,surprise,1-exp(-18*dt))


func _prepare_landing(dt: float) -> float:
	# Reach before contact. Trigger the impact spring on the collision tick.
	var amount := 0.0
	var approach := .0
	if not actor.grounded and actor.velocity.y < (1. if actor.hooked else -1.) and not actor.dead:
		var arrival := 1.
		var normal := Vector3.ZERO
		var rim := .0
		if _primary and not actor.hooked:
			# Brace for the first surface along the flight. A trailing
			# boot needs time to come down even when only the capsule's
			# leading edge reaches the boards, or a wall catches the dive.
			var player := actor as Climber
			var travel := player.velocity
			var contact := player.test_move(player.global_transform,travel*.32,_arrival)
			if not contact and player.diving:
				# The speed cap can shorten a fast dive just enough to
				# catch the far edge of a platform.
				travel = player.drift()
				contact = player.test_move(player.global_transform,travel*.32,_arrival)
			if contact:
				arrival = _arrival.get_travel().length()/travel.length()
				normal = _arrival.get_normal()
		else:
			var feet := actor.global_position
			var lead := Vector3(actor.velocity.x,0,actor.velocity.z)*.07
			if actor.hooked:
				# A sideways swing can brush the lip with the side of the
				# capsule without its centre ever passing over the surface.
				var travel := global_basis.inverse()*lead
				if absf(travel.x)>maxf(.3,absf(travel.z)):
					rim = signf(travel.z)
					lead += global_basis.z*.44*rim
			_probe.from = feet+lead+UP*(.57 if actor.hooked else .25)
			_probe.to = _probe.from-UP*2.3
			var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
			if hit:
				arrival = (feet.y-hit.position.y)/maxf(1.,-actor.velocity.y)
				normal = hit.normal
		approach = 1.-smoothstep(.09,.32,arrival)
		if normal.y>.55:
			amount = 1.-smoothstep(.01,.18,arrival)
			if actor.hooked and amount>.0 and _arc.landing==.0:
				_arc.rim = rim if normal.y<.9 else .0
	_arc.landing = move_toward(_arc.landing,amount if actor.hooked else .0,dt*12.)
	if not actor.grounded and _arc.landing==.0:
		_arc.rim = .0
	_preplant = move_toward(_preplant,.0 if actor.hooked else amount,dt*(7.5 if actor.grounded else 11.0))
	var load := maxf(.41*_preplant,smoothstep(.025,.144,-_land))
	_brace = lerpf(_brace,load,1.-exp(-21*dt))
	return maxf(approach,_preplant)


func _gestures(dt: float):
	var portrait := 1.0 if greeting else 0.0
	_menu = portrait if _first else move_toward(_menu,portrait,dt*3.9)
	var warning: float = actor.warn if actor is Climber else 0.
	var dazed: float = actor.stagger if actor is Climber else 0.
	# Plant and coil early so rivals can read the windup. Draw back fully just before release.
	var load := .57*smoothstep(.0,.27,warning)+.43*smoothstep(.22,.96,warning)
	_warning = lerpf(_warning,load,1-exp(-24*dt))
	_dive.follow(warning,focus,global_transform,_air_time,dt)
	_stagger = lerpf(_stagger,dazed,1-exp(-35*dt))
	_recover = move_toward(_recover,0,dt*2.18)
	if celebrating or _cheer>0:
		_celebration += dt
		_portrait.win(_celebration,actor.name)
	else:
		_celebration = 0.0
	var cheer := smoothstep(.21,.51,_celebration)*(1-smoothstep(1.71,2.48,_celebration))
	_cheer = move_toward(_cheer,cheer if celebrating else 0.0,dt*6.3)


func _reset_motion():
	# A teleport or return from a tumble has no previous limb pose.
	_first = true
	_strike.reset()
	_leap.reset()
	_air.reset()
	_dive.reset()
	_pivot.reset()
	for foot in _plant:
		foot.reset()
	_wall.reset()
	_climb.reset()
	rotation.y = 0
	_old_velocity = actor.velocity
	_old_yaw = actor.rotation.y
	_turned = 0
	_inertia = Vector3.ZERO
	_gait.reset()
	_flight = 0
	_air_time = 0
	_grip = 0
	_fall = 0
	_burst = 0
	_extend = .0
	_land = 0
	_land_rate = 0
	_impact_time = 1
	_impact_load = .0
	_landing_fold = .0
	_brace = 0.
	_held = false
	_preplant = 0
	_hold_time = 0
	_release_time = 0
	_swing_arc = 0
	_overhead = 0
	_assist = 0
	_support_load = 0
	_arc.reset()
	_tension = 0
	_descent = 0
	_through = 0
	_launches = 0
	_lead = 1
	_flair = 0
	_missed = false
	_alarm = 0
	_joy = .0
	_effort = .0
	_celebration = .0
	_cheer = .0
	_drop = 0
	_spin = Vector3.ZERO
	_warning = 0
	_stagger = 0
	_recover = 0
	for spring in [_tail,_brush,_tip,_scarf,_pack,_purse,_coil]:
		spring.reset()
	_ground.reset()


func _locomotion(speed: float, dt: float):
	var settled := (1.-_gait.pace)*(1.-_grip)*(1.-_flight) if actor.grounded else .0
	_ground.follow(actor,global_basis,settled,dt)
	_arc.settle(actor,global_basis,speed,dt)
	var incline := _ground.incline
	var cycle := _gait.phase*TAU
	var run := _gait.pace*(1.0-_flight)
	var lift := smoothstep(0,14,speed)
	var step := sin(cycle)*run
	var breath := sin(_clock*2.61)
	var tug := global_basis.inverse()*actor.chest().direction_to(_last_hook)
	var hang := smoothstep(0,1,_grip)
	var over := cos(_clock*1.34)
	var settle := (1-_gait.pace)*(1-_flight)
	var twist := -.205*_menu
	var lead := float(_lead*2-1)
	var reach := smoothstep(.10,.55,_hold_time)*(1.-_descent)*(1.-_tension)
	var kick := lead*hang*(.138+.15*_swing_arc+.064*_flair-.34*_through-.18*reach)
	var glide := smoothstep(.09,.38,_release_time)*(1-_preplant)*_flight
	var drive := _gait.drive()*run
	var sprint := _gait.sprint
	var brake := _gait.stop*(1.-_flight)
	var float_step := _leap.stride*(1.-_burst)*(1.-_leap.drive)
	var cast := _arc.cast*(1.-_burst)*(1.-_wall.weight)
	# The pelvis catches the fall. The shoulder over the loaded leg
	# follows through a few frames later, even as the knees rebound.
	var sink := _impact_load*smoothstep(.0,.085,_impact_time)*(1.-smoothstep(.103,.275,_impact_time))
	var shift := Vector3(
		-.032*step+(.018+.023*over)*settle+.046*lead*sink,
		-.023+.004*breath+_land + run*(-.017-.021*sprint-(.021+.034*sprint)*cos(2*cycle-.31-.47*sprint)),
		.013*settle-.018*run-.25*_land)
	shift.x -= .028*_cheer+.040*_warning
	shift.y -= .036*run*absf(_gait.toward.x)+.136*brake
	shift.z += .048*brake
	shift.x += .029*_menu-.037*_style*settle
	shift += _strike.pelvis+_pivot.shift+_dive.shift
	shift += _leap.shift()
	shift += Vector3(.023,.041,-.053)*_extend
	shift += Vector3(-.023,.024,-.052)*cast
	shift.y += .027*_arc.kick-.021*_arc.load
	if actor.grounded and _impact_time>.29 and not tracking and run>.0:
		var brace := run*smoothstep(2.7,5.6,absf(_turned))*(1.-smoothstep(8.,12.,speed))
		brace *= smoothstep(.937,.992,actor.get_floor_normal().y)*(1.-_pivot.ready)
		shift.y -= .042*brace
	shift.y -= .005*_menu+.009*absf(_style)*settle
	shift.y -= .192*_warning+.083*_stagger
	shift.z += .088*_warning + .062*_stagger
	shift += hang*Vector3(.038*lead*(1-2*_swing_arc),-.084*_tension+.031*reach,
			.077*reach-.052*_through)
	shift.y += .020*_cheer - .059*exp(-pow((_celebration-.32)*10,2))*float(celebrating)
	if celebrating:
		shift.y += .019*_portrait.breath-.038*_portrait.exhale
		shift.x += .052*_portrait.exhale
	var tilt := clampf(_turned*.041-_inertia.x*.0027,-.24,.24)
	tilt += .16*_alarm*sin(_release_time*11.7)+.19*_drop*sin(_air_time*7.8)
	var hip := Vector3(
		-(.023+.057*sprint)*run + hang*(.095-.17*reach+.14*_through) - .28*_burst + .36*_land,
		-.139*drive+.065*settle+kick-.147*_warning+.12*lead*glide+.086*_menu,
		.059*step+.049*settle+tilt*.27+.12*lead*hang*(1-1.69*_swing_arc)+.047*_menu)
	hip.y += .29*_strike.weight*_strike.knee*_strike.side-.174*_style*settle
	hip.y += .12*lead*sink
	hip.x -= .09*brake
	# The hips trail the grip on the downswing and lead the kick at the bottom.
	var swing_pitch := (.19*_arc.kick-.23*_arc.load+.084*_arc.rise)*(1.-_burst)
	hip.x += swing_pitch-.076*_extend
	hip.y += .084*lead*float_step
	hip.y -= .114*cast
	hip.z += .084*cast
	hip += _leap.pelvis()
	hip.z -= .056*_style*settle
	if _wall.weight>0:
		shift = shift.lerp(Vector3(-.053*_wall.side,-.095+.013*breath,.083),_wall.weight)
		hip = hip.lerp(Vector3(.067,-.17*_wall.side,.128*_wall.side),_wall.weight)
	shift -= incline*.145
	shift.y -= .158*_ground.effort
	hip.z -= incline.x*.146
	hip.x += incline.z*.137
	if _climb.weight>0:
		shift = shift.lerp(_climb.shift,_climb.weight)
		hip = hip.lerp(_climb.hip,_climb.weight)
	var soaring := _air.weight*(1.-_strike.weight)
	hip = hip.lerp(_air.hip,soaring)
	shift.y += .09*soaring*_air.dive
	var pelvis := _angles("Hip",hip+_dive.hip,shift)
	var lean := clampf(_inertia.z*.0037,-.19,.19)-.45*_burst+1.64*_land
	lean -= (.057+.208*sprint)*run*maxf(.19,-_gait.toward.z)
	lean -= (.111+.066*_leap.fall)*float_step*_leap.forward+.409*brake
	tilt -= .14*_leap.bank*float_step
	tilt -= .049*step+.132*run*_gait.toward.x
	var fold := .327*sink
	if _primary and not actor.hooked and _strike.weight==.0 and _leap.shock==.0:
		# Brace before a hard drop. Fold with the landing spring and let
		# the shoulders rise as the next stride passes under the body.
		var prepare := _preplant*smoothstep(9.,14.,-actor.velocity.y)
		var load := smoothstep(.48,.91,_impact_load)*(1.-smoothstep(.073,.17,_impact_time))
		var stride := maxf(_leap.stride,_gait.sprint*_gait.pace)
		lean -= .14*prepare*(1.-stride)
		fold += (.155-.97*_land)*load*(1.-stride)
	# A jump or cast can lift the feet before the chest has unfolded.
	if _primary and not actor.grounded and _burst==.0:
		fold = move_toward(_landing_fold,.0,dt*12.)
	_landing_fold = fold
	lean -= fold+.065*_preplant
	lean -= .134*cast+.105*_extend+.34*swing_pitch
	tilt += .079*cast
	lean += hang*clampf(.14+tug.z*.29-.19*reach+.08*_tension,-.39,.37)-_flight*.13*lift
	lean -= incline.z*.139+.065*_ground.effort
	tilt += incline.x*.218
	var counter := .295*drive+twist-(.095+tug.x*.39)*hang-.095*settle-.15*_cheer
	counter -= .224*lead*sink
	counter -= lead*.213*float_step+.127*_gait.arm_ahead*brake
	counter += .43*cast+.186*_extend
	tilt += .083*lead*sink
	counter += _pivot.twist-.31*_pivot.lag-.15*_pivot.guard
	lean -= .086*_pivot.ready+.11*_pivot.guard
	counter += .31*_style*settle-.92*kick+glide*(.18*_flair-.2*lead)+.18*_style*hang
	counter += hang*(.27*reach-.19*_descent+.27*_through)
	tilt += hang*lead*(-.12+.21*reach+.14*_tension-.17*_through)
	lean += .17*_alarm+.19*_drop-.44*_warning+.32*_stagger
	counter += -.35*_warning+.33*_burst-.32*_stagger
	tilt -= .23*_warning-.19*_burst-.25*_stagger
	counter += .27*_drop*cos(_air_time*5.7)+_strike.twist+_dive.twist
	if celebrating:
		lean += .074*_portrait.breath-.123*_portrait.exhale
		counter += .127*_portrait.exhale-.078*_portrait.breath
	lean += _strike.pitch+_dive.lean
	tilt += _strike.roll+_dive.tilt
	var launch := _leap.shoulders()
	lean += launch.x
	counter += launch.y
	tilt += launch.z
	lean = lerpf(lean,_air.shoulders.x,soaring)
	counter = lerpf(counter,_air.shoulders.y,soaring)
	tilt = lerpf(tilt,_air.shoulders.z,soaring)
	if _wall.weight>0:
		lean = lerpf(lean,.215+.04*breath,_wall.weight)
		counter = lerpf(counter,-.48*tug.x+.055*_wall.side,_wall.weight)
		tilt = lerpf(tilt,-.26*tug.x,_wall.weight)
	counter = _pivot.shoulders(counter)
	if _climb.weight>0:
		lean = lerpf(lean,_climb.lean,_climb.weight)
		counter = lerpf(counter,_climb.twist,_climb.weight)
		tilt = lerpf(tilt,_climb.roll,_climb.weight)
	_angles("Waist",Vector3(.58*lean,.50*counter,.36*tilt))
	var chest := _angles("Chest",Vector3(.42*lean+.012*breath,.50*counter,
		.37*tilt-.065*hang*(1.-_support_load)+.022*over*settle+.084*_warning+.109*_cheer-.087*_menu))
	_gaze(chest,hang,dt)
	_secondary(lift,hang,dt)
	for i in 2:
		_leg(i,pelvis,speed,hang,dt)
		_arm(i,run,hang,dt)
		if (hang>0 and (i==1 or _support_load>0)) or _strike.weight>0:
			_arm(i,run,hang,dt,true)
	# Lift the belt pouch over the raised thigh. Let it lag as the boot drops.
	var knee := _frames[_bones[&"KneeR"]].origin
	var high := smoothstep(.634,.947,knee.y)
	var sway := _purse.follow(Vector3(.35*high,.12*high-.17*tilt,.28*high+.04*step),26,dt)
	_angles("Purse",sway,Vector3(.018,.016,-.012)*high)
	high = smoothstep(.61,.95,_frames[_bones[&"KneeL"]].origin.y)
	var rope := _coil.follow(Vector3(.46*high,-.14*high-.21*tilt,-.61*high+.06*step),19,dt)
	_angles("Coil",rope,Vector3(-.032,.019,-.017)*high)


func _gaze(chest: Transform3D, hang: float, dt: float):
	var look := Vector3(0,-_pivot.lag*.58,0)
	var eye_line := _pivot.threat if _pivot.threat.is_finite() else focus
	if eye_line.is_finite() or actor.hooked:
		var target := actor.anchor if actor.hooked else eye_line
		var direction := to_local(target)-chest*Vector3(0,.33,0)
		if direction.length_squared()>.2:
			direction = direction.normalized()
			if direction.z>.74 and absf(direction.x)<.23:
				# Keep the previous shoulder until a backward turn has a clear direction.
				look.y = -.71 if _look.y<-.02 else .71
			else:
				look.y = clampf(atan2(-direction.x,-direction.z),-.71,.71)
			look.x = clampf(asin(clampf(direction.y,-1,1)),-.45,.69)
			# Once past the anchor, find the landing instead of craning back.
			if actor.hooked:
				look *= 1-smoothstep(-.10,.54,direction.z)
	if _menu>0:
		_portrait.advance(dt)
	if greeting or celebrating:
		look += _portrait.head
	elif not actor.hooked:
		if actor.name==&"Player" and not focus.is_finite():
			# At rest, scan the treeline for overhead anchors.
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
	look.z += .035*sin(_clock*1.82)-.088*hang+.056*_warning-.10*_stagger+.058*_cheer
	look.x += .04 + .028*cos(_clock*2.68)+.95*_land-.071*_warning+.23*_stagger
	look.x = lerpf(look.x,-.18,smoothstep(.035,.144,-_land))
	look.x = lerpf(look.x,-.048,.86*_warning*(1.-_dive.weight)+.41*_burst)
	look.x = lerpf(look.x,-.38,_alarm)
	look.x += .22*_drop*cos(_air_time*5.4)
	look.x += .15*_leap.drive-.17*_leap.tuck-.23*_leap.shock
	look.z -= .108*_leap.drive*_leap.side
	look.z += .084*_arc.kick-.055*_arc.rise
	look.x = lerpf(look.x,-.22-1.43*_air.dive,_air.weight)
	look.z += .19*_air.bank*_air.weight
	look = look.lerp(_strike.gaze,.95*_strike.weight)
	look.y = _pivot.watch(look.y)
	look = look.lerp(_climb.look,_climb.weight)
	look *= 1-smoothstep(0,.12,_fall)
	# Follow a fixed point in the world while the feet turn underneath.
	_look = look if _first else _pivot.follow_point(_look,look,dt)
	# Counter the shoulder roll. Split the motion at the base of the neck.
	var gaze := _look
	if _climb.weight>.0:
		# A steep trunk can put the next handhold almost directly above
		# the chest. Limit pitch before converting to avoid a roll flip.
		gaze.x = minf(gaze.x,chest.basis.get_euler().x+.93)
	var local := (chest.basis.inverse()*Basis.from_euler(gaze)).get_euler()
	local.x = clampf(local.x,-.62,.74)
	local.y = clampf(local.y,-.83,.83)
	local.z = clampf(local.z,-.45,.45)
	var release := local
	# Leave space for the raised sleeve and keep the chin above the wrists.
	var arm_up := maxf(hang,_cheer*_portrait.reach)
	local.z = lerpf(local.z,maxf(local.z,-.11),arm_up)
	local.z = lerpf(local.z,minf(local.z,.11),hang*_support_load)
	local.x = lerpf(local.x,maxf(local.x,-.15),hang*_support_load)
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
	effort = maxf(effort,.71*_air.dive*_air.weight)
	effort = maxf(effort,_strike.weight)
	effort = maxf(effort,_climb.weight*(.36+.49*sin(PI*_climb.mantle)))
	var joy := .024*hang+.36*_arc.rise
	joy += .54*_leap.second*(_leap.weight-_leap.drive)
	effort = maxf(effort,.81*_leap.tuck+.41*_leap.drive)
	effort = maxf(effort,.37*_gait.sprint*_gait.pace*(1.-_flight)+.23*_gait.stop)
	effort = maxf(effort,.64*_arc.load+.29*_arc.kick+.51*_arc.brace)
	# Finish an in-progress blink as the camera leaves the portrait.
	if _menu>0:
		joy += _portrait.warmth*_menu
		blink = lerpf(blink,_portrait.lids,_menu)
	elif celebrating:
		joy += _portrait.warmth
		blink = _portrait.lids
	_joy = minf(1,joy) if _first else lerpf(_joy,minf(1,joy),1-exp(-10*dt))
	_effort = lerpf(_effort,effort,1-exp(-11*dt))
	blink *= (1-_alarm)*(1-dazed)
	_face.set_blend_shape_value(_dazed_index,dazed)
	_face.set_blend_shape_value(_blink_index,blink)
	_face.set_blend_shape_value(_alarm_index,_alarm)
	_face.set_blend_shape_value(_joy_index,_joy*(1-_effort)*(1-_alarm)*(1-dazed))
	_face.set_blend_shape_value(_effort_index,_effort*(1-_alarm)*(1-dazed)*(1-blink))
	# Eyes lead the head. Slide iris and glints over the cornea and recenter during blinks.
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


func _secondary(wind: float, hang: float, dt: float):
	var wave := sin(_clock*5.4)+.34*sin(_clock*9.2)
	var bob := _gait.pace*(1.-_flight)*cos(_gait.phase*TAU*2)
	var load := clampf(_inertia.y*.005,-.18,.24)
	# Counterbalance turns from the hips. Let each successive section lag
	# farther behind, keeping the bend shallow at the belt opening.
	var sway := sin(_clock*2.6+.6*_style)
	var pitch := .13*wind+.37*load+.044*bob+.025*wave-.14*_drop
	pitch += .23*_leap.drive-.24*_leap.tuck-.19*_gait.stop
	var turn := -.036*_turned-.002*_inertia.x+.11*sway-.012*_spin.y
	turn += .16*sin(TAU*_gait.phase-.46)*_gait.pace*(1.-_flight)
	var flare := .0
	if actor.name==&"Player":
		# Carry the tail beside the backpack while waiting to launch.
		turn += .23*(1.-_gait.pace)*(1.-_flight)
		# Fan the squirrel's high curl out at speed so it clears the head.
		if species=="squirrel":
			flare = (.17+.22*wind)*(1.-_menu)*(1.-_cheer)
	# The brush curls to the right. Sweep it clear of the kicking boot
	# in the chase view, with the same lag as the rest of the tail.
	turn = clampf(turn,-.21,.27)-.43*_lead*maxf(_arc.load,_arc.kick)
	turn -= _leap.side*(.36*_leap.drive-.22*_leap.tuck)
	turn -= .22*_arc.cast
	turn += _air.weight*(.43*(_lead*2.-1.)+.12*sway-.18*_air.bank)
	if _climb.weight>.0:
		turn -= 2.65*_climb.balance*_climb.weight
		pitch += .11*_climb.weight*sin(PI*_climb.mantle)
	pitch = clampf(pitch,-.11,.15)+.69*_air.weight*_air.dive
	var root := _tail.follow(Vector3(pitch,turn,.04*wave-.25*flare),17,dt)
	var bend := _brush.follow(Vector3(.75*root.x+.04*wave,.59*root.y,.06*sway-flare),13,dt)
	_angles("Tail",root)
	_angles("Brush",bend)
	_angles("Tip",_tip.follow(bend*.7+Vector3(.046*wave,.084*sway,.029*bob),10,dt))
	for i in 2:
		var side := float(i*2-1)
		var perk := .09*_alarm-.10*_effort-.09*_stagger
		var flick := pow(maxf(0.,sin(2.12*_clock+side)),18.)*(1.-wind)
		_angles("Ear"+LABEL[i],Vector3(.11*wind+.16*load+.031*bob-.06*flick,
				-.088*_look.y+side*.12*flick,side*(perk-.036*sway-.08*flick)))
	var pack := _pack.follow(Vector3(-load*.25+.025*bob,.014*_turned,.0017*_inertia.x),19,dt)
	_angles("Pack",pack,Vector3(.0,.13*pack.x,-.012-.17*absf(pack.x)))
	var flutter := Vector3(
		-.29*hang + .080*wave,.09+wind*(.48-.19*hang)-.036*_turned,
		.095*wave + .075*load + .041 - .12*hang)
	flutter += Vector3(.102*_style,.17*_style,.12*_style+.09*_flair)
	flutter.x += -.22*_gait.pace*(1-_flight)-.79*_drop
	flutter += Vector3(.27*_leap.drive,.28*_leap.tuck*_leap.side,.16*_leap.shock)
	flutter.y += .21*_arc.cast
	flutter.z -= .32*_drop+.044*_spin.z
	if greeting:
		flutter += Vector3(.043,.264,.048)
	_angles("Silk",_scarf.follow(flutter,16,dt))
	var reach := Vector3(-.008,.0,.008+.014*wind)*(0.25 if greeting else 1.0)
	_angles("Frill",Vector3(.05*wave,.06*wind,.28*sin(_clock*6.3-1)+.08),reach)
	_angles("Hem",Vector3(.12*wave,.11*wave,.36*sin(_clock*6.3-2.1)),reach)


func _leg(i: int, pelvis: Transform3D, speed: float, hang: float, dt: float):
	var label: String = LABEL[i]
	var s := float(2*i-1)
	var hip := pelvis*_rest[_bones["Thigh"+label]]
	var ankle := Vector3(s*_stance.x,.107,-s*_stance.y)
	ankle.z += s*.043*_menu
	var angles := Vector3(-.15*_pivot.lift[i],_pivot.foot[i]-s*_stance.z,0)
	if _pivot.ready>0:
		ankle.x += s*.021*_pivot.guard
		ankle = ankle.rotated(UP,_pivot.foot[i])
		ankle.y += .093*_pivot.lift[i]
	var cycle := _gait.boot(i,angles.x,_warning)
	var path := _pivot.path(Vector3(cycle.x,cycle.y,cycle.z),s)
	var foot := _plant[i]
	ankle = ankle.lerp(path,_gait.pace)
	ankle = ankle.lerp(Vector3(.239*s,.107,.264*s),_warning*(1-_flight))
	angles.x = cycle.w
	if i==1:
		angles.x -= .41*_warning
		ankle.y += .071*_warning
	angles.y *= 1-.76*_gait.pace
	ankle.y += .003
	var ground_step := ankle
	var ground_angles := angles
	var leading := i==_lead
	var air := IK.released_foot(s,leading,_lead,_release_time,_air_time,
			.0 if _primary else _alarm,.0 if _primary else _drop)
	if hang>0:
		var swing := IK.suspended_foot(s,leading,_hold_time,_style,_flair,_descent,_tension,_through)
		air = air.lerp(swing,hang)
	if _leap.weight>.0:
		air = _leap.foot(air,s)
	var strike_time := smoothstep(.17,.445,Actor.DASH_PERIOD-actor.dash_cooldown)
	var drive := Vector3(.223,.609-.365*strike_time,-.168-.271*strike_time)
	var trail := Vector3(-.225,.383+.178*strike_time,.661-.051*strike_time)
	air = _dive.boot(i,air)
	air = air.lerp(drive if i==1 else trail,_burst)
	if _air.weight>.0:
		air = air.lerp(_air.ankle(s),_air.weight)
	var low_strike := _strike.weight*_strike.knee
	air = air.lerp(_strike.foot(s),low_strike)
	if _strike.parry:
		var toward := s==_strike.brace_side
		var block := Vector3(s*.29,.687,-.41) if toward else Vector3(s*.24,.39,.385)
		air = air.lerp(block,_strike.weight)
	if _wall.weight>0:
		air = air.lerp(_wall.foot(s),_wall.weight)
	var lifted := maxf(_flight if not actor.grounded else 0.,hang)
	ankle = ankle.lerp(air,lifted)
	var flex := -.45+.28*_swing_arc-.58*_through if leading else -.91+.51*_through
	flex -= .31*hang*(1-_tension)*(1-_descent)
	if _release_time>0:
		flex += (.34 if leading else .28)*smoothstep(.08,.3,_release_time)
	flex = _leap.pitch(flex,s)
	flex = lerpf(flex,-.52 if i==1 else -1.11,_dive.weight)
	flex = lerpf(flex,-.64+.71*strike_time if i==1 else -.85,_burst)
	if _air.weight>.0:
		flex = lerpf(flex,_air.pitch(s),_air.weight)
	flex = lerpf(flex,-.27 if s==_strike.side else -.96,low_strike)
	angles = angles.lerp(Vector3(flex,-.28*s,.11*s),lifted)
	if _wall.weight>0:
		angles = angles.lerp(_wall.boot(s),_wall.weight)
	if _preplant>0:
		var reach := Vector3(.19*s,.114,-.25) if leading else Vector3(.21*s,.221,.19)
		ankle = ankle.lerp(reach,_preplant)
		angles = angles.lerp(Vector3(.062 if leading else -.49,-s*.075,0),_preplant)
	if _impact_time<.21:
		# Release the planted toe early when the hips carry past it at speed.
		if leading:
			var fixed := to_local(_support)
			var time := maxf(_impact_time,.145*smoothstep(-.1,.56,fixed.z))
			var weight := 1.-smoothstep(.073,.146,time)
			var heel := smoothstep(.035,.102,time)*smoothstep(.3,2.4,speed)
			fixed.z = clampf(fixed.z,-.26,.31)-.049*heel
			fixed.x = clampf(fixed.x*s,.10,.292)*s
			fixed.y = .109+.04*heel
			ankle = ankle.lerp(fixed,weight)
			angles = angles.lerp(Vector3(-.242*heel,-s*.10,0),weight)
		else:
			var t := clampf(_impact_time/.119,0,1)
			var weight := 1.-smoothstep(.074,.20,_impact_time)
			var recover := Vector3(.21*s,.218+.024*sin(PI*t),.19-.24*t)
			recover.y -= .109*t
			recover.z = lerpf(recover.z,.11,smoothstep(.0,.15,_impact_time)*(1.-smoothstep(.4,2.4,speed)))
			ankle = ankle.lerp(recover,weight)
			angles = angles.lerp(Vector3(-.43*(1-t),-s*.13,0),weight)
	if actor.grounded and not actor.hooked and _warning<.01 and _preplant<.01 and _wall.weight<.01:
		var rest := Vector3(s*_stance.x,0.,-s*_stance.y)
		ankle = foot.place(global_transform,ankle,angles,speed,_plant[1-i],rest,_impact_time,dt)
		angles.y = foot.yaw
	else:
		foot.reset()
	ankle = _ground.place(i,ankle,self,actor.grounded,dt,_first or _impact_time<.002)
	var offset := ankle-hip
	var pole := (FORWARD+RIGHT*s*.24).rotated(UP,_pivot.foot[i]*.66)
	if _air.weight>.0:
		pole = pole.rotated(RIGHT,-2.12*_air.dive*_air.weight)
	pole = _wall.knee(s,pole)
	if _climb.weight>0:
		offset = _climb.foot(i,ankle)-hip
		angles = _climb.boot(i,angles)
		pole = _climb.knee(i,s,pole)
	var last_boot := _frames[_bones["Boot"+label]]
	var previous := last_boot.origin
	var boot := _solve_leg(label,pelvis,offset,pole,_ground.orient(i,angles),false)
	# This second solve leaves the fall capsules alone. A punch on a
	# loaded line still needs a step onto the branch below the rope.
	var stepping := _primary and actor.hooked and (actor.grounded or _arc.landing>.0)
	if _wall.weight==.0 and _climb.weight==.0 and (_strike.weight==.0 or stepping) and _dive.weight==.0:
		if actor.grounded and (actor.hooked or _arc.planted>.0):
			var stance := ankle
			var boot_angles := angles
			if actor.hooked:
				var weight := smoothstep(.025,.105,_arc.contact)
				stance = _arc.landing_step(previous,s,leading).lerp(ground_step,weight)
				stance.y += _ground.slope[i].y*(weight if _arc.rim!=.0 else 1.)
				var plant := -_arc.rim*.51 if _arc.rim!=.0 else (.0 if leading else -.44)
				boot_angles = Vector3(plant,-s*.08,.0).lerp(ground_angles,weight)
			var desired := _ground.orient(i,boot_angles)
			if _arc.planted>.0:
				var support := _arc.footing.place(i,ground_step,self,true,dt,true)
				stance = stance.lerp(support,_arc.planted)
				if actor.hooked:
					# Clear the uphill toe while stepping onto steep bark.
					stance.y += .04*sin(PI*_arc.planted)
				desired = desired.slerp(_arc.footing.orient(i,ground_angles),_arc.planted)
			if not _first:
				stance = previous.move_toward(stance,14.*dt)
			boot = _solve_leg(label,pelvis,stance-hip,pole,desired,true)
		elif not actor.grounded and (hang>.0 or _release_time>.0 or _arc.brace>.0):
			var weight := maxf(1.-smoothstep(.73,1.,_burst),_arc.landing if stepping else .0)
			# On a diving recast, wait for the hips to roll under the
			# shoulders before pulling the heels into the swing.
			weight *= 1.-_air.weight*_air.dive
			var shape := ankle.lerp(_arc.ankle(ankle,s,leading,_tension),weight)
			if not _first:
				shape = previous.move_toward(shape,14.*dt)
			var pitch := lerpf(angles.x,_arc.pitch(angles.x,leading),weight)
			if shape!=ankle or pitch!=angles.x:
				angles.x = pitch
				boot = _solve_leg(label,pelvis,shape-hip,pole,_ground.orient(i,angles),true)
		elif not actor.grounded and not _first and previous.distance_to(boot.origin)>12.*dt:
			# A buffered launch can follow a single planted frame. Lift the
			# boot from that position even if the flight blend is still high.
			boot = _solve_leg(label,pelvis,previous.move_toward(boot.origin,12.*dt)-hip,pole,boot.basis,true)
	# Follow the new mark through a dash or a glancing step on a bough.
	# A hard landing still has to plant the leading boot on the impact tick.
	var carry := _strike.weight>.0
	if actor.grounded:
		carry = carry or (_flight>.0 and _impact_time>.21 and not actor.hooked)
	else:
		carry = carry or _burst>.0 or (actor.hooked and _arc.contact>.0)
	if not _first and (_arc.toe_time>.0 or (_primary and carry)):
		# The display advances an extra fraction of a tick as contact fades.
		# Include that motion in the speed limit when rolling off sloping bark.
		var span := dt
		if _arc.toe_time>.0 and not (actor.grounded or actor.hooked):
			span /= 1.+minf(_contact_blend,dt*CONTACT_FADE)
		var leaving := _arc.toe_off(last_boot,boot,span)
		if leaving!=boot:
			boot = _solve_leg(label,pelvis,leaving.origin-hip,pole,leaving.basis,true)
	tips[i*2+1] = to_global(boot*Vector3(0,-.038,-.177))


func _solve_leg(label: String, pelvis: Transform3D, offset: Vector3, pole: Vector3,
		desired: Basis, visual: bool) -> Transform3D:
	var mid := IK.bend(offset,pole,-_rest[_bones["Knee"+label]].y,-_rest[_bones["Boot"+label]].y)
	var axis := offset.cross(pole).normalized()
	var thigh := IK.along(mid,axis)
	var calf := IK.along(offset-mid,axis)
	if visual:
		_skin("Thigh"+label,pelvis.basis.inverse()*thigh)
		_skin("Knee"+label,thigh.inverse()*calf)
		return _skin("Boot"+label,calf.inverse()*desired)
	_set_pose("Thigh"+label,pelvis.basis.inverse()*thigh)
	_set_pose("Knee"+label,thigh.inverse()*calf)
	return _set_pose("Boot"+label,calf.inverse()*desired)


func _arm(i: int, run: float, hang: float, dt: float, physical := false):
	var label: String = LABEL[i]
	var s := float(i*2-1)
	var assist := _support_load if physical else _assist
	var reaching := hang if i==1 else 0.0
	var swing := _gait.swing(s)
	var sway := .017*sin(_clock*2.61-.3*s)
	var load := hang if i==1 else hang*assist
	var shoulders := _frames[_bones[&"Chest"]].basis
	var shoulder_lift := (.041*_arc.cast+.031*_extend)*i
	if celebrating:
		shoulder_lift = .012*_portrait.breath-.017*_portrait.exhale
		shoulder_lift += .026*_portrait.reach if i==1 else -.008*_cheer
	var roll := Vector3(-.02*run,.075*swing*run,.13*reaching+.16*s*hang*_tension)
	var strain := _climb.shoulder(i) if _climb.weight>.0 else Vector3.ZERO
	var clavicle: Transform3D
	if physical:
		var lift := shoulder_lift+.034*reaching+.26*sway+.039*hang*assist
		clavicle = _capsule("Clavicle"+label,Basis.from_euler(roll),UP*lift+strain)
	else:
		var shift := Vector3(s*.043,-.023,-.027).lerp(UP*(.034*float(i)+.039),_wall.weight)
		clavicle = _angles("Clavicle"+label,roll,
			UP*(shoulder_lift+.26*sway)+RIGHT*.037*_cheer*i+shift*load+strain)
	var shoulder := clavicle*_rest[_bones["Arm"+label]]
	var weight := 1.-.58*s*_style
	var upper := Vector3(_carriage.x*weight+sway,-s*.08,s*(_carriage.y+sway))
	var elbow := Vector3(_carriage.z*weight+sway,.07*s,-s*.062)
	upper = upper.lerp(Vector3(-.24-.12*s,.16*s,.36*s),_pivot.ready)
	elbow = elbow.lerp(Vector3(.77-.14*s,.06*s,-.13*s),_pivot.ready)
	var footing := smoothstep(.28,.68,_ground.incline.length())
	if footing>0:
		var bank := _ground.incline
		var brace := clampf(.91*bank.z-.55*bank.x*s,.0,.76)
		upper = upper.lerp(Vector3(-.29+brace+s*.125,-s*.12,(.91+.26*s*bank.x+.15*s)*s),footing)
		elbow = elbow.lerp(Vector3(.54+.74*brace-.36*s*bank.x,.16*s,-.18*s),footing)
	upper = upper.lerp(_gait.upper(s,swing),run)
	elbow = elbow.lerp(_gait.elbow(s,swing),run)
	if _gait.stop>.001:
		var check := s==_gait.arm_ahead
		upper = upper.lerp(Vector3(.39 if check else -.99,-.12*s,.64*s),_gait.stop)
		elbow = elbow.lerp(Vector3(1.52 if check else .64,.1*s,-.12*s),_gait.stop)
	var flight := maxf(hang,_flight)
	var spread := .87+.19*_style+.29*(1.0-smoothstep(-9,1,actor.velocity.y))
	upper = upper.lerp(Vector3(-.38+.18*s+.1*sin(_clock*4.82),.14*s,s*spread),flight)
	elbow = elbow.lerp(Vector3(.39,.11*s,-.095*s),flight)
	if _leap.stride>.001:
		# Carry the arm opposite the knee through the flight. Let the
		# rear hand trail, then open both elbows for the running catch.
		var forward := i!=_lead
		var reach := .73-.34*_leap.fall if forward else -1.26+.31*_leap.fall
		var open := .82-.29*_leap.fall+.21*_leap.bank*s
		upper = upper.lerp(Vector3(reach,-.131*s,open*s),_leap.stride)
		elbow = elbow.lerp(Vector3(1.56 if forward else .53,.08*s,-.12*s),_leap.stride)
	if i==0:
		var sweep := smoothstep(.13,.67,_hold_time)
		var rear := -.92-.34*sweep+.84*_descent+.48*_swing_arc+.22*_style
		var side := -.84+.34*sweep-.61*_descent+.16*_flair+.20*_style
		upper = upper.lerp(Vector3(rear,-.06,side),hang)
		elbow = elbow.lerp(Vector3(.24+.51*sweep-.36*_descent+.17*_style,.10,-.06),hang)
		upper.x -= .28*_arc.cast
		elbow.x += .39*_arc.cast
	if _release_time>0:
		# Open the hands and shoulders when the line lets go.
		var lift := smoothstep(.025,.19,_release_time)*(1-smoothstep(.20,.54,_release_time))
		upper = upper.lerp(Vector3(-.48+.33*s,-.18*s,s*(1.43+.19*s)),lift)
		if not _primary:
			var beat := _release_time*9.1+s*1.4
			upper = upper.lerp(Vector3(.61*sin(beat),-.16*s,s*(1.74+.39*sin(beat))),_alarm)
			elbow = elbow.lerp(Vector3(.67+.26*cos(beat),0,-.09*s),_alarm)
		upper = upper.lerp(Vector3(.51-.14*s,-.08*s,1.03*s),_wall.release)
		elbow = elbow.lerp(Vector3(1.08,.1*s,-.19*s),_wall.release)
	if _drop>0 and not _primary:
		var beat := _air_time*8.8+s*1.58
		upper = upper.lerp(Vector3(.58*sin(beat),-.16*s,s*(1.91+.43*cos(beat))),_drop)
		elbow = elbow.lerp(Vector3(.56+.3*cos(beat),0,-.074*s),_drop)
	if _air.weight>.0:
		upper = upper.lerp(_air.upper(s),_air.weight)
		elbow = elbow.lerp(_air.elbow(s),_air.weight)
	if _leap.weight>.0:
		upper = _leap.upper(upper,s)
		elbow = _leap.forearm(elbow,s)
	if _leap.shock>.0:
		upper = upper.lerp(Vector3(-.52,-.12*s,.54*s),_leap.shock)
		elbow = elbow.lerp(Vector3(1.94,.09*s,-.13*s),_leap.shock)
	var absorb := _brace*(1.-.84*maxf(_leap.stride,_gait.sprint*_gait.pace))
	upper = upper.lerp(Vector3(-.67+s*.23,-s*.11,.61*s),absorb)
	elbow = elbow.lerp(Vector3(.84-.16*s,.10*s,-.091*s),absorb)
	# Guard the chin with the lead fist. Draw back the striking arm and uncoil into the dash.
	var windup := Vector3(-.32-.74*s,-.22*s,.53*s)
	upper = upper.lerp(windup,_warning)
	elbow = elbow.lerp(Vector3(1.75-.40*s,0,-.19*s),_warning)
	upper = upper.lerp(Vector3(-.94+.36*s,-s*.10,.72*s),_burst)
	elbow.x = lerpf(elbow.x,.58,_burst)
	if i==0:
		upper.z += .24*_extend
		elbow.x += .38*_extend
	upper = upper.lerp(Vector3(.42+.17*s,-.21*s,1.08*s),_stagger)
	elbow.x = lerpf(elbow.x,1.05,_stagger)
	if not physical and i==0 and hang>.0 and _support_load>.0:
		var open := _arc.rise*(1.-_burst)
		upper = upper.lerp(Vector3(-.66,-.14,-1.37),open)
		elbow = elbow.lerp(Vector3(.33,.09,-.09),open)
	var upper_basis := Basis.from_euler(upper)
	var fore_basis := Basis.from_euler(elbow)
	var fingers := clampf(.26+(.26+.61*_gait.sprint)*run-.21*flight+_warning+1.15*_burst,0,1.45)
	fingers = lerpf(fingers,1.28,_leap.reach if _leap.side!=s else _leap.tuck)
	var guard := _pivot.guard*(1.-_flight)*(1.-_burst)*(1.-_warning)*(1.-_stagger)
	if guard>0:
		var block := IK.guard(_frames[_bones[&"Chest"]],clavicle.basis,shoulder,s)
		upper_basis = upper_basis.slerp(block[0],guard)
		fore_basis = fore_basis.slerp(block[1],guard)
		fingers = lerpf(fingers,1.47,guard)
	var palm := Vector3(-.053,0,.04*s)
	palm += Vector3(-.082+.175*s*cos(TAU*_gait.phase-1.1),-.078*s,.04*s)*run
	if footing>0:
		palm += Vector3(-.45,s*.85,.34*s)*footing*maxf(.0,-_ground.incline.x*s)
	if i==1 and _burst>0:
		palm.y += .48*_burst
		var strike := IK.along(Vector3(.12,-.18,-.98),RIGHT)
		var follow := IK.along(Vector3(-.07,.12,-.98),RIGHT)
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*_pivot.reach(strike),_burst)
		fore_basis = fore_basis.slerp(strike.inverse()*follow,_burst)
	if _strike.weight>0:
		var aim := _strike.aim(s,shoulder,clavicle.basis,upper_basis,fore_basis,shoulders,physical)
		upper_basis = aim[0]
		fore_basis = aim[1]
		fingers = lerpf(fingers,1.60,_strike.weight)
	if _dive.weight>0:
		var tuck := _dive.reach*(1.-smoothstep(.0,.95,_strike.weight))
		upper_basis = upper_basis.slerp(_dive.arm(i),tuck)
		fore_basis = fore_basis.slerp(_dive.elbow(s),tuck)
	var palm_basis := Basis.from_euler(palm)
	if reaching>0 or assist>0:
		# Pivot the right shoulder toward a real anchor. The bend pole stays
		# outside the head and the final segment supports the rope in tension.
		var toward := to_local(_last_hook)-shoulder
		var d := toward.normalized()
		# On reverse launches, sweep the fist over the shoulder to avoid crossing the chest.
		if _overhead>0 and _hold_time<.22:
			var sling := _overhead*(1.-smoothstep(.058,.22,_hold_time))
			d = d.lerp(Vector3(.51,.80,-.31),sling).normalized()
		if physical:
			d = IK.capsule_reach(d,_through,assist)
		else:
			d = shoulders*IK.clear_temple(shoulders.inverse()*d,_through,assist)
		var humerus := -_rest[_bones["Elbow"+label]].y
		var radius := -_rest[_bones["Hand"+label]].y
		var length := minf(toward.length(),humerus+radius-.006)
		if not physical and i==1:
			length -= .157*_arc.transfer
		var target := d*maxf(.08,length)
		if not physical and i==1 and hang==1. and not _first:
			# On a reverse cast the arm travels around the outside of the
			# head. Carry the wrist through the turn over several ticks.
			var last := _frames[_bones[&"HandR"]].origin-shoulder
			target = last.move_toward(target,16.*dt)
		var cuff := Basis.IDENTITY
		if assist>0:
			var grip := _wall.grip(_frames[_bones[&"Chest"]],to_local(_last_hook),s,PALM,_descent,physical)
			cuff = grip.basis
			var stack := grip.origin-shoulder
			target = target.lerp(stack,assist) if i==1 else stack
			reaching = hang if i==1 else assist*hang
		var pole := Vector3.ZERO if physical else shoulders*Vector3(s*1.3,-.97,-.14)
		var arm := IK.reach(clavicle.basis*upper_basis,fore_basis,target,s,
				reaching,humerus,radius,_wall.weight,_wall.release,pole)
		fingers = lerpf(fingers,.97,reaching)
		palm_basis = Basis.from_euler(palm.lerp(Vector3(-.62,.14*s,-.123*s),reaching))
		if (_primary and not physical and i==1 and not actor.hooked
				and _strike.weight==.0 and _leap.shock==.0):
			# Landing ends the aerial swing. The grip still fades, even if
			# the next stride carries the player off the bough.
			var elapsed := _release_time if _release_time>.0 else GRIP_RELEASE*(1.-_grip)
			var release := (1.-_burst)*(1.-_wall.release)*(1.-_climb.weight)
			release *= 1.-smoothstep(.12,GRIP_RELEASE,elapsed)
			var open := release*smoothstep(.0,.066,elapsed)
			reaching *= 1.-open
			fingers = lerpf(fingers,.09,open)
			if _release_time>.0:
				# Roll palm down as the forearm swings past the cheek.
				var sweep := -arm[1].y
				sweep.y = minf(sweep.y,-.09)
				arm[1] = arm[1].slerp(IK.along(sweep,UP),release*smoothstep(.05,.122,_release_time))
		upper_basis = clavicle.basis.inverse()*arm[0]
		fore_basis = arm[0].inverse()*arm[1]
		if assist>0:
			palm_basis = palm_basis.slerp(arm[1].inverse()*cuff,assist*hang)
	if actor.name==&"Plum" and i==1 and _flight<1.:
		# At rest Iris leans on her right hip, elbow angled behind her.
		var calm := (1.-run)*(1.-_flight)*(1.-_warning)*(1.-_stagger)*(1.-absorb)*(1.-guard)*(1.-footing)
		var hip := _frames[_bones[&"Hip"]]
		var toward := hip*Vector3(.211,.162,-.063)-shoulder
		var mid := IK.bend(toward,Vector3(.61,-.15,.27),.304,.258)
		var a := IK.along(mid,RIGHT)
		var b := IK.along(toward-mid,RIGHT)
		upper_basis = upper_basis.slerp(clavicle.basis.inverse()*a,calm)
		fore_basis = fore_basis.slerp(a.inverse()*b,calm)
		palm_basis = palm_basis.slerp(b.inverse()*IK.along(Vector3(-.42,-.69,-.57),RIGHT),calm)
	if _menu>0:
		if i==1:
			# Anchor the right glove to the breathing chest so it stays on the strap.
			var chest := _frames[_bones[&"Chest"]]
			var strap := chest*Vector3(.134,.005,-.159)
			var mid := IK.bend(strap-shoulder,chest.basis*Vector3(.50,-1,-.28),
					-_rest[_bones[&"ElbowR"]].y,-_rest[_bones[&"HandR"]].y)
			var axis := chest.basis*Vector3(.70,0,-.48)
			var a := IK.along(mid,axis)
			var b := IK.along(strap-shoulder-mid,axis)
			var grasp := chest.basis*IK.along(Vector3(-.44,1,-.09),FORWARD)
			upper_basis = upper_basis.slerp(clavicle.basis.inverse()*a,_menu)
			fore_basis = fore_basis.slerp(a.inverse()*b,_menu)
			palm_basis = palm_basis.slerp(b.inverse()*grasp,_menu)
			fingers = lerpf(fingers,1.22,_menu)
		else:
			upper_basis = upper_basis.slerp(Basis.from_euler(Vector3(-.25,.13,-.24)),_menu)
			fore_basis = fore_basis.slerp(Basis.from_euler(Vector3(.54,.04,.13)),_menu)
			fingers = lerpf(fingers,.49,_menu)
	if _cheer>0 and not actor.dead:
		if i==1:
			var pump := _portrait.reach
			var upstroke := Vector3(.43+.19*pump,-.64+1.57*pump,-.46+.18*pump)
			var raised := Vector3(-.42+.51*pump,.95,-.46+.22*pump)
			var a := IK.along(upstroke,RIGHT)
			var b := IK.along(raised,RIGHT)
			upper_basis = upper_basis.slerp(clavicle.basis.inverse()*a,_cheer)
			fore_basis = fore_basis.slerp(a.inverse()*b,_cheer)
			palm_basis = palm_basis.slerp(b.inverse()*IK.along(raised,Vector3.BACK),_cheer)
			fingers = lerpf(fingers,1.54,_cheer)
		else:
			upper_basis = upper_basis.slerp(Basis.from_euler(Vector3(-.54,.05,-.52)),_cheer)
			fore_basis = fore_basis.slerp(Basis.from_euler(Vector3(.66,.24,.72)),_cheer)
	if _climb.grip_load>0:
		var pose := _climb.arm(i,shoulder,clavicle.basis,upper_basis,fore_basis,palm_basis,
				-_rest[_bones["Elbow"+label]].y,-_rest[_bones["Hand"+label]].y)
		upper_basis = pose[0]
		fore_basis = pose[1]
		palm_basis = pose[2]
		fingers = lerpf(fingers,.19,_climb.grip_load)
	if physical:
		_capsule("Arm"+label,upper_basis)
		_capsule("Elbow"+label,fore_basis)
		return
	var wall: bool = _primary and _climb.weight==1. and actor.grip.mode==Climber.SurfaceGrip.Mode.WALL
	if not _first and _primary and (wall or _climb.weight<1. or actor.grip.mode==Climber.SurfaceGrip.Mode.FREE):
		# A climber can reach faster than a free arm swings. Still cap the
		# turn at a fork where the elbow can switch sides in one solve.
		var pinned := actor.hooked and reaching>=.999
		var sweep := dt*(1.1+.46*smoothstep(.44,.79,reaching)) if i==1 and actor.hooked and not pinned else dt
		if wall:
			sweep *= 1.7
		var target := clavicle.basis*upper_basis
		var arm := IK.follow_arm(_frames[_bones["Arm"+label]].basis,target,pinned,sweep,_strike.weight>.0)
		var fore := IK.follow_arm(_frames[_bones["Elbow"+label]].basis,target*fore_basis,pinned,sweep,_strike.weight>.0)
		if i==1 and _burst>.0 and not pinned and (_leap.shock>.0 or _strike.weight>.0):
			var stop := _leap.stop_fist(global_transform,shoulder,arm,fore,
					-_rest[_bones[&"ElbowR"]].y,-_rest[_bones[&"HandR"]].y,
					actor,dt if _strike.weight>.0 else .0)
			arm = stop[0]
			fore = stop[1]
		if wall:
			# Keep the glove facing the bark while the elbow catches up.
			palm_basis = fore.inverse()*(target*fore_basis)*palm_basis
		elif (hang>.0 or _strike.weight>.0 or _climb.grip_load>.0) and assist*hang<.99:
			var cuff := IK.follow_arm(_frames[_bones["Hand"+label]].basis,fore*palm_basis,false,dt*1.23)
			palm_basis = fore.inverse()*cuff
		upper_basis = clavicle.basis.inverse()*arm
		fore_basis = arm.inverse()*fore
	_set_pose("Arm"+label,upper_basis)
	_set_pose("Elbow"+label,fore_basis)
	var wrist := _set_pose("Hand"+label,palm_basis)
	var curl := lerpf(smoothstep(.18,1.41,fingers),.82,reaching)
	_angles("Thumb"+label,Vector3(-.09-.63*curl,-.081*s*curl,-s*(.043+.502*curl)))
	_angles("Grip"+label,Vector3(0,0,-s*fingers))
	var ends := _angles("Fingers"+label,Vector3(0,0,-s*(.048+1.017*fingers)))
	var tip := ends*Vector3(0,-.033,0)
	tips[i*2] = to_global(tip)
	if i==1:
		_grasp = wrist*PALM
		hand = to_global(_grasp)


func _ragdoll(dt: float) -> void:
	# Apply simulated rotations in actor space to preserve shoulder width, limb lengths
	# and skin binding.
	var to_actor := global_basis.inverse()
	var hip := _set_pose("Hip",to_actor*_ko.orientation("Hip"))
	_set_pose("Waist",hip.basis.inverse()*to_actor*_ko.orientation("Waist"))
	var spine := _ko.initial("Waist","Chest")
	var chest := _set_pose("Chest",spine)
	var head := to_actor*_ko.orientation("Head")
	var relative := chest.basis.inverse()*head
	var neck := _set_pose("Neck",Basis.IDENTITY.slerp(relative,.34))
	_set_pose("Head",neck.basis.inverse()*head)
	_look = _look.lerp(Vector3.ZERO,1-exp(-11*dt))
	_expression(Vector3.ZERO,0.,dt)
	_secondary(.45,0.,dt)
	_angles("Purse",_purse.follow(Vector3(.11,-.13,.19),14,dt))
	_angles("Coil",_coil.follow(Vector3(.18,.21,-.23),12,dt))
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
