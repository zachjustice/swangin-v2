extends Node

const ArenaKeys := preload("res://scripts/arena_keys.gd")
const CHORDS := {
	JOY_BUTTON_X:"reel_in", JOY_BUTTON_B:"reel_out", JOY_BUTTON_Y:"recall",
	JOY_BUTTON_RIGHT_SHOULDER:"quick_cast"
}
const Grip := preload("res://scripts/surface_grip.gd")
const MOVE_DEADZONE := .18
const LOOK_DEADZONE := .16
const TRIGGER_ON := .35
const TRIGGER_OFF := .19
const RESET_SECONDS := 1.
const RADIANS_PER_PIXEL := .00244
const TURN_RATE := Vector2(3.84, 2.58)
const NAV_STICK := -2
const DIRECTIONS := {
	JOY_BUTTON_DPAD_UP: KEY_UP,
	JOY_BUTTON_DPAD_LEFT: KEY_LEFT,
	JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
	JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
}
const BUTTONS := [
	JOY_BUTTON_A,
	JOY_BUTTON_B,
	JOY_BUTTON_X,
	JOY_BUTTON_Y,
	JOY_BUTTON_LEFT_SHOULDER,
	JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_LEFT_STICK,
	JOY_BUTTON_RIGHT_STICK,
	JOY_BUTTON_START,
	JOY_BUTTON_BACK,
]

var move := Vector3.ZERO
var jump_held := false
var brake_held := false
var dive_held := false
var swing := false
var sprint_held := false
var wind := .0
var scores := false
var score_age := .0
var using_pad := false
var reset_fraction := .0
var playback := false

var _run
var _camera
var _hud
var _device := -1
var _removed := {}
var _page := -1
var _playing := false
var _focused := true
var _buttons := {}
var _left := Vector2.ZERO
var _right := Vector2.ZERO
var _lt := .0
var _rt := .0
var _block_left := false
var _block_right := false
var _block_lt := false
var _block_rt := false
var _resume_grapple := false
var _modifier := false
var _chords := {}
var _cast_ready := false
var _look_age := -1.
var _shorten := false
var _lengthen := false
var _jump := false
var _dash := false
var _center := false
var _resetting := false
var _nav_source := -1
var _nav_key := KEY_NONE
var _repeat := .0


func setup(run, camera, hud):
	_run = run
	_camera = camera
	_hud = hud
	_run.controller = self
	_run.practice_reset.connect(_clear)
	_hud.controller = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -10
	if not playback:
		Input.joy_connection_changed.connect(_connection)
		for id in Input.get_connected_joypads():
			_connection(id, true)
	_sync()


func _connection(id: int, connected: bool):
	if connected:
		_removed.erase(id)
		if _device < 0:
			_device = id
			_sample_device()
		return
	_removed[id] = true
	if id != _device:
		return
	var engaged := using_pad or jump_held or brake_held or dive_held or swing or not _buttons.is_empty() or move != Vector3.ZERO or wind != .0
	var pause_game: bool = engaged and _hud.page == _hud.Page.PLAY and not get_tree().paused
	_device = -1
	using_pad = false
	_buttons.clear()
	_left = Vector2.ZERO
	_right = Vector2.ZERO
	_lt = .0
	_rt = .0
	_resume_grapple = false
	_clear()
	if pause_game:
		_menu_key(KEY_ESCAPE)


func _sample_device():
	if _device in Input.get_connected_joypads():
		_buttons.clear()
		for key in BUTTONS + DIRECTIONS.keys():
			if Input.is_joy_button_pressed(_device, key):
				_buttons[key] = true
		_left.x = Input.get_joy_axis(_device, JOY_AXIS_LEFT_X)
		_left.y = Input.get_joy_axis(_device, JOY_AXIS_LEFT_Y)
		_right.x = Input.get_joy_axis(_device, JOY_AXIS_RIGHT_X)
		_right.y = Input.get_joy_axis(_device, JOY_AXIS_RIGHT_Y)
		_lt = Input.get_joy_axis(_device, JOY_AXIS_TRIGGER_LEFT)
		_rt = Input.get_joy_axis(_device, JOY_AXIS_TRIGGER_RIGHT)
	_clear()


func _notification(what: int):
	if not _hud or playback:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_resume_grapple = false
		_run.release_bindings()
		_clear()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_sample_device()


func clear_actions():
	jump_held = false
	brake_held = false
	dive_held = false
	swing = false
	sprint_held = false
	_modifier = false
	_chords.clear()
	_cast_ready = false
	_look_age = -1.
	wind = .0
	_shorten = false
	_lengthen = false
	_jump = false
	_dash = false
	_center = false
	_resetting = false
	reset_fraction = .0


func _clear(keep_cast := false):
	clear_actions()
	for action in ["fire","aim","free_look"]:
		_run.command(action,false,true)
	if keep_cast:
		_chords[JOY_BUTTON_RIGHT_SHOULDER] = "quick_cast"
		_cast_ready = _left.length()<.25
	else:
		_run.command("quick_cast",false,true)
	move = Vector3.ZERO
	scores = false
	score_age = .0
	_nav_source = -1
	_block_left = _left.length() > MOVE_DEADZONE
	_block_right = _right.length() > LOOK_DEADZONE
	_block_lt = _lt > TRIGGER_OFF
	_block_rt = _rt > TRIGGER_OFF


func release_swing():
	swing = false
	_resume_grapple = false


func _sync():
	var playing: bool = (
		_hud.page == _hud.Page.PLAY
		and not get_tree().paused
		and _run.state == _run.ACTIVE
		and _run.intro <= .0
		and not _run.player.dead
	)
	if _page == _hud.page and playing == _playing:
		return
	var keep_jump: bool = jump_held and (playing or get_tree().paused) and _run.player._jump_age >= .0
	var keep_brake := brake_held and (playing or get_tree().paused)
	var keep_dive := dive_held and (playing or get_tree().paused)
	if _playing and get_tree().paused:
		_resume_grapple = swing and _run.player.hooked
	var keep_cast: bool = ((playing or get_tree().paused) and _chords.has(JOY_BUTTON_RIGHT_SHOULDER)
			and _run.quick_hook and _run.player.hooked)
	var keep_scores: bool = scores and _page == _hud.page
	var held_time := score_age
	_clear(keep_cast)
	jump_held = keep_jump
	brake_held = keep_brake
	dive_held = keep_dive
	scores = keep_scores
	score_age = held_time if keep_scores else .0
	_playing = playing
	_page = _hud.page
	if playing and _resume_grapple and _run.player.hooked and _buttons.has(_run.bindings.pad.grapple):
		swing = true
	if not get_tree().paused:
		_resume_grapple = false


func _accepts(event: InputEvent) -> bool:
	if event.device in _removed or (_device >= 0 and _device != event.device):
		return false
	if event is InputEventJoypadButton:
		return event.button_index in BUTTONS or event.button_index in DIRECTIONS
	if event is InputEventJoypadMotion:
		return event.axis >= JOY_AXIS_LEFT_X and event.axis <= JOY_AXIS_TRIGGER_RIGHT
	return false


func _input(event: InputEvent):
	if not _hud or not _focused:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		if not event is InputEventMouseMotion and not event.pressed and get_tree().paused:
			_run.release_binding(ArenaKeys.physical(event))
		if _device >= 0 and not event is InputEventMouseMotion:
			_sync()
		if (
			event.is_pressed()
			or (event is InputEventMouseMotion and (
				_page == _hud.Page.MOVEMENT or event.screen_relative.length() > 2.))
		):
			using_pad = false
			_nav_source = -1
			if _page == _hud.Page.MOVEMENT and _left.length() > MOVE_DEADZONE:
				_block_left = true
		return
	if not _accepts(event):
		return
	if _device < 0:
		_device = event.device
	get_viewport().set_input_as_handled()
	_sync()
	if event is InputEventJoypadButton:
		_button(event.button_index, event.pressed)
	else:
		_axis(event.axis, event.axis_value)


func _axis(axis: JoyAxis, value: float):
	match axis:
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			_left[axis - JOY_AXIS_LEFT_X] = value
			if _left.length() <= MOVE_DEADZONE:
				_block_left = false
			if _block_left:
				return
			var stick := _stick(_left, MOVE_DEADZONE)
			if _playing:
				if move.z <= Grip.LEDGE_TILT and stick.y > Grip.LEDGE_TILT:
					_run._drop_requested = true
				move = Vector3(stick.x, .0, stick.y)
				using_pad = using_pad or move != Vector3.ZERO
				if _chords.has(JOY_BUTTON_RIGHT_SHOULDER):
					if stick.length()<.25:
						_cast_ready = true
					elif _cast_ready and stick.length()>.67:
						_run.pad_cast(move)
						_cast_ready = false
			elif _page != _hud.Page.PLAY:
				var vertical := absf(_left.y) >= absf(_left.x)
				if _nav_source == NAV_STICK:
					vertical = _nav_key in [KEY_UP, KEY_DOWN]
				var dir := _left.y if vertical else _left.x
				if absf(dir) >= .59:
					using_pad = true
					if vertical:
						_navigate(NAV_STICK, KEY_UP if dir < .0 else KEY_DOWN)
					else:
						_navigate(NAV_STICK, KEY_LEFT if dir < .0 else KEY_RIGHT)
				elif absf(dir) <= .33 and _nav_source == NAV_STICK:
					_nav_source = -1
					_block_left = _left.length() > .33
		JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
			_right[axis - JOY_AXIS_RIGHT_X] = value
			if _right.length() <= LOOK_DEADZONE:
				_block_right = false
			elif _playing and not _block_right:
				using_pad = true
		JOY_AXIS_TRIGGER_RIGHT:
			_rt = value
			if value <= TRIGGER_OFF:
				_block_rt = false
				_button(ArenaKeys.RT,false)
			elif value >= TRIGGER_ON and not _block_rt:
				_button(ArenaKeys.RT,true)
		JOY_AXIS_TRIGGER_LEFT:
			_lt = value
			if value <= TRIGGER_OFF:
				_block_lt = false
				_button(ArenaKeys.LT,false)
			elif value >= TRIGGER_ON and not _block_lt:
				_button(ArenaKeys.LT,true)


func _button(button: int, down: bool):
	if _buttons.has(button) == down:
		return
	if down:
		_buttons[button] = true
		using_pad = true
	else:
		_buttons.erase(button)
		if _nav_source == button:
			_nav_source = -1
		if not _playing and button==JOY_BUTTON_RIGHT_SHOULDER and _chords.erase(button):
			_run.command("quick_cast",false,true)
			return
	if down and _hud._binding!="":
		_hud.bind_button(button)
		return
	if down and button == JOY_BUTTON_START:
		_menu_key(KEY_ENTER if _page == _hud.Page.TITLE else KEY_ESCAPE)
		return
	var action: Variant = _run.bindings.pad.find_key(button)
	if _page != _hud.Page.PLAY:
		if not down:
			match action:
				"dive": dive_held = false
				"brake": brake_held = false
				"jump": jump_held = false
				"grapple": _resume_grapple = false
		elif button in DIRECTIONS:
			_navigate(button, DIRECTIONS[button])
		elif button == JOY_BUTTON_A:
			_menu_key(KEY_ENTER)
		elif button == JOY_BUTTON_B:
			_menu_key(KEY_ESCAPE)
		return
	if button == JOY_BUTTON_BACK:
		_modifier = down and _playing
		if not down:
			_resetting = false
			reset_fraction = .0
		scores = down
		score_age = .0
		return
	if not _playing:
		return
	if down and _modifier and button in CHORDS:
		_chords[button] = CHORDS[button]
		scores = false
	if button in _chords:
		action = _chords[button]
		if not down:
			_chords.erase(button)
	match action:
		"jump":
			if down and not _run._pressed.has(KEY_SPACE):
				_run.note_jump()
				_jump = true
			jump_held = down
		"brake": brake_held = down
		"dive": dive_held = down
		"sprint":
			sprint_held = down
			if down:
				_run.note_dash()
				_dash = true
		"free_look":
			_run.command(action,down,true)
			if not down and _look_age>=.0 and _look_age<.21:
				_center = true
			_look_age = .0 if down else -1.
		"grapple":
			if not down and swing:
				swing = false
				_run.note_hook_release()
			else:
				swing = down
		"quick_cast":
			_run.command(action,down,true)
			if down:
				_run.pad_cast(move)
				_cast_ready = move.length()<.25
		"reel_in": _shorten = down
		"reel_out": _lengthen = down
		"recall":
			_resetting = down
			reset_fraction = .0
		_:
			if action!=null:
				_run.command(action,down,true)
	wind = float(_lengthen) - float(_shorten)


func _navigate(source: int, key: Key):
	if _nav_source == source and _nav_key == key:
		return
	_nav_source = source
	_nav_key = key
	_repeat = .39
	_menu_key(key)


func _menu_key(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_hud._input(event)
	_sync()


static func _stick(raw: Vector2, deadzone: float) -> Vector2:
	var strength := clampf((raw.length() - deadzone) / (1. - deadzone), .0, 1.)
	return raw.normalized() * strength


func look_delta(dt: float) -> Vector2:
	if _device < 0 or not _focused or not _playing or _block_right or _right.length() <= LOOK_DEADZONE:
		return Vector2.ZERO
	var look := _stick(_right, LOOK_DEADZONE)
	return look * pow(look.length(), .66) * TURN_RATE * dt * _run.slowdown() / RADIANS_PER_PIXEL


func _physics_process(dt: float):
	if _device < 0 or not _focused:
		return
	_sync()
	if scores:
		score_age += dt
	if not _playing:
		if _hud._binding!="":
			_nav_source = -1
		if _nav_source != -1:
			_repeat -= dt
			if _repeat <= .0:
				_repeat = .12
				_menu_key(_nav_key)
		return
	if _look_age>=.0:
		_look_age += dt
		if _right.length()>LOOK_DEADZONE:
			_look_age = maxf(_look_age,.21)
	if _resetting:
		reset_fraction = minf(1., reset_fraction + dt / RESET_SECONDS)
		if reset_fraction >= .99999:
			_resetting = false
			_run._reset = true
	if _jump:
		_run._jump = true
		_jump = false
	if _dash:
		_run._dash_requested = true
		_dash = false
	if _center:
		_camera.recenter()
		_center = false
	else:
		_camera._look += look_delta(dt)
