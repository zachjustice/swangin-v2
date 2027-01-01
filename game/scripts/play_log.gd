extends Node

const Duel := preload("res://scripts/duel.gd")
const Chase := preload("res://scripts/chase.gd")
const Explorer := preload("res://scripts/explorer.gd")
const Mode := Duel.Climber.SurfaceGrip.Mode

var _run: Duel
var _camera: Chase
var _rig: Explorer
var _hero: Duel.Climber
var _inputs := {}
var _anchor := Vector3.INF
var _grounded := false
var _mode := Mode.FREE
var _await_contact := false


func _init(run: Duel, camera: Chase, rig: Explorer):
	_run = run
	_camera = camera
	_rig = rig
	_hero = run.player
	process_physics_priority = -1


func _ready():
	var build := "unknown"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--debug-build="):
			build = arg.trim_prefix("--debug-build=")
	_write("session",{"build":build,"godot":Engine.get_version_info().string,
			"physics_hz":Engine.physics_ticks_per_second})
	_run.restored.connect(_restored)


func _write(kind: String, fields := {}):
	var row := {"type":kind,"tick":Engine.get_physics_frames(),"frame":Engine.get_process_frames(),
			"ms":Time.get_ticks_msec(),"map":_run._grove.title}
	row.merge(fields)
	print("PLAY ",JSON.stringify(row,"",false))


func _notification(what: int):
	if what==NOTIFICATION_PAUSED and is_node_ready():
		_write("pause")
	elif what==NOTIFICATION_UNPAUSED and is_node_ready():
		_write("resume")


func _restored(index: int):
	if index==0:
		_reset()
		_write("respawn")


func _reset():
	_anchor = Vector3.INF
	_await_contact = false
	_grounded = _hero.grounded
	_mode = _hero.grip.mode


func _start():
	_reset()
	var settings := {}
	for key in _hero.tuning.KNOBS:
		settings[key] = _hero.tuning.get(key)
	_write("start",{"ranger":_rig.species,"movement":settings,"view":Chase.VIEW_NAMES[_camera.swing_view],
			"auto_pan":_camera.auto_pan,"sensitivity":_camera.sensitivity,"aim_help":_run.aim_help,
			"position":_xyz(_hero.position),"velocity":_xyz(_hero.velocity)})


func _physics_process(_dt: float):
	if _run.state!=Duel.ACTIVE:
		return
	if _run._time==0.:
		_start()
	var pad = _run.controller
	_inputs = {"move":_xyz(_run._movement()),"look":[_camera._look.x,_camera._look.y],
			"pad":pad.using_pad,"free_look":_run.free_look,"jump":_run._jump,"jump_held":_run._jump_held(),
			"dash":_run._dash_requested,"dash_move":_xyz(_run._dash_move),
			"sprint":_run._pressed.has(KEY_SHIFT) or pad.sprint_held,
			"brake":_run._braking(),"dive":_run._dive_held or pad.dive_held,"drop":_run._drop_requested,
			"grapple":_run._hook_held or pad.swing,"quick_cast":_run._quick_held,
			"cast_key":OS.get_keycode_string(_run._quick_pending) if _run._quick_pending else "",
			"target_anchor":_xyz(_run.target_anchor),
			"reel":_run._reel_axis(),"wheel":_run._wheel,"recall":_run._reset,"aim":_hero.kit.aiming,"fire":_hero.kit.wants_fire()}


func _xyz(point: Vector3) -> Variant:
	return [point.x,point.y,point.z] if point.is_finite() else null


func _rope() -> Dictionary:
	if not _hero.hooked:
		return {}
	var bends := []
	var points := _hero.bends.points
	for i in range(1,points.size()):
		bends.append(_xyz(points[i]))
	if points.size():
		bends.append(_xyz(_hero.swing_pivot))
	return {"current_anchor":_xyz(_hero.current_anchor()),"swing_pivot":_xyz(_hero.swing_pivot),
			"bends":bends,"length":_hero.rope_length+_hero.bends.fixed,
			"slack":maxf(.0,_hero.rope_length-_hero.chest().distance_to(_hero.swing_pivot))}


func _contacts() -> Array:
	var contacts := []
	for i in _hero.get_slide_collision_count():
		var hit := _hero.get_slide_collision(i)
		for j in hit.get_collision_count():
			var body := hit.get_collider(j) as Node
			contacts.append({"body":body.name if body else null,"shape":hit.get_collider_shape_index(j),
					"point":_xyz(hit.get_position(j)),"normal":_xyz(hit.get_normal(j))})
	return contacts


func _events(contacts: Array) -> Array:
	var events := []
	var anchor := _hero.current_anchor() if _hero.hooked else Vector3.INF
	if _hero.dead:
		_reset()
		return events
	if _anchor!=anchor:
		_await_contact = not _hero.hooked
		if _await_contact:
			events.append("release")
		else:
			events.append("transfer" if _anchor.is_finite() else "cast")
	if _await_contact and (contacts or _hero.grounded or _hero.grip.mode!=Mode.FREE):
		events.append("first_contact")
		_await_contact = false
	if _hero.grounded!=_grounded:
		events.append("landing" if _hero.grounded else "lost_footing")
	if _hero.grip.mode!=_mode:
		_mode = _hero.grip.mode
		events.append("grip_change")
	_anchor = anchor
	_grounded = _hero.grounded
	return events


func finish_tick():
	if _inputs.is_empty():
		return
	var grip := _hero.grip
	var tips := _rig.tips
	var slid := not _hero.dead and _hero.last_slide_tick==Engine.get_physics_frames()
	var contacts := _contacts() if slid else []
	_write("tick",{"events":_events(contacts),"input":_inputs,
			"position":_xyz(_hero.position),"velocity":_xyz(_hero.velocity),"speed":_hero.velocity.length(),
			"yaw":_hero.rotation.y,"dead":_hero.dead,"grounded":_hero.grounded,"air_brake":_hero.air_braking,
			"weapon":_hero.kit.Weapon.keys()[_hero.kit.weapon] if _hero.kit.enabled else null,
			"floor_normal":_xyz(_hero.get_floor_normal()) if slid and _hero.is_on_floor() else null,
			"grip":Mode.keys()[grip.mode],"grip_normal":_xyz(grip.normal) if grip.mode!=Mode.FREE else null,
			"lip":_xyz(grip.lip) if grip.mode in [Mode.LEDGE,Mode.MANTLE] else null,
			"top":_xyz(grip.top) if grip.mode in [Mode.LEDGE,Mode.MANTLE] else null,
			"landing_target":_xyz(grip.landing) if grip.mode==Mode.MANTLE else null,
			"support_point":_xyz(grip.footing.point) if grip.footing.body else null,
			"support_normal":_xyz(grip.footing.normal) if grip.footing.body else null,
			"mantle":grip.progress,"blocked":grip.blocked,"contacts":contacts,
			"hands":[_xyz(tips[0]),_xyz(tips[2])],"feet":[_xyz(tips[1]),_xyz(tips[3])],
			"camera":{"position":_xyz(_camera.position),"rotation":_xyz(_camera.rotation),
				"fov":_camera.fov,"occlusion":_camera.hero_occlusion,"visible":_camera.hero_visible,
				"distance":_camera.position.distance_to(_hero.chest())},
			"aim_point":_xyz(_run.grapple_aim_point),"target_anchor":_xyz(_run.target_anchor),
			"recast_target_anchor":_xyz(_run.recast_target_anchor),"rope":_rope()})
	_inputs = {}
