extends "res://scripts/field_hints.gd"

const Menu := preload("res://scripts/field_menu.gd")
const Hud := preload("res://scripts/field_hud.gd")

signal view_selected(index: int)
signal tuning_changed(key: String, delta: int)
signal ranger_size_changed(percent: int)
signal hover
var age := 0.
var fade := 1.
var _dragging := false
var _adjust_key := KEY_NONE
var _view_chord := false
var _sound := 0.
var _has_grappled := false
var _has_dashed := false
var _assists := 0
var _has_aimed := false
var _aim_age := 0.
var _fall_time := .0
var _learned_recovery := false
var _warm := true


func setup(run: Duel, preferences: Logbook, rig: Explorer, trace: SwingTrace):
	_hero = rig
	_trace = trace
	session = run
	book = preferences
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	session.scored.connect(_score)
	session.restored.connect(_restore)
	session.practice_reset.connect(change.bind(Page.PLAY))
	session.grappled.connect(_grappled)
	session.dashed.connect(func(i):
		if i==0: _has_dashed=true)
	change(Page.TITLE)


func change(to: Page):
	var from := page
	if from==Page.MOVEMENT:
		action.emit("save_tuning")
	page = to
	age = 0.
	_choice = -1
	_animal_hover = 0
	_animal_pressed = 0
	_dragging = false
	_adjust_key = KEY_NONE
	_binding = ""
	_view_held = false
	_selected = 0
	_boxes.clear()
	_show_scores = false
	match page:
		Page.TITLE: _items.assign(["play","canyon","violet","sunreach","guide","options","quit"])
		Page.PLAY:
			_items.clear()
			if from!=Page.PAUSE or not session.started:
				_notice = ""
				_notice_time = 0.
				_award = .0
				_flash = .0
				_jump_visible = .0
				_jump_flash = .0
				_jump_ready = true
				_score_ink = 1.
				_has_grappled = false
				_has_dashed = false
				_assists = 0
				_has_aimed = false
				_aim_age = .0
				_aim_hint = .0
				_fall_time = .0
				_recover_time = .0
				_learned_recovery = false
				_return_pad = -1
				_grapple_hint = 1.
				_dash_hint = 1.
				_quick_casts = 0
				_learned_switch = false
				_ko_feed.clear()
		Page.PAUSE: _items.assign(["resume","retry","guide","options","home","quit"])
		Page.GUIDE: _items.assign(["back"])
		Page.OPTIONS:
			_items.assign(["goal","difficulty","assist","movement","camera","swing_view","sensitivity","bindings","sound","music","fullscreen","quality","back"])
			if session._grove.practice:
				_items.erase("goal")
				_items.erase("difficulty")
			if session._grove.solo or _caller==Page.TITLE:
				_items.insert(_items.find("sensitivity")+1,"ranger_size")
			if from==Page.MOVEMENT:
				_selected = _items.find("movement")
			elif from==Page.BINDINGS:
				_selected = _items.find("bindings")
		Page.MOVEMENT:
			_items.assign(Tuning.KNOBS.keys()+["back","reset"])
		Page.BINDINGS:
			_items.assign(Menu.ARSENAL.keys()+Menu.MOVEMENT.keys()+["back","reset"])
		Page.FINISH: _items.assign(["retry","home"])
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()


func _score(w: int, v: int, _at: Vector3):
	if v==0:
		_view_held = false
	if v!=0 or not session.recalled:
		_ko_feed.push_front([w,v,3.0])
	if _ko_feed.size()>3:
		_ko_feed.pop_back()
	if w==0:
		_notice = "KNOCKOUT    +1" if session.chains[0]<2 else "%d KO STREAK"%session.chains[0]
		_notice_time = 1.28
		_color = EMBER
		_award = .41
	elif v==0:
		_flash = .24
	elif session.assists[0]>_assists:
		_notice = "ASSIST    +1"
		_notice_time = 1.28
		_color = MINT
	_assists = session.assists[0]


func _restore(index: int):
	if index==0:
		fade = .72
		_fall_time = .0
		_recover_time = .0


func _grappled(_at: Vector3):
	_has_grappled = true
	if session.quick_hook:
		_quick_casts += 1
		if _quick_casts>1:
			_learned_switch = true


func _recovery(dt: float):
	var p := session.player as Duel.Climber
	if p.dead or session.state!=Duel.ACTIVE or p.grip.mode!=Grip.FREE or (session._grove.solo and (p.hooked or p.grounded)):
		_recover_time = .0
		_fall_time = .0
		_return_pad = -1
		return
	if session.low_grip>0.:
		if p.grounded and not p.hooked:
			_return_pad = session.nearest_pad
		_recover_time = minf(.7,_recover_time+dt)
		return
	if _recover_time>.0:
		_recover_time += dt
		var level := maxf(.0,session._grove.spawn_points[session.nearest_pad].y)
		if p.grounded and (_return_pad<0 or p.position.y>=level-.86):
			_learned_recovery = true
			_recover_time = .0
			_return_pad = -1
		return
	if _learned_recovery:
		return
	var falling := not p.hooked and not p.grounded and p.velocity.y< -3.
	_fall_time = _fall_time+dt if falling and p.position.y< -1. else .0
	if _fall_time>.07:
		_recover_time = dt


func _process(dt: float):
	elapsed += dt
	age += dt
	_sound = maxf(.0,_sound-dt)
	if not _warm:
		fade = move_toward(fade,0.,dt*3.6)
	if page==Page.PLAY:
		if not session.quick_hook:
			_quick_casts = 0
		_recovery(dt)
		var hero := session.player as Duel.Climber
		var airborne := not hero.grounded and hero.grip.mode==Grip.FREE and not hero.dead
		_jump_visible = move_toward(_jump_visible,float(airborne and session.started),dt*9.)
		_jump_flash = maxf(.0,_jump_flash-dt)
		if not _jump_ready and hero._air_jump and hero.hooked:
			_jump_flash = .36
		_jump_ready = hero._air_jump
		_score_ink = .0 if session._grove.practice else minf(Hud.score_clearance(self),_score_ink+dt*3.8)
		_notice_time = maxf(0.,_notice_time-dt)
		_award = maxf(.0,_award-dt)
		_flash = maxf(.0,_flash-dt)
		if _has_grappled or session.elapsed>5.:
			_grapple_hint = maxf(.0,_grapple_hint-dt*3.2)
		if _has_dashed or session.elapsed>5. or _learned_switch:
			_dash_hint = maxf(.0,_dash_hint-dt*3.2)
		if hero.kit.aiming:
			_has_aimed = true
		if _has_grappled and not session.player.hooked and _notice_time<=0. and not session.player.dead:
			_aim_age += dt
		var teach := (not _learned_switch and not _has_aimed and not session.player.hooked and
				_aim_age>.0 and _aim_age<2.4)
		_aim_hint = move_toward(_aim_hint,1. if teach else .0,dt*5.)
		for row in _ko_feed:
			row[2] -= dt
		while not _ko_feed.is_empty() and _ko_feed[-1][2]<0:
			_ko_feed.pop_back()
	queue_redraw()


func _view_key(event: InputEventKey) -> bool:
	var code := event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_C:
		if event.pressed:
			_view_chord = false
		elif _view_held and not _view_chord:
			recenter.emit()
		_view_held = event.pressed
		return true
	if _view_held and event.pressed and code in [KEY_1,KEY_2,KEY_3]:
		_view_chord = true
		view_selected.emit(code-KEY_1)
		return true
	return false


func bind_button(button: int):
	if button in [JOY_BUTTON_START,JOY_BUTTON_BACK]:
		_binding = ""
	elif book.bindings.assign_pad(_binding,button):
		_binding = ""
		action.emit("bindings")
	else:
		_key_error = true
	queue_redraw()


func _input(event: InputEvent):
	if not session:
		return
	if _binding!="":
		if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
			if event is InputEventKey and event.keycode==KEY_ESCAPE:
				_binding = ""
			elif book.bindings.assign(_binding,ArenaKeys.physical(event)):
				_binding = ""
				action.emit("bindings")
			else:
				_key_error = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if not event.pressed and event.keycode==_adjust_key:
			_adjust_key = KEY_NONE
		if page==Page.MOVEMENT and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			if event.echo and event.keycode!=_adjust_key:
				return
			var delta := -1 if event.keycode in [KEY_LEFT,KEY_A] else 1
			var key := _items[_selected]
			if key in Tuning.KNOBS:
				_adjust_key = event.keycode
				var value: Variant = book.tuning.get(key)
				if not value is bool or value!=(delta>0):
					tuning_changed.emit(key,delta)
			elif not event.echo:
				_point(_items.find("back" if delta<0 else "reset"))
			get_viewport().set_input_as_handled()
			return
		if page==Page.OPTIONS and _items[_selected]=="ranger_size" and event.pressed and (
				event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]):
			var delta := -1 if event.keycode in [KEY_LEFT,KEY_A] else 1
			_adjust_slider("ranger_size",delta)
			get_viewport().set_input_as_handled()
			return
		if event.echo:
			return
		if page==Page.BINDINGS and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			var left: bool = event.keycode in [KEY_LEFT,KEY_A]
			var row := _selected if _selected<Menu.ARSENAL.size() else _selected-Menu.ARSENAL.size()
			if _items[_selected] in ["back","reset"]:
				_point(_items.find("back" if left else "reset"))
			else:
				_point(mini(row,Menu.ARSENAL.size()-1) if left else Menu.ARSENAL.size()+row)
			get_viewport().set_input_as_handled()
			return
		if page==Page.PLAY and session.state==Duel.ACTIVE and not session.player.dead and _view_key(event):
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_TAB and page==Page.PLAY:
			_show_scores = event.pressed
			get_viewport().set_input_as_handled()
			return
		if not event.pressed:
			return
		if page==Page.TITLE and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			action.emit("previous_animal" if event.keycode in [KEY_LEFT,KEY_A] else "next_animal")
			get_viewport().set_input_as_handled()
			return
		match event.keycode:
			KEY_ESCAPE:
				if page==Page.PLAY:
					action.emit("pause")
				elif page==Page.PAUSE:
					action.emit("resume")
				elif page==Page.TITLE:
					_point(_items.size()-1)
				elif page==Page.FINISH:
					action.emit("home")
				else:
					_back()
			KEY_M:
				action.emit("sound")
				_sound = 1.14
			KEY_F11:
				action.emit("fullscreen")
			KEY_UP, KEY_W, KEY_LEFT:
				if _items.is_empty():
					return
				_point(posmod(_selected-1,_items.size()))
			KEY_DOWN, KEY_S, KEY_RIGHT, KEY_TAB:
				if _items.is_empty():
					return
				_point(posmod(_selected+1,_items.size()))
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if _items.is_empty():
					return
				_choose(_selected)
			_:
				return
		get_viewport().set_input_as_handled()
	elif page!=Page.PLAY:
		if event is InputEventMouseMotion:
			if _dragging and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
				_slide(event.position.x)
				return
			_dragging = false
			var hovered := _hit(event.position)
			_animal_hover = Menu.animal_hit(self,event.position)
			if hovered>=0:
				_point(hovered)
			var clickable := hovered>=0 or _animal_hover!=0
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if clickable else Input.CURSOR_ARROW)
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var index := _hit(event.position)
			var animal := Menu.animal_hit(self,event.position)
			var x: float = event.position.x-size.x*.5
			var key := _items[index] if index>=0 else ""
			var slider := key=="ranger_size" or (page==Page.MOVEMENT and key in Tuning.KNOBS
					and not book.tuning.get(key) is bool)
			if event.pressed:
				_animal_pressed = animal
				_choice = index
				if index>=0:
					_point(index)
				_dragging = slider and x>SLIDER_START-10. and x<SLIDER_END+10.
				if _dragging:
					_slide(event.position.x)
			else:
				if animal!=0 and animal==_animal_pressed:
					action.emit("previous_animal" if animal<0 else "next_animal")
				elif _dragging:
					_slide(event.position.x)
				elif index>=0 and index==_choice:
					if not slider:
						_choose(_choice)
					elif absf(x-(SLIDER_START-STEP_GAP))<=17.:
						_adjust_slider(_items[index],-1)
					elif absf(x-(SLIDER_END+STEP_GAP))<=17.:
						_adjust_slider(_items[index],1)
				_dragging = false
				_choice = -1
				_animal_pressed = 0
			get_viewport().set_input_as_handled()


func _adjust_slider(key: String, delta: int):
	if key=="ranger_size":
		var value := clampi(book.ranger_size+delta*Logbook.RANGER_SIZE_STEP,
				Logbook.MIN_RANGER_SIZE,Logbook.MAX_RANGER_SIZE)
		if value!=book.ranger_size:
			ranger_size_changed.emit(value)
	else:
		tuning_changed.emit(key,delta)


func _slide(x: float):
	var key := _items[_choice]
	var fraction := clampf(inverse_lerp(SLIDER_START,SLIDER_END,x-size.x*.5),.0,1.)
	if key=="ranger_size":
		var target := roundi(lerpf(Logbook.MIN_RANGER_SIZE,Logbook.MAX_RANGER_SIZE,fraction))
		if target!=book.ranger_size:
			ranger_size_changed.emit(target)
		return
	var spec: Array = Tuning.KNOBS[key]
	var target := lerpf(spec[Tuning.LOW],spec[Tuning.HIGH],fraction)
	var steps := roundi((target-book.tuning.get(key))/spec[Tuning.STEP])
	if steps!=0:
		tuning_changed.emit(key,steps)


func _hit(point: Vector2) -> int:
	for i in _boxes.size():
		if _boxes[i].has_point(point):
			return i
	return -1


func _point(i: int):
	if i!=_selected:
		_adjust_key = KEY_NONE
		hover.emit()
		_selected = i


func _back():
	change(Page.OPTIONS if page in [Page.MOVEMENT,Page.BINDINGS] else _caller)


func _choose(i: int):
	if i<0 or i>=_items.size() or (page==Page.FINISH and age<.45):
		return
	var dest := _items[i]
	if dest=="guide" or dest=="options":
		_caller = page
		change(Page.GUIDE if dest=="guide" else Page.OPTIONS)
	elif dest=="movement":
		change(Page.MOVEMENT)
	elif dest=="bindings":
		change(Page.BINDINGS)
	elif dest=="swing_view":
		view_selected.emit((book.swing_view+1)%Chase.VIEW_NAMES.size())
	elif dest=="back":
		_back()
	elif dest=="ranger_size":
		return
	elif page==Page.BINDINGS:
		if dest=="reset":
			book.bindings.reset()
			action.emit("bindings")
		else:
			_binding = dest
			_key_error = false
	elif page==Page.MOVEMENT:
		tuning_changed.emit(dest,0 if dest=="reset" else 1)
	else:
		action.emit(dest)


func _draw():
	if not session:
		return
	_boxes.clear()
	if _warm:
		_warm = false
		Hud.draw(self)
		Hud.reticle(self,size*.5)
		_text("0123456789",Vector2(14,80),48,IVORY,false,true)
		_grip_marker(Vector2(72,72),14.)
		_ranking(Vector2(16,160))
		_text("0123456789",Vector2(14,80),25)
		_text("Victory "+" ".join(TEAM)+" wins",Vector2(14,80),48,IVORY,false,false,HEADLINE)
		_text("REMATCH MAIN MENU",Vector2(14,80),23,IVORY,false,false,HEADLINE)
	match page:
		Page.TITLE: Menu.title(self)
		Page.PLAY: Hud.draw(self)
		Page.PAUSE: Menu.pause(self)
		Page.OPTIONS: Menu.settings(self)
		Page.MOVEMENT: Menu.movement(self)
		Page.BINDINGS: Menu.bindings(self)
		Page.GUIDE: Menu.guide(self)
		Page.FINISH: Menu.result(self)
	if _sound>0.:
		var toast := size*.5+Vector2.UP*230 if page==Page.PLAY else Vector2(size.x-90.,44.)
		_text("SOUND OFF" if book.muted else "SOUND ON",toast,19,IVORY,true,true)
	var curtain := maxf(fade,.96*session.finish_blend(.226)) if page==Page.PLAY else fade
	if curtain>.0:
		draw_rect(Rect2(Vector2.ZERO,size), Color(.013,.023,.026,curtain))
