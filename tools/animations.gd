extends "../tests/motion_lab.gd"

const CLIPS := {
	"idle":"Idle", "walk":"Walk", "single":"Standing jump", "jump":"Double jump", "fall":"Fall",
	"grapple":"Running swing", "held":"Held swing", "swing":"Recast",
	"dash":"Dash", "trunk":"Tree climb", "mantle":"Mantle",
	"stride":"Running jump", "crash":"Tree impact", "kickoff":"Wall jump", "shimmy":"Hang and shimmy",
	"bend":"Curved ledge",
	"stepoff":"Walk off the edge", "flyout":"Fast release", "apex":"Apex release",
}
const EXTRA := {"idle":120, "walk":82, "flyout":268}
const CUES := {
	"stride":["Apex",36],
	"crash":["Impact",17], "kickoff":["Push off",46], "shimmy":["Reverse",74],
	"bend":["Pause",68], "stepoff":["Step off",48],
	"grapple":["Release",RELEASES.grapple], "flyout":["Release",RELEASES.flyout], "apex":["Release",RELEASES.apex],
}
const SPEEDS := [.1,.25,.5,1.]

class Stage extends Control:
	signal shortcut_pressed(key: Key)

	func _input(event: InputEvent):
		if not event is InputEventKey or not event.pressed or event.get_modifiers_mask()!=0:
			return
		if event.keycode in [KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_F]:
			get_viewport().set_input_as_handled()
			if not event.echo or event.keycode in [KEY_LEFT,KEY_RIGHT]:
				shortcut_pressed.emit(event.keycode)


class Frame:
	var body: Transform3D
	var pose: Transform3D
	var bones: Array[Transform3D] = []
	var expression := PackedFloat32Array()
	var anchor := Vector3.INF
	var length: float
	var grasp: Vector3
	var assist: float
	var elapsed: float
	var windup: float
	var lift: bool

	func _init(rig: Canopy.Explorer, line: Canopy.Tether):
		body = rig.actor.transform
		pose = rig.transform
		for i in rig.skeleton.get_bone_count():
			bones.append(rig.skeleton.get_bone_pose(i))
		for i in rig._face.get_blend_shape_count():
			expression.append(rig._face.get_blend_shape_value(i))
		if line.actor.hooked:
			anchor = line.actor.swing_pivot
			length = line.actor.rope_length
			grasp = rig._grasp
			assist = rig._assist
			elapsed = line._time
			windup = line._windup
			lift = line.actor.in_window()

	func apply(rig: Canopy.Explorer, line: Canopy.Tether):
		rig.actor.transform = body
		rig.transform = pose
		for i in bones.size():
			rig.skeleton.set_bone_pose(i,bones[i])
		for i in expression.size():
			rig._face.set_blend_shape_value(i,expression[i])
		line.actor.hooked = anchor.is_finite()
		line.visible = line.actor.hooked
		if line.visible:
			line.actor.swing_pivot = anchor
			line.actor.rope_length = length
			rig._grasp = grasp
			rig._assist = assist
			line._time = elapsed
			line._windup = windup
			line.rope.show()
			line.spark.visible = elapsed < line.SHOT+.18
			line._process(0.)
			line.rope.set_instance_shader_parameter("lift",float(lift))


var rig: Canopy.Explorer
var clips := {}
var poses := {}
var profiles := {}
var studio := Environment.new()
var lamps := Node3D.new()
var clip_menu := OptionButton.new()
var play := Button.new()
var cue := Button.new()
var loop := CheckBox.new()
var timeline := HSlider.new()
var counter := Label.new()
var playing := false
var cursor := 0.
var speed := 1.
var yaw := .0
var pitch := .0
var distance := 4.
var pan := Vector3.ZERO


func _run():
	seed(47)
	physics_interpolation = false
	world = Canopy.new()
	world.headless = true
	root.add_child(world)
	root.title = "Canopy Adventure  ·  Animations"
	world.hide()
	world.hud.hide()
	var shield := InputShield.new()
	root.add_child(shield)
	pad = Playback.new(root,world)
	hero = world.session.player
	var status := Label.new()
	root.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Engine.physics_ticks_per_second = 600
	Engine.time_scale = 10.
	Engine.max_physics_steps_per_frame = 32
	await physics_frame
	for key in CLIPS:
		drill = key
		status.text = "Recording  ·  "+CLIPS[key]
		await _start()
		profiles[key] = offset
		var frames: Array[Frame] = []
		for f in EXTRA.get(key,LENGTH.get(key)):
			tick = f
			match drill:
				"idle": pass
				"walk":
					if f==EXTRA.walk-1:
						_axis(JOY_AXIS_LEFT_X,.0)
					elif world.controller.move==Vector3.ZERO:
						_axis(JOY_AXIS_LEFT_X,.0)
						_axis(JOY_AXIS_LEFT_X,.41)
				_: _drive()
			await physics_frame
			frames.append(Frame.new(world.rigs[0],world.lines[0]))
			if drill=="single" and absf(hero.velocity.y)<.01 and not hero.grounded:
				poses["Jumping"] = [key,f]
			if drill=="fall" and hero.velocity.y< -14. and world.rigs[0]._floor_time==INF:
				poses["Falling"] = [key,f]
			if drill=="grapple" and hero.rope_acceleration>0. and "Grappling" not in poses:
				poses["Grappling"] = [key,f]
		clips[key] = frames
	Engine.time_scale = 1.
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	status.queue_free()
	shield.queue_free()
	_setup_view()
	_controls()
	_select("idle")
	_snap(0.,.12)
	process_frame.connect(_advance)
	print("Animation viewer ready  ",clips.keys(),"  ",poses)


func _setup_view():
	for node in [world,world.hud,world.controller]:
		node.process_mode = Node.PROCESS_MODE_DISABLED
	world.trace.hide()
	world.impacts.hide()
	rig = world.rigs[0]
	for i in world.rigs.size():
		var model := world.rigs[i]
		model.actor.show()
		model.visible = i==0
		world.lines[i].hide()
		for mesh in model.skeleton.get_children():
			mesh.set_instance_shader_parameter("occlusion",0.)
			mesh.set_instance_shader_parameter("protection",0.)
			mesh.set_instance_shader_parameter("marked",0.)
	for shadow in world.lines[0].shadows:
		shadow.hide()
	world.lines[0].obscure(0.)
	world.show()
	lens = Camera3D.new()
	root.add_child(lens)
	lens.fov = 40.
	lens.make_current()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color("54616a")
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color("dae6ff")
	studio.ambient_light_energy = .55
	root.add_child(lamps)
	for angle: Vector3 in [Vector3(-38,38,0),Vector3(-24,-140,0)]:
		var light := DirectionalLight3D.new()
		lamps.add_child(light)
		light.rotation_degrees = angle
		light.light_color = Color("ffe5c8")
		light.light_energy = 1.6
	_arena(false)


func _character(index: int):
	rig.hide()
	var models := Canopy.Explorer.MODELS.keys()
	if index<models.size():
		rig = world.rigs[0]
		rig.set_species(models[index])
	else:
		rig = world.rigs[index-models.size()+1]
	rig.show()
	world.lines[0].rig = rig
	world.lines[0].actor = rig.actor
	_draw_frame()


func _arena(on: bool):
	world.arena.visible = on
	lamps.visible = not on
	lens.environment = null if on else studio


func _snap(angle: float, elevation: float):
	yaw = rig.actor.rotation.y+angle
	pitch = elevation
	_fit()


func _side():
	if drill in ["single","fall","stepoff","crash","kickoff","shimmy","bend","flyout","apex"]:
		var angles := Basis.looking_at(profiles[drill]).get_euler()
		yaw = angles.y
		pitch = angles.x
		_fit()
	else:
		_snap(-PI/2 if drill in ["grapple","held","stride"] else PI/2,0.)


func _fit():
	pan = Vector3.ZERO
	distance = 4.
	_camera()


func _camera():
	var target := rig.actor.position+Vector3.UP+pan
	lens.rotation = Vector3(pitch,yaw,0.)
	lens.position = target-lens.basis.z*distance
	lens.rotate_object_local(Vector3.UP,PI)
	lamps.rotation.y = yaw+PI


func _zoom(point: Vector2, scale: float):
	var next := clampf(distance*scale,.35,65.)
	var center := lens.position-lens.basis.z*distance
	pan += (lens.project_position(point,distance)-center)*(1.-next/distance)
	distance = next


func _orbit(event: InputEvent):
	if event is InputEventPanGesture:
		_zoom(event.position,exp(event.delta.y*.004))
	elif event is InputEventMagnifyGesture and event.factor>0.:
		_zoom(event.position,1./event.factor)
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and not event.shift_pressed:
			yaw -= event.relative.x*.009
			pitch = clampf(pitch+event.relative.y*.009,-PI/2,PI/2)
		elif event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			pan += (lens.basis.y*event.relative.y-lens.basis.x*event.relative.x)*distance*.001
		else:
			return
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _zoom(event.position,pow(.89,event.factor))
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(event.position,pow(.89,-event.factor))
			MOUSE_BUTTON_LEFT:
				if event.double_click: _fit()
	_camera()


func _shortcut(key: Key):
	match key:
		KEY_SPACE: _toggle_play()
		KEY_LEFT: _seek(int(cursor)-1)
		KEY_RIGHT: _seek(int(cursor)+1)
		KEY_F: _fit()


func _toggle_play():
	if not playing and cursor>=timeline.max_value: _seek(0)
	_play(not playing)


func _select(key: String, frame := 0, autoplay := true):
	drill = key
	clip_menu.select(CLIPS.keys().find(key))
	cue.visible = key in CUES
	if cue.visible:
		cue.text = CUES[key][0]
	timeline.max_value = clips[key].size()-1
	_seek(frame)
	_play(autoplay)


func _seek(frame: int):
	_play(false)
	cursor = clampi(frame,0,int(timeline.max_value))
	_draw_frame()


func _draw_frame():
	var frame := int(cursor)
	timeline.set_value_no_signal(frame)
	counter.text = "%03d / %03d"%[frame+1,int(timeline.max_value)+1]
	clips[drill][frame].apply(rig,world.lines[0])
	_camera()


func _play(on: bool):
	playing = on
	play.text = "Pause" if on else "Play"


func _advance():
	if not playing: return
	cursor += root.get_process_delta_time()*60.*speed
	if cursor>=timeline.max_value+1:
		if not loop.button_pressed:
			_seek(int(timeline.max_value))
			return
		cursor = fmod(cursor,timeline.max_value+1)
	_draw_frame()


func _button(row: HBoxContainer, title: String, action: Callable):
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	row.add_child(button)


func _bar(bottom: bool) -> HBoxContainer:
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	var row := HBoxContainer.new()
	panel.add_child(row)
	row.add_theme_constant_override("separation",10)
	row.custom_minimum_size.y = 48
	return row


func _controls():
	var canvas := Stage.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.gui_input.connect(_orbit)
	canvas.shortcut_pressed.connect(_shortcut)
	var top := _bar(false)
	clip_menu.tooltip_text = "Play a movement sequence"
	var cast := OptionButton.new()
	for animal in Canopy.Explorer.MODELS:
		cast.add_item(animal.capitalize())
	for i in range(1,world.rigs.size()):
		cast.add_item(Canopy.Interface.TEAM[i])
	cast.item_selected.connect(_character)
	top.add_child(cast)
	for key in CLIPS:
		clip_menu.add_item(CLIPS[key])
	clip_menu.item_selected.connect(func(i): _select(CLIPS.keys()[i]))
	top.add_child(clip_menu)
	_button(top,"Standing",_select.bind("idle",0,false))
	for title in poses:
		_button(top,title,_select.bind(poses[title][0],poses[title][1],false))
	var gap := Label.new()
	gap.text = "Drag to orbit  ·  Scroll or pinch to zoom"
	gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gap.clip_text = true
	gap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gap.add_theme_font_size_override("font_size",13)
	gap.modulate = Color("bbcbcd")
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	_button(top,"Front",_snap.bind(0.,0.))
	_button(top,"Side",_side)
	_button(top,"Back",_snap.bind(PI,0.))
	_button(top,"Top",_snap.bind(0.,PI/2))
	_button(top,"Fit",_fit)
	var arena := CheckBox.new()
	arena.text = "Arena"
	arena.toggled.connect(_arena)
	top.add_child(arena)
	var bottom := _bar(true)
	_button(bottom,"Restart",func(): _select(drill))
	cue.tooltip_text = "Pause at the action in this clip"
	cue.pressed.connect(func(): _seek(CUES[drill][1]))
	bottom.add_child(cue)
	_button(bottom,"−1",func(): _seek(int(cursor)-1))
	play.custom_minimum_size.x = 72
	play.tooltip_text = "Play or pause (Space)"
	play.pressed.connect(_toggle_play)
	bottom.add_child(play)
	_button(bottom,"+1",func(): _seek(int(cursor)+1))
	loop.text = "Loop"
	loop.button_pressed = true
	bottom.add_child(loop)
	var rate := OptionButton.new()
	for value in SPEEDS:
		rate.add_item(str(value)+"×")
	rate.select(SPEEDS.size()-1)
	rate.item_selected.connect(func(i): speed = SPEEDS[i])
	bottom.add_child(rate)
	timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timeline.value_changed.connect(_seek)
	bottom.add_child(timeline)
	bottom.add_child(counter)
