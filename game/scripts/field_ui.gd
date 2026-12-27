extends Control
## All input devices share the same menu actions and window-space hit boxes.

signal action(id: String)
signal recenter
signal view_selected(index: int)
signal tuning_changed(key: String, delta: int)
signal hover
const Canyon := preload("res://scripts/canyon.gd")
const Chase := preload("res://scripts/chase.gd")
const SwingTrace := preload("res://scripts/swing_trace.gd")
const Duel := preload("res://scripts/duel.gd")
const ArenaKeys := Duel.ArenaKeys
const Grip := Duel.Climber.SurfaceGrip.Mode
const Explorer := preload("res://scripts/explorer.gd")
const Display := preload("res://scripts/display.gd")
const Logbook := preload("res://scripts/logbook.gd")
const Tuning := preload("res://scripts/flight_settings.gd")
const HEADLINE := preload("res://assets/fonts/LilitaOne-Regular.ttf")
const DISPLAY := preload("res://assets/fonts/BarlowCondensed-Semibold.ttf")
const TYPE := preload("res://assets/fonts/Barlow-Medium.ttf")
const IVORY := Color("fff8e7")
const CORAL := Color("c74a36")
const OXBLOOD := Color("80372c")
const PALE := Color("d5e5d4")
const EMBER := Color("ffca73")
const MINT := Color("97ead4")
const DARK := Color("213e39")
const RED := Color("ff8868")
const INK := Color(.076,.126,.125,.90)
const DIFFICULTY := ["Novice","Regular","Veteran"]
const TEAM := ["You","Bram","Ash","Iris"]
const PICKER_HALF := Vector2(136,27)
const PLATE_HALF := 230.
const SLIDER_START := -57.
const SLIDER_END := 129.
const STEP_GAP := 27.

enum Page { TITLE, PLAY, PAUSE, GUIDE, OPTIONS, MOVEMENT, BINDINGS, FINISH }
var page := Page.TITLE
var session: Duel
var _hero: Explorer
var _trace: SwingTrace
var controller
var book: Logbook
var elapsed := 0.
var age := 0.
var fade := 1.
var _caller := Page.TITLE
var _items: Array[String] = []
var _boxes: Array[Rect2] = []
var _selected := 0
var _choice := -1
var _animal_hover := 0
var _animal_pressed := 0
var _dragging := false
var _adjust_key := KEY_NONE
var _binding := ""
var _key_error := false
var _view_held := false
var _view_chord := false
var _notice := ""
var _color := IVORY
var _notice_time := 0.
var _show_scores := false
var _sound := 0.
var _flash := .0
var _award := .0
var _jump_flash := .0
var _jump_visible := .0
var _jump_ready := true
var _score_ink := 1.
var _grapple_hint := 1.
var _dash_hint := 1.
var _quick_casts := 0
var _learned_switch := false
var _has_grappled := false
var _has_dashed := false
var _has_tracked := false
var _tracking_age := 0.
var _tracking_hint := 0.
var _fall_time := .0
var _recover_time := .0
var _learned_recovery := false
var _return_pad := -1
var _ko_feed := []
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
		Page.TITLE: _items.assign(["play","canyon","guide","options","quit"])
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
				_has_tracked = false
				_tracking_age = .0
				_tracking_hint = .0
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
			if from==Page.MOVEMENT:
				_selected = _items.find("movement")
			elif from==Page.BINDINGS:
				_selected = _items.find("bindings")
		Page.MOVEMENT:
			_items.assign(Tuning.KNOBS.keys()+["back","reset"])
		Page.BINDINGS:
			_items.assign(ArenaKeys.ACTIONS+["back","reset"])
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
		_notice = "KNOCKOUT    +1"
		_notice_time = 1.28
		_color = EMBER
		_award = .41
	elif v==0:
		_flash = .24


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
	if p.dead or session.state!=Duel.ACTIVE or p.grip.mode!=Grip.FREE:
		_recover_time = .0
		_fall_time = .0
		_return_pad = -1
		return
	# Keep the release cue on the starting deck even when the cast nears a higher one.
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
	# Passing below deck level during a swing should not trigger rescue hints.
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
		_score_ink = .0 if session._grove.practice else minf(_score_clearance(),_score_ink+dt*3.8)
		_notice_time = maxf(0.,_notice_time-dt)
		_award = maxf(.0,_award-dt)
		_flash = maxf(.0,_flash-dt)
		if _has_grappled or session.elapsed>5.:
			_grapple_hint = maxf(.0,_grapple_hint-dt*3.2)
		if _has_dashed or session.elapsed>5. or _learned_switch:
			_dash_hint = maxf(.0,_dash_hint-dt*3.2)
		if session.lock_index>0:
			_has_tracked = true
		if _has_grappled and not session.player.hooked and _notice_time<=0. and not session.player.dead:
			_tracking_age += dt
		var teach := (not _learned_switch and not _has_tracked and not session.player.hooked and
				_tracking_age>.0 and _tracking_age<2.4)
		_tracking_hint = move_toward(_tracking_hint,1. if teach else .0,dt*5.)
		for row in _ko_feed:
			row[2] -= dt
		while not _ko_feed.is_empty() and _ko_feed[-1][2]<0:
			_ko_feed.pop_back()
	queue_redraw()


# Delay recentering until C comes up. The player can hold C through
# several switches, even if one of the digits is bound to another action.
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


func _input(event: InputEvent):
	if not session:
		return
	if _binding!="":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE:
				_binding = ""
			elif book.bindings.assign(_binding,ArenaKeys.physical(event)):
				_binding = ""
				action.emit("bindings")
			else:
				_key_error = true
		elif event is InputEventMouseButton and event.pressed:
			_binding = ""
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if not event.pressed and event.keycode==_adjust_key:
			_adjust_key = KEY_NONE
		if page==Page.MOVEMENT and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			# Only repeat a change begun on this page and this row.
			if event.echo and event.keycode!=_adjust_key:
				return
			var delta := -1 if event.keycode in [KEY_LEFT,KEY_A] else 1
			var key := _items[_selected]
			if key in Tuning.KNOBS:
				_adjust_key = event.keycode
				var value: Variant = book.tuning.get(key)
				# A held direction sets a switch once, even on a repeating D-pad.
				if not value is bool or value!=(delta>0):
					tuning_changed.emit(key,delta)
			elif not event.echo:
				_point(_items.find("back" if delta<0 else "reset"))
			get_viewport().set_input_as_handled()
			return
		if event.echo:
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
			_animal_hover = _animal_hit(event.position)
			if hovered>=0:
				_point(hovered)
			var clickable := hovered>=0 or _animal_hover!=0
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if clickable else Input.CURSOR_ARROW)
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var index := _hit(event.position)
			var animal := _animal_hit(event.position)
			var x: float = event.position.x-size.x*.5
			var slider := (page==Page.MOVEMENT and index>=0 and _items[index] in Tuning.KNOBS
					and not book.tuning.get(_items[index]) is bool)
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
						tuning_changed.emit(_items[index],-1)
					elif absf(x-(SLIDER_END+STEP_GAP))<=17.:
						tuning_changed.emit(_items[index],1)
				_dragging = false
				_choice = -1
				_animal_pressed = 0
			get_viewport().set_input_as_handled()


func _slide(x: float):
	var key := _items[_choice]
	var spec: Array = Tuning.KNOBS[key]
	var fraction := clampf(inverse_lerp(SLIDER_START,SLIDER_END,x-size.x*.5),.0,1.)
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
		# Warm fonts, outlines, arcs and markers behind the opaque frame to avoid a hitch.
		_warm = false
		_hud()
		_reticle(size*.5)
		_text("0123456789",Vector2(14,80),48,IVORY,false,true)
		_grip_marker(Vector2(72,72),14.)
		# The results page needs its own glyph sizes. Prepare them before
		# the match so the winner's close-up starts on a smooth frame.
		_ranking(Vector2(16,160))
		_text("0123456789",Vector2(14,80),25)
		_text("Victory "+" ".join(TEAM)+" wins",Vector2(14,80),48,IVORY,false,false,HEADLINE)
		_text("REMATCH MAIN MENU",Vector2(14,80),23,IVORY,false,false,HEADLINE)
	match page:
		Page.TITLE: _title()
		Page.PLAY: _hud()
		Page.PAUSE: _pause()
		Page.OPTIONS: _settings()
		Page.MOVEMENT: _movement()
		Page.BINDINGS: _bindings()
		Page.GUIDE: _guide()
		Page.FINISH: _result()
	if _sound>0.:
		var toast := size*.5+Vector2.UP*230 if page==Page.PLAY else Vector2(size.x-90.,44.)
		_text("SOUND OFF" if book.muted else "SOUND ON",toast,19,IVORY,true,true)
	# Keep the pause menu legible during the camera change in the last 0.2 s.
	var curtain := maxf(fade,.96*session.finish_blend(.226)) if page==Page.PLAY else fade
	if curtain>.0:
		draw_rect(Rect2(Vector2.ZERO,size), Color(.013,.023,.026,curtain))


func _text(words: String, pos: Vector2, px: int, color := IVORY, center := false, shadow := false, font: Font = DISPLAY):
	if center:
		pos.x -= font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	pos = pos.round()
	if shadow:
		# Small captions cross bright sky and foliage at speed.
		draw_string_outline(font,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(INK,color.a*.95))
	draw_string(font,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func _gradient(rect: Rect2, left: Color, right: Color):
	draw_polygon(PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]),PackedColorArray([left,right,right,left]))


func _shade():
	draw_rect(Rect2(Vector2.ZERO,size),Color(DARK,.95))


func _edge():
	var c := Color(DARK,.95)
	_gradient(Rect2(0,0,size.x*.31,size.y),c,Color(c,.7))
	_gradient(Rect2(size.x*.31,0,size.x*.37,size.y),Color(c,.7),Color(c,0.))


func _diamond(p: Vector2,r: float,c: Color):
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.71,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.71]),c)


func _pill(box: Rect2, tint: Color):
	var r := box.size.y*.5
	var middle := box.grow_individual(-r,0,-r,0)
	draw_rect(middle,tint)
	for x in [middle.position.x,middle.end.x]:
		draw_circle(Vector2(x,middle.get_center().y),r,tint,true,-1.,true)


func _row(label: String, p: Vector2, width: float, value := "", px := 26, h := 49.):
	var i := _boxes.size()
	var selected := i==_selected
	var pressed := i==_choice
	var box := Rect2(p+Vector2(-23,-h*.5),Vector2(width+32,h-1))
	_boxes.append(box)
	var choice := page in [Page.TITLE,Page.PAUSE,Page.FINISH]
	if choice or selected:
		var face := box.grow(-4.)
		var drop := 1. if pressed else 4.
		face.position.y += 4. - drop
		_pill(Rect2(face.position+Vector2.DOWN*drop,face.size),OXBLOOD if selected else DARK)
		_pill(face,CORAL if selected else IVORY)
		if choice:
			_text(label,face.get_center()+Vector2(0,px*.29),px-3,IVORY if selected else DARK,true,false,HEADLINE)
			return
	_text(label,p+Vector2(0,px*.329),px,IVORY)
	if value:
		var span := TYPE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		_text(value,p+Vector2(width-span-25,7),20,IVORY,false,false,TYPE)
		if selected:
			_text("›",p+Vector2(width-13,7),22,IVORY)


func _wordmark(words: String, at: Vector2, px: int):
	var left := at-Vector2(HEADLINE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0)
	var depth := Vector2(2,6)
	draw_string_outline(HEADLINE,left+depth,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,8,OXBLOOD)
	draw_string_outline(HEADLINE,left,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,CORAL)
	draw_string(HEADLINE,left,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("ffedc6"))


func _animal_center() -> Vector2:
	# The title portrait occupies the right half when the window narrows.
	var offset := minf(size.y*.44,size.x*.25)
	var bottom := minf(size.y-68.,size.y*.5+size.x*.55)
	return Vector2(size.x*.5+offset,bottom).round()


func _animal_hit(point: Vector2) -> int:
	if page!=Page.TITLE:
		return 0
	var delta := point-_animal_center()
	if absf(delta.y)>PICKER_HALF.y or absf(delta.x)>PICKER_HALF.x or absf(delta.x)<78.:
		return 0
	return signi(roundi(delta.x))


func _animal_picker():
	var center := _animal_center()
	var plate := Rect2(center-Vector2(131,23),Vector2(262,46))
	_pill(Rect2(plate.position+Vector2.DOWN*4.,plate.size),DARK)
	_pill(plate,IVORY)
	_text(book.species.to_upper(),center+Vector2.DOWN*7,24,DARK,true,false,HEADLINE)
	for side: int in [-1,1]:
		var point := center+Vector2.RIGHT*108.*side
		var hot := side==_animal_hover
		draw_circle(point,19.,OXBLOOD if side==_animal_pressed else CORAL if hot else DARK,true,-1.,true)
		var tip := point+Vector2.RIGHT*4.*side
		var base := point-Vector2.RIGHT*3.*side
		draw_polyline(PackedVector2Array([base+Vector2.UP*8,tip,base+Vector2.DOWN*8]),IVORY,4.,true)


func _title():
	var center := Vector2(size.x*.25,size.y*.5)
	_wordmark("CANOPY",center+Vector2(0,-143),117)
	_wordmark("ADVENTURE",center+Vector2(0,-71),76)
	var labels := ["THREE OAKS  ·  ARENA","HIGH CANYON  ·  PRACTICE","HOW TO PLAY","SETTINGS","QUIT"]
	for i in labels.size():
		var p := center+Vector2(-139,-3+56*i)
		_row(labels[i],p,292,"",27,53.)
	_animal_picker()
	if book.knockouts:
		var record := "%d  KOs       %d  WINS       %d  BEST STREAK"%[book.knockouts,book.wins,book.best]
		_text(record,Vector2(center.x,size.y-53),18,IVORY,true,true)


func _pause():
	_edge()
	var start := Vector2(size.x*.099,size.y*.5)
	_text("Paused",start+Vector2(-5,-153),52,IVORY,false,false,HEADLINE)
	var retry := "RESET ROOM" if session._grove.practice else "RESTART ARENA"
	for i in 6:
		_row(["RESUME",retry,"HOW TO PLAY","SETTINGS","MAIN MENU","QUIT GAME"][i],start+Vector2(0,-87+i*48),322,"",24,48)


func _reset_action() -> String:
	return "reset the room" if session._grove.practice else "respawn"


func _guide():
	_shade()
	var c := size*.5
	_text("How to play",c+Vector2(0,-273),44,IVORY,true,false,HEADLINE)
	if session._grove.practice:
		_text("Chain the hanging blocks or run up a canyon wall.",c+Vector2(0,-222),22,IVORY,true,false,TYPE)
		_text("Hold forward to go over the rim. Ease off to hang on.",c+Vector2(0,-191),19,PALE,true,false,TYPE)
	else:
		_text("Reach %d m/s and hit a slower rival for a knockout."%Duel.LETHAL_SPEED,c+Vector2(0,-222),22,IVORY,true,false,TYPE)
		_text("You both bounce if speeds differ by %.1f m/s or less, or if either player has a shield."%Duel.TIE_SPEED,c+Vector2(0,-191),19,PALE,true,false,TYPE)
	var controls := [
		["HOLD LEFT MOUSE  /  F","Swing. Release to coast or press Space to jump."],
		["W A S D","Move or climb. S steers back, even on a rope."],
		["SPACE","Double jump. Grapple for another air jump."],
		["HOLD "+ArenaKeys.label(book.bindings.brake).to_upper(),"Brake a swing or glide without spending a jump."],
		["HOLD "+ArenaKeys.label(book.bindings.dive).to_upper(),"Dive on the way down. Release to fall freely."],
		["ON A LEDGE","W pulls up. S drops. Jump while shimmying."],
		["Q   /   E   /   WHEEL","Shorten or lengthen the rope. Reel in to climb."],
		["MOUSE    /    TAP C","Aim and steer a swing. C finds a grip or recenters."],
		["C  +  1   /   2   /   3","Switch between Steady, Banked and Look ahead."],
		["HOLD "+ArenaKeys.label(book.bindings.free_look).to_upper(),"Look around without turning or steering."],
		["SHIFT    /    HOLD RMB","Dash. Hold right mouse to track a rival."],
		["TAB    /    R","Check the standings. Press R to %s."%_reset_action()],
		["ESC    /    M    /    F11","Pause, mute sound or toggle fullscreen."],
	]
	if _using_pad():
		if session._grove.practice:
			_text("Aim a little higher. On each rise, release RT and squeeze it again.",
					c+Vector2(0,-161),21,MINT,true,false,TYPE)
		controls = [
			["HOLD RT","Swing. Release to coast or press A to jump."],
			["LEFT STICK","Move or climb. Pull back to steer backward."],
			["A","Double jump. Grapple for another air jump."],
			["HOLD B","Brake a swing or glide without spending a jump."],
			["HOLD LEFT STICK IN","Dive on the way down. Release to fall freely."],
			["ON A LEDGE","Up climbs over. Down drops. Jump while shimmying."],
			["X","Dash where you steer or straight ahead."],
			["LB    /    RB","Shorten or lengthen the rope. Reel in to climb."],
			["RIGHT STICK","Aim and steer a swing. Click to recenter."],
			["HOLD LT","Track a rival. Aim a dash at close range."],
			["VIEW    /    HOLD Y","Check the standings. Hold Y to %s."%_reset_action()],
			["MENU    /    B","Pause or resume. Press B to go back."],
		]
	else:
		# Keep the modified keys together and separate from ordinary movement.
		var cast := ArenaKeys.label(book.bindings.quick_cast)
		_text("Hold "+cast+" and tap W to swing. Tap again to switch. Release to coast.",
				c+Vector2(-362,-151),21,MINT,false,false,TYPE)
		_guide_row(c,-118,[cast.to_upper()+"  +  W A D","Cast ahead, left or right. S starts a backward cast."])
		_guide_row(c,-89,[cast.to_upper()+"  +  Q   /   E","Swing diagonally to the left or right."])
		_guide_row(c,-60,[cast.to_upper()+"  +  R   /   F","Reach higher with R or recover from a fall with F."])
		draw_line(c+Vector2(-362,-42),c+Vector2(362,-42),Color(PALE,.29),1.,true)
	for i in controls.size():
		_guide_row(c,-130+i*33 if _using_pad() else -16+i*22,controls[i])
	_row("BACK",c+Vector2(-342,292),225)
	var key := c+Vector2(-65,281)
	draw_line(key+Vector2.LEFT*14.,key+Vector2.RIGHT*14.,MINT,3.,true)
	draw_polyline(PackedVector2Array([key+Vector2(-3,-6),key+Vector2(5,0),key+Vector2(-3,6)]),MINT,3.,true)
	_text("Every %d m"%SwingTrace.MARK_SPACING,key+Vector2(24,6),18,IVORY,false,false,TYPE)
	key.x += 158.
	draw_line(key+Vector2.LEFT*30.,key+Vector2.LEFT*6.,MINT,3.,true)
	draw_circle(key,6.,MINT,false,2.5,true)
	_text("Walkable",key+Vector2(16,6),18,IVORY,false,false,TYPE)
	key.x += 137.
	draw_line(key+Vector2.LEFT*30.,key,Color("ff394c"),3.,true)
	_collision_mark(key)
	_text("Too steep",key+Vector2(16,6),18,IVORY,false,false,TYPE)
	_text("The path ends at the first hit or U-turn.",c+Vector2(132,314),18,PALE,true,false,TYPE)


func _guide_row(c: Vector2,y: float,row: Array):
	_text(row[0],c+Vector2(-362,y),22,EMBER)
	_text(row[1],c+Vector2(-113,y-1),20,IVORY,false,false,TYPE)


func _settings():
	_shade()
	var c := size*.5
	_text("Settings",c+Vector2(0,-263),48,IVORY,true,false,HEADLINE)
	var target: int = Duel.ROUND_TARGETS[book.goal]
	var options := [
		["ROUND TARGET","%d KOs"%target if target>0 else "Endless"],
		["RIVALS",DIFFICULTY[book.challenge]],
		["AIM ASSIST","On" if book.assist else "Off"],
		["MOVEMENT & PATHS","Adjust"],
		["AUTO PAN","On" if book.tracking else "Off"],
		["SWING CAMERA",Chase.VIEW_NAMES[book.swing_view]],
		["LOOK SENSITIVITY","%d%%"%roundi(book.sensitivity*100)],
		["KEYBINDINGS","Adjust"],
		["SOUND","Off" if book.muted else "On"],
		["MUSIC","On" if book.music else "Off"],
		["FULLSCREEN","On" if book.fullscreen else "Off"],
		["RENDER QUALITY",Display.LABELS[book.quality]],
	]
	var spacing := 35.
	if session._grove.practice:
		options = options.slice(2)
		spacing = 42.
	for i in options.size():
		_row(options[i][0],c+Vector2(-222,-210+i*spacing),462,options[i][1],22,spacing)
	var tip := ""
	if _items[_selected]=="quality":
		tip = ["Matches 3D detail to your display size.","Fewer effects and no motion blur for smoother play.","Renders at full resolution. Best on a fast GPU."][book.quality]
	elif _items[_selected]=="movement":
		tip = "Tune air control, braking, climbing and the flight path."
	elif _items[_selected]=="swing_view":
		tip = ["Shift the view into turns with a steady horizon.",
			"Lean the horizon slightly into turns.","Turn the view a little ahead of your swing."][book.swing_view]
	elif _items[_selected]=="camera":
		tip = "Follow your path when you stop moving the camera."
	elif _items[_selected]=="bindings":
		tip = "Rebind free look, quick cast, air brake and dive."
	elif session._grove.practice:
		tip = "Changes last until you close High Canyon."
	elif _caller==Page.PAUSE:
		tip = "Round target and rivals apply to the next round."
	_text(tip,c+Vector2(0,218),17,PALE,true,false,TYPE)
	_row("BACK",c+Vector2(-222,262),215)


func _bindings():
	_shade()
	var c := size*.5
	_text("Keybindings",c+Vector2(0,-228),48,IVORY,true,false,HEADLINE)
	_text("Select an action and press a key. Changes apply immediately.",
			c+Vector2(0,-186),19,PALE,true,false,TYPE)
	var rows := [
		["FREE LOOK","Look around without turning or steering."],
		["QUICK CAST","Hold and tap a direction to grab or switch branches."],
		["AIR BRAKE","Hold to slow a swing or glide through the air."],
		["DIVE","Hold in freefall to pick up speed."],
	]
	for i in rows.size():
		var key := _items[i]
		var value := "Press a key…" if _binding==key else ArenaKeys.label(book.bindings.get(key))
		_row(rows[i][0],c+Vector2(-222,-133+i*74),462,value,24,45.)
		_text(rows[i][1],c+Vector2(-222,-95+i*74),18,PALE,false,false,TYPE)
	var tip := "Choose another action’s key to swap the two."
	if _binding!="":
		tip = "Use an unused letter, number, Ctrl or "+OS.get_keycode_string(KEY_ALT)+". Esc cancels."
		if _key_error:
			tip = "Key unavailable. "+tip
	_text(tip,c+Vector2(0,165),18,EMBER if _binding!="" else MINT,true,false,TYPE)
	_row("BACK",c+Vector2(-222,219),153,"",23)
	_row("RESET DEFAULTS",c+Vector2(42,219),201,"",23)


func _movement():
	_shade()
	var c := size*.5
	_text("Movement & paths",c+Vector2(0,-275),46,IVORY,true,false,HEADLINE)
	var help := "Use the D-pad to adjust." if _using_pad() else "Drag a slider or use the left and right keys."
	_text(help+" Changes apply immediately.",c+Vector2(0,-236),18,PALE,true,false,TYPE)
	var y := -191.
	for key: String in Tuning.KNOBS:
		var spec: Array = Tuning.KNOBS[key]
		var selected := _boxes.size()==_selected
		if key=="path_time":
			draw_line(c+Vector2(-270.,y-16.),c+Vector2(270.,y-16.),Color(PALE,.28),1.,true)
			y += 12.
		var p := c+Vector2(0,y)
		_row(spec[Tuning.TITLE],p+Vector2(-266,0),548,"",22,43.)
		var value: Variant = book.tuning.get(key)
		if value is bool:
			# Curve the sample so it reads as a flight path beside the switch.
			var color := Color(MINT,1. if value else .24)
			draw_arc(p+Vector2.DOWN*139.,146.,-PI*.5-.4,-PI*.5+.4,24,color,3.,true)
			draw_circle(p+Vector2(62,7),6.,color,false,2.5,true)
			_pill(Rect2(p+Vector2(118,-10),Vector2(42,20)),MINT if value else DARK.lerp(PALE,.34))
			draw_circle(p+Vector2(150 if value else 128,0),7.,DARK if value else IVORY,true,-1.,true)
		else:
			var progress := inverse_lerp(spec[Tuning.LOW],spec[Tuning.HIGH],value)
			var left := p+Vector2.RIGHT*SLIDER_START
			var right := p+Vector2.RIGHT*SLIDER_END
			var handle := left.lerp(right,progress)
			var color := IVORY if selected else MINT
			draw_line(left,right,Color(IVORY,.24),3.,true)
			draw_line(left,handle,color,3.,true)
			draw_circle(handle,7. if selected else 5.,color,true,-1.,true)
			for side: float in [-1.,1.]:
				var at := (left if side<0. else right)+Vector2.RIGHT*side*STEP_GAP
				var ink := Color(IVORY,.36) if (progress==.0 and side<0.) or (progress==1. and side>0.) else IVORY
				draw_line(at+Vector2.LEFT*6.,at+Vector2.RIGHT*6.,ink,2.,true)
				if side>0.:
					draw_line(at+Vector2.UP*6.,at+Vector2.DOWN*6.,ink,2.,true)
		_text(book.tuning.label(key),p+Vector2(221,7),20,IVORY,true,false,TYPE)
		y += 43.
	var item := _items[_selected]
	var tip := "Return to Settings." if item=="back" else "Restore all movement and path settings."
	if item in Tuning.KNOBS:
		tip = Tuning.KNOBS[item][Tuning.TIP]
	_text(tip,c+Vector2(0,219),18,MINT,true,false,TYPE)
	_row("BACK",c+Vector2(-266,270),153,"",23)
	_row("RESET DEFAULTS",c+Vector2(79,270),201,"",23)


func _ranking(origin: Vector2):
	var order := [0,1,2,3]
	order.sort_custom(func(a,b): return session.scores[a]>session.scores[b] or (session.scores[a]==session.scores[b] and session.falls[a]<session.falls[b]))
	_text("FIGHTER",origin+Vector2(14,-15),18,PALE)
	_text("KOs",origin+Vector2(213,-15),18,PALE,true)
	_text("FALLS",origin+Vector2(314,-15),18,PALE,true)
	draw_line(origin,origin+Vector2(349,0),Color(PALE,.37),1.,true)
	for j in order.size():
		var i: int = order[j]
		var row := origin+Vector2(0,34+j*45)
		_diamond(row+Vector2(5,-9),8,session.actors[i].tint)
		var col := EMBER if i==0 else IVORY
		_text(TEAM[i].to_upper(),row+Vector2(25,0),25,col)
		_text(str(session.scores[i]),row+Vector2(213,0),25,col,true)
		_text(str(session.falls[i]),row+Vector2(314,0),25,col,true)
	draw_line(origin+Vector2(0,190),origin+Vector2(349,190),Color(PALE,.37),1.,true)


func _result():
	_edge()
	var c := Vector2(size.x*.088,size.y*.5)
	var label: String = "Victory" if session.winner==0 else TEAM[session.winner]+" wins"
	_text(label,c+Vector2(0,-172),48,IVORY,false,false,HEADLINE)
	_ranking(c+Vector2(0,-98))
	_row("REMATCH",c+Vector2(16,164),272)
	_row("MAIN MENU",c+Vector2(16,215),272)


# Let a nearby runner cross in front of the score strip on an overhead pass.
func _score_clearance() -> float:
	var hero := session.player
	if hero.dead or session.state!=Duel.ACTIVE:
		return 1.
	var camera := session.get_viewport().get_camera_3d()
	var visibility := 1.
	# Leave the aimed bough and its brackets unobstructed during a recovery.
	if session.grip_available() and (session.aiming_grip>=0 or session.grip_ready()) and not camera.is_position_behind(session.aim_point):
		var grip := camera.unproject_position(session.aim_point)
		var side := smoothstep(PLATE_HALF,PLATE_HALF+28.,absf(grip.x-size.x*.5))
		visibility = maxf(side,smoothstep(38.,64.,absf(grip.y-42.)))
	for i in range(1,session.actors.size()):
		var rival := session.actors[i]
		if rival.dead or not session.clear_view[i]:
			continue
		var gap := hero.position.distance_to(rival.position)
		var head := rival.position+Vector3.UP*1.76
		if gap>12. or camera.is_position_behind(head):
			continue
		var point := camera.unproject_position(head)
		var across := smoothstep(PLATE_HALF-6.,PLATE_HALF+64.,absf(point.x-size.x*.5))
		var over := smoothstep(39.,109.,absf(point.y-42.))
		visibility = minf(visibility,maxf(maxf(across,over),smoothstep(7.,12.,gap)))
	return visibility


func _reticle(c: Vector2):
	var hero := session.player
	var able := session.grip_available()
	var marker := c
	var camera := session.get_viewport().get_camera_3d()
	var face := _hero.interpolated_face() if session.state==Duel.ACTIVE else hero.chest()
	var pixel := Vector2.INF
	var margin := .0
	if camera.is_position_in_frustum(face):
		pixel = camera.unproject_position(face)
		margin = pixel.distance_to(camera.unproject_position(face+camera.global_basis.x*.21))
	_air_brake(hero as Duel.Climber,pixel,margin)
	var lock := able and (session.aiming_grip>=0 or session.grip_ready())
	if lock and not camera.is_position_behind(session.aim_point):
		marker = camera.unproject_position(session.aim_point)
		# Keep the center dot when aim assist catches a branch away from the
		# crosshair. These brackets are attached to the bark, not the screen.
		if marker.distance_to(c)>24.:
			draw_circle(c,3.,Color(INK,.64),true,-1,true)
			draw_circle(c,1.8,IVORY,true,-1,true)
		_grip_marker(marker,14.)
	# A recovery cast chooses a path upward, even when that bark is offscreen.
	# Keep the primary grapple clearly identified while offering recovery.
	if (able and not hero.hooked and not _using_pad() and _recover_time>.0 and
			_recover_time<3.8 and not session.finding_grip() and session.quick_miss<=.0):
		_text("LMB",marker+Vector2(0,28),17,MINT,true,true)
	draw_circle(marker,3.93,Color(INK,.74),true,-1,true)
	draw_circle(marker,2.59,IVORY,true,-1,true)
	if hero.hooked:
		var reel := maxi(0,roundi(hero.rope_length))
		var lifting := (hero as Duel.Climber).in_window()
		var line := EMBER if lifting else IVORY
		# Fade the readout on contact, but keep it legible when a rival flies
		# past the shoulder well clear of the crosshair.
		var ink := 1.-smoothstep(.0,.36,_award)
		ink *= smoothstep(margin+11.,margin+41.,pixel.distance_to(c+Vector2(0,27)))
		for i in range(1,session.actors.size()):
			var other := session.actors[i]
			var gap := hero.position.distance_to(other.position)
			if not other.dead and session.clear_view[i] and gap<5.41 and not camera.is_position_behind(other.chest()):
				var across := absf(camera.unproject_position(other.chest()).x-c.x)
				ink = minf(ink,maxf(smoothstep(2.57,5.41,gap),smoothstep(68.,151.,across)))
		if ink>.01:
			_text("ROPE  %d m"%reel,c+Vector2(0,34),18,Color(line,ink),true,true)
		draw_arc(c,10.,PI,TAU,20,Color(INK,.63),4.,true)
		draw_arc(c,10.,PI,TAU,20,line,2.,true)
	if able and not lock:
		_grip_marker(c,15. if hero.hooked else 10.)
	if _award>0.:
		for i in 4:
			var d := Vector2.RIGHT.rotated(PI*.25+i*PI*.5)
			draw_line(c+d*8,c+d*(17+_award*10),Color(EMBER,_award/.41),2.6,true)
	var hidden := -1
	var urgency := .0
	for i in range(1,session.actors.size()):
		var rival := session.actors[i] as Duel.Climber
		if rival.dead:
			continue
		var danger := session.threat(i)
		var above := Vector2.INF
		if session.clear_view[i] and not camera.is_position_behind(rival.position):
			above = camera.unproject_position(rival.position+Vector3.UP*2.26)
		var chest := Vector2.INF
		var selected := i==session.lock_index
		if session._grove.practice and not selected and hero.position.distance_to(rival.position)>13.:
			continue
		if above.is_finite() and (selected or danger>0.):
			chest = camera.unproject_position(rival.chest())
		var under_score := above.y<73. and absf(above.x-c.x)<PLATE_HALF+4. and _score_ink>.25
		var usable := not under_score and Rect2(Vector2.ZERO,size).has_point(above)
		var pin := _warning_pin(above,chest,size) if danger>0. else Vector2.INF
		var charging := pin.is_finite()
		if not charging and danger>urgency:
			hidden = i
			urgency = danger
		if not usable and not charging:
			continue
		# The indicator should disappear behind the foreground player.
		var behind := camera.global_basis.z.dot(face-rival.chest())>.0
		if behind and not selected and not charging and above.distance_to(pixel)<margin+12.:
			continue
		if charging:
			_danger(pin,danger)
		if selected or charging or rival.position.distance_to(hero.position)<13.:
			var nameplate: String = TEAM[i].to_upper()
			if rival.protection>.0:
				nameplate+="   •   SHIELDED"
			var label := pin+Vector2.UP*29. if charging else above+Vector2.UP*12.
			var tint := IVORY if charging else rival.tint
			tint.a *= smoothstep(68.,81.,label.y)
			_text(nameplate,label,18,tint,true,true)
		if selected:
			var extent := clampf((chest-above).length()*.73,14.,62.)
			# Clear the foreground face when the tracked rival passes behind the player.
			for sign_x: float in [-1.,1.]:
				var a := chest+Vector2.RIGHT*extent*sign_x
				var b := a-Vector2.RIGHT*sign_x*6.
				var outline := PackedVector2Array([b+Vector2.UP*9.,a,b+Vector2.DOWN*9.])
				var opacity := 1.
				if behind:
					var clearance := b.distance_to(pixel)-margin
					opacity = smoothstep(1.,14.,clearance)
				draw_polyline(outline,Color(INK,INK.a*opacity),4.6,true)
				draw_polyline(outline,Color(RED if charging else EMBER,opacity),2.4,true)
		elif not charging:
			_chevron(Vector2(above.x,maxf(above.y,10.)),rival.tint)
	if hidden>0:
		var rush := urgency>.76
		var foe := session.actors[hidden] as Duel.Climber
		var delta := camera.basis.inverse()*(foe.position-hero.position)
		var dir := Vector2(delta.x,delta.z-delta.y*.33).normalized()
		var tip := c+dir*(125. if rush else 112.)
		var tint := RED if rush else Color("ffc75d")
		for j in 2:
			var apex := tip-dir*9.*j
			var corner := PackedVector2Array([apex-dir.rotated(.81)*17.,apex,apex-dir.rotated(-.81)*17.])
			draw_polyline(corner,INK,7.,true)
			draw_polyline(corner,tint,3.7,true)


# A filled leaf means the midair jump is available. Only pulse when a
# new grapple actually returns a spent jump, even during rapid recasts.
func _air_jump(at: Vector2):
	if _jump_visible==.0:
		return
	var pulse := sin(PI*sqrt(_jump_flash/.36))
	var alpha := smoothstep(.0,1.,_jump_visible)
	var tint := Color(MINT.lerp(IVORY,pulse),alpha) if _jump_ready else Color(PALE,alpha*.55)
	_text("AIR JUMP",at+Vector2(15,6),18,tint,false,true)
	var leaf := PackedVector2Array()
	for p: Vector2 in [Vector2(-7,6),Vector2(-6,-2),Vector2(-1,-6),Vector2(8,-9),
			Vector2(6,0),Vector2(2,5),Vector2(-7,6)]:
		leaf.append(at+Vector2.UP*pulse*3.+p*(1.+.22*pulse))
	draw_polyline(leaf,Color(INK,alpha*.95),4.,true)
	if _jump_ready:
		draw_colored_polygon(leaf,tint)
		draw_line(leaf[0],leaf[0].lerp(leaf[3],.7),Color(INK,alpha*.8),1.6,true)
	else:
		draw_polyline(leaf,tint,1.8,true)


func _air_brake(hero: Duel.Climber,face: Vector2,margin: float):
	var left := hero.air_brake_left
	var capacity := hero.tuning.brake_capacity
	if left>=capacity and not hero.air_braking:
		return
	# Follow the head above the outside shoulder, leaving the crosshair and
	# rope clear. Keep the timer visible on steep pitches that hide the rig.
	var at := size*.5+Vector2(-104.,76.)
	if face.is_finite():
		at = face+Vector2(-26.,-margin*1.4-10.)
		var clearance := smoothstep(47.,95.,absf(at.y-size.y*.5))
		at.x = lerpf(minf(at.x,size.x*.5-68.),at.x,clearance)
	at = at.clamp(Vector2(42.,112.),size-Vector2(42.,100.))
	var active := hero.air_braking
	var tint := (RED if left<minf(5.,capacity*.25) else EMBER) if active else MINT
	var alpha := 1. if active else .9*smoothstep(.0,.35,capacity-left)
	var start := PI+.39
	var end := TAU-.39
	draw_arc(at,29.,start,end,36,Color(INK,alpha*.86),6.,true)
	if left>.0:
		draw_arc(at,29.,start,lerpf(start,end,left/capacity),36,Color(tint,alpha),3.,true)
	_text("%ds"%ceili(left),at-Vector2(0,5),20,Color(tint.lerp(IVORY,.2),alpha),true,true)


func _collision_mark(center: Vector2):
	for outline in [true,false]:
		for side: float in [-1.,1.]:
			var stroke := Vector2(5.,5.*side)
			draw_line(center-stroke,center+stroke,INK if outline else Color("ff394c"),6. if outline else 3.4,true)


func _grip_marker(p: Vector2,r: float):
	for side: float in [-1.,1.]:
		var tip := p+Vector2.RIGHT*r*side
		var base := tip-Vector2.RIGHT*r*.42*side
		var bracket := PackedVector2Array([base+Vector2.UP*r*.59,tip,base+Vector2.DOWN*r*.59])
		draw_polyline(bracket,Color(INK,.81),4.6,true)
		draw_polyline(bracket,MINT,2.3,true)


# Keep warnings above attackers crossing the scoreboard. Use arrows only offscreen.
static func _warning_pin(above: Vector2,chest: Vector2,window: Vector2) -> Vector2:
	var frame := Rect2(Vector2.ZERO,window)
	if not frame.has_point(above) and not frame.has_point(chest):
		return Vector2.INF
	var y := maxf(above.y,clampf(above.y+18.,89.,110.))
	return Vector2(clampf(above.x,22.,window.x-22.),minf(y,window.y-5.))


func _danger(at: Vector2, charge: float):
	# Mark the attacker even when tracking someone else. Close both strokes as the dash loads.
	var tint := Color("ffce64").lerp(Color("ff5c42"),smoothstep(.0,.8,charge))
	for i in 2:
		var tip := at+Vector2.UP*(2.+i*lerpf(13.,9.,charge))
		var span := 13.+3.*i
		var stroke := PackedVector2Array([tip+Vector2(-span,-7.),tip,tip+Vector2(span,-7.)])
		draw_polyline(stroke,INK,7.8,true)
		draw_polyline(stroke,tint,4.2,true)


func _chevron(p: Vector2,col: Color):
	draw_polyline(PackedVector2Array([p+Vector2(-6,-5),p,p+Vector2(6,-5)]),INK,4.,true)
	draw_polyline(PackedVector2Array([p+Vector2(-6,-5),p,p+Vector2(6,-5)]),col,2.,true)


func _hint(x: float,y: float,key: String,verb: String,amount: float,color := IVORY):
	if amount<=0.:
		return
	var w := DISPLAY.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+15
	var span := DISPLAY.get_string_size(verb,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var corner := Vector2(x-(w+span+9)*.5,y-19).round()
	draw_rect(Rect2(corner,Vector2(w,26)),Color(INK,amount*.65))
	draw_rect(Rect2(corner,Vector2(w,26)),Color(color,amount*.82),false,1.)
	_text(key,corner+Vector2(w*.5,19),18,Color(color,amount),true)
	var at := corner+Vector2(w+9,20)
	_text(verb,at,21,Color(color,amount),false,true)


func _grip_label(pad: bool) -> String:
	if pad:
		return "RT"
	if session.quick_hook and session.player.hooked:
		return ArenaKeys.label(book.bindings.quick_cast).to_upper()
	return "F" if session.keyboard_hook and not session.quick_cast_needs_release() else "LMB"


func _quick_cast_hint(x: float,y: float,amount: float,recover: bool):
	var key := ArenaKeys.label(book.bindings.quick_cast).to_upper()
	if session.quick_cast_needs_release():
		_hint(x,y,key,"RELEASE THEN CAST",amount,EMBER)
	elif recover:
		_hint(x,y,key+" + F","RECOVER",amount,EMBER)
	else:
		_hint(x,y,"HOLD "+key,"TAP W TO SWING",amount,MINT)


func _recovery_hint(x: float,bottom: float,pad: bool):
	var p := session.player as Duel.Climber
	var ink := smoothstep(.0,.08,_recover_time)*(1.-smoothstep(3.45,3.8,_recover_time))
	var station := _return_pad if _return_pad>=0 else session.nearest_pad
	var deck := session._grove.spawn_points[station]
	# Both low perches sit beneath the main route. Stay on the line until
	# the player is high enough to reach a landing.
	var level := maxf(.0,deck.y)
	var grip := _grip_label(pad)
	var focus := "RS" if pad else "C"
	var low := session.low_grip>.0 or p.position.y<level-.7
	if low and not pad and not session.grip_blocked and not session.finding_grip():
		# A short return swing can flag a low grip while the recovery is still working.
		if session.low_grip>.0 and session.quick_hook and p.hooked and p.recovering:
			_hint(x,bottom,grip,"HOLD LINE",ink,MINT)
			return
		if not p.hooked or session.low_grip>.0 or p.anchor.y<level:
			_quick_cast_hint(x,bottom,ink,true)
			return
		if session.quick_hook and session.quick_key==KEY_F and p.velocity.y>.0:
			_hint(x,bottom,grip,"HOLD TO CLIMB",ink,MINT)
			return
	if session.low_grip>.0:
		if p.grounded and not p.hooked:
			# Offer a cast only when it leads up. The nearest grip can trap the player.
			if not session.aim_help:
				_hint(x,bottom,grip,"AIM HIGH & GRAPPLE",ink,EMBER)
			elif session.grip_blocked:
				_hint(x,bottom,"LS" if pad else "WASD","MOVE FOR A CLEAR CAST",ink,EMBER)
			elif session.grip_ready():
				_hint(x,bottom,grip,"HOLD TO GRAPPLE",ink,MINT)
			else:
				_hint(x,bottom,focus,"FIND HIGH GRIP",ink)
		elif session.aim_help:
			# Hold both cues steady through release. Highlight cast when the new grip is ready.
			var ready := session.grip_ready()
			_hint(x-131,bottom,focus,"FIND HIGH GRIP",ink,MINT if ready else IVORY)
			_hint(x+106,bottom,grip,"RELEASE & RECAST",ink,MINT if ready else EMBER)
		else:
			_hint(x,bottom,grip,"AIM HIGHER & RECAST",ink,EMBER)
	elif _return_pad>=0 and p.position.y>level-.7:
		var gap := Vector2(deck.x-p.position.x,deck.z-p.position.z)
		if p.hooked:
			_hint(x+111,bottom,grip,"RELEASE",ink,EMBER)
		if not p.hooked and p.velocity.y<.0 and p.dash_cooldown<=.0 and gap.length()>5.2:
			_hint(x,bottom,"X" if pad else "SHIFT","DASH TO LAND",ink)
		else:
			_hint(x-95 if p.hooked else x,bottom,"LS" if pad else "WASD","STEER TO LAND",ink)
	elif p.position.y>level-.7:
		if p.hooked:
			_hint(x-113,bottom,grip,"RELEASE",ink,EMBER)
		if p.dash_cooldown<=.0:
			_hint(x+86 if p.hooked else x,bottom,"X" if pad else "SHIFT","DASH TO LAND",ink)
	elif p.hooked and p.anchor.y<level:
		_hint(x,bottom,grip,"AIM HIGHER & RECAST",ink)
	elif p.hooked:
		var wheel := session.quick_hook or session.quick_cast_needs_release()
		var reel := "LB" if pad else ("WHEEL UP" if wheel else "Q")
		_hint(x-142,bottom,reel,"REEL IN TO CLIMB",ink,EMBER)
		_hint(x+107,bottom,grip,"RELEASE ON THE RISE",ink)
	else:
		_hint(x-119,bottom,focus,"FIND HIGH GRIP",ink)
		_hint(x+99,bottom,grip,"HOLD TO GRAPPLE",ink)


func _climb_hint(x: float,y: float,grip: Duel.Climber.SurfaceGrip,pad: bool):
	if grip.mode==Grip.WALL:
		_hint(x-100,y,"LS" if pad else "WASD","CLIMB",1.,MINT)
		_hint(x+90,y,"A" if pad else "SPACE","JUMP OFF",1.)
	elif grip.mode==Grip.LEDGE:
		if grip.blocked:
			_hint(x-183,y,"LS" if pad else "A / D","SHIMMY CLEAR",1.,EMBER)
		else:
			_hint(x-163,y,"LS" if pad else "A / D","SHIMMY",1.)
		if grip.jumps_away(Vector2(session._local_move.x,-session._local_move.z)):
			_hint(x,y,"A" if pad else "SPACE","JUMP OFF",1.,MINT)
		else:
			_hint(x,y,"LS UP" if pad else "W","PULL UP",1.,MINT)
		_hint(x+160,y,"LS DOWN" if pad else "S","DROP",1.)


func _swing_hint(c: Vector2,bottom: float,pad: bool):
	var p := session.player as Duel.Climber
	if session.quick_miss>.0 and not pad:
		var alpha := smoothstep(.0,.16,session.quick_miss)
		_text("NO CLEAR GRIP" if session._grove.practice else "NO CLEAR BRANCH",Vector2(c.x,bottom),21,Color(EMBER,alpha),true,true)
		return
	if session._grove.practice:
		_practice_hint(c.x,bottom,pad,p)
		return
	if not p.hooked and _grapple_hint>.0:
		if pad:
			_hint(c.x-136,bottom,"RT","HOLD TO SWING",_grapple_hint)
			_hint(c.x+115,bottom,"X","DASH INTO RIVALS",_dash_hint)
		else:
			_quick_cast_hint(c.x-146,bottom,_grapple_hint,false)
			_hint(c.x+115,bottom,"LMB","HOLD TO GRAPPLE",_grapple_hint)
		return
	if p.hooked and session.elapsed<5. and (not _learned_switch or _quick_casts==2):
		# The launch itself goes upward. Cue the release only after the dip.
		# Keep the second line's release visible until the player coasts.
		var rising := p.in_window()
		var alpha := smoothstep(.32,1.,1.-_grapple_hint)*(1.-smoothstep(4.75,5.,session.elapsed))
		var x := c.x if _learned_switch else c.x-158
		_hint(x,bottom,_grip_label(pad),"RELEASE TO COAST" if rising else "KEEP HOLDING",
				alpha,EMBER if rising else IVORY)
		if session.quick_hook and not pad:
			if _learned_switch:
				return
			# Let the cast carry the runner through the dip before cueing a transfer.
			var cue := alpha*smoothstep(1.03,1.18,p.hang_time)
			if rising:
				_text("OR",Vector2(c.x,bottom),21,Color(IVORY,cue),true,true)
			if session.quick_key==KEY_W:
				_hint(c.x+135,bottom,"W","TAP FOR NEXT BRANCH",cue,MINT)
			else:
				_hint(c.x+135,bottom,"W A D","TAP TO SWITCH",cue,MINT)
			return
	elif _tracking_hint>.0:
		_hint(c.x-136,bottom,"LT" if pad else "RMB","TRACK RIVAL",_tracking_hint)
	if not _learned_switch:
		_hint(c.x+115,bottom,"X" if pad else "SHIFT","DASH INTO RIVALS",_dash_hint)


func _practice_hint(x: float, y: float, pad: bool, p: Duel.Climber):
	if p.hooked:
		var rising := p.in_window()
		if Canyon.approaching_pad(p):
			var jump := "JUMP TO PAD" if rising else "JUMP TO PAD ON THE RISE"
			_hint(x,y,"A" if pad else "SPACE",jump,1.,EMBER if rising else IVORY)
			return
		var key := _grip_label(pad)
		var action_text := "RELEASE TO COAST" if rising else "HOLD TO SWING"
		if pad and rising:
			_hint(x,y,key,"RELEASE & SQUEEZE FOR NEXT BLOCK",1.,MINT)
		elif session.quick_hook and not pad and (rising or p.hang_time>1.):
			var transfer := "TAP FOR NEXT GRIP" if rising else "TAP ON THE RISE"
			_hint(x-117,y,key,action_text,1.,EMBER if rising else IVORY)
			_hint(x+126,y,"W",transfer,1.,MINT if rising else IVORY)
		else:
			_hint(x,y,key,action_text,1.,EMBER if rising else IVORY)
	elif not p.grounded and p.air_time>.18:
		var dive := "LS CLICK" if pad else ArenaKeys.label(book.bindings.dive).to_upper()
		var brake := "B" if pad else ArenaKeys.label(book.bindings.brake).to_upper()
		_hint(x-85,y,dive,"HOLD TO DIVE",1.,EMBER if p.diving else IVORY)
		_hint(x+98,y,brake,"BRAKE",1.,MINT if p.air_braking else IVORY)
	elif p.grounded and Canyon.facing_out(p.position,-get_viewport().get_camera_3d().basis.z):
		_hint(x,y,"RS" if pad else "C","TURN TO SWING BACK",1.,MINT)
	elif pad:
		_hint(x-99,y,"RT","HOLD TO SWING",1.,MINT)
		_hint(x+100,y,"A","JUMP",1.)
	else:
		_quick_cast_hint(x-120,y,1.,false)
		_hint(x+131,y,"LMB","HOLD TO GRAPPLE",1.)


func _feed(right: float):
	for j in _ko_feed.size():
		var row: Array = _ko_feed[j]
		var y := 46.+j*25
		var opacity := smoothstep(0.,.5,row[2])
		var primary: int = row[0] if row[0]>=0 else row[1]
		var labels := ["FELL",TEAM[primary]] if row[0]<0 else [TEAM[row[1]],"KO",TEAM[primary]]
		var x := right
		for k in labels.size():
			var label: String = labels[k].to_upper()
			var col := PALE
			if k==labels.size()-1:
				col = session.actors[primary].tint
			elif k==0 and row[0]>=0:
				col = session.actors[row[1]].tint
			var px := 16 if col==PALE else 19
			x -= DISPLAY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			_text(label,Vector2(x,y),px,Color(col,opacity),false,true)
			x -= 9.


func _using_pad() -> bool:
	return controller and controller.using_pad


func _view_hint(pad: bool):
	var label: String = Chase.VIEW_NAMES[book.swing_view].to_upper()
	_text("CAMERA",Vector2(43,45),17,PALE,false,true)
	if not pad:
		draw_rect(Rect2(104,25,43,25),Color(INK,.74))
		draw_rect(Rect2(104,25,43,25),Color(MINT,.8),false,1.)
		_text("C + %d"%(book.swing_view+1),Vector2(126,44),18,MINT,true)
	_text(label,Vector2(105 if pad else 156,45),20,IVORY,false,true)
	if _view_held:
		for i in Chase.VIEW_NAMES.size():
			var name_text: String = Chase.VIEW_NAMES[i].to_upper()
			_text("%d    %s"%[i+1,name_text],Vector2(43,77+24*i),19,
					MINT if i==book.swing_view else IVORY,false,true)
	elif not session.started:
		_text("MENU    PAUSE" if pad else "ESC    PAUSE       HOLD C    CAMERA MODES",Vector2(43,74),16,IVORY,false,true)


func _scoreboard(c: Vector2):
	var goal := "ENDLESS" if session.target==0 else "FIRST TO %d KOs"%session.target
	var plate := Rect2(c.x-PLATE_HALF,12,PLATE_HALF*2.,56)
	var ink := Color(DARK,_score_ink)
	_pill(Rect2(plate.position+Vector2.DOWN*5,plate.size),Color(DARK,_score_ink*_score_ink))
	_pill(plate,Color(IVORY,_score_ink))
	_text(goal,Vector2(c.x,31),16,ink,true)
	for i in 4:
		var x := c.x+(i-1.5)*106.
		var col := session.actors[i].tint
		draw_circle(Vector2(x-39,48),7,Color(col,_score_ink),true,-1.,true)
		_text(TEAM[i].to_upper(),Vector2(x-8,55),18,ink,true)
		_text(str(session.scores[i]),Vector2(x+33,56),21,ink,true,false,HEADLINE)


func _hud():
	if session.intro>.21:
		return
	var p := session.player as Duel.Climber
	var c := size*.5
	var bottom := size.y-44.
	var right := size.x-46.
	var velocity := p.velocity.length()
	if _flash>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.55,.08,.013,_flash*.72))
	var pad := _using_pad()
	if _show_scores or (controller and controller.scores):
		_shade()
		_text("High Canyon" if session._grove.practice else "Three Oaks",c+Vector2(0,-132),45,IVORY,true,false,HEADLINE)
		_ranking(c+Vector2(-174,-58))
		return
	if session._grove.practice:
		_text("HIGH CANYON",Vector2(right-55,45),21,IVORY,true,true)
		var reset := "HOLD Y   RESET" if pad else "R   RESET"
		if not pad and session._quick_held:
			reset = "R   HIGH GRIP" if not session.quick_cast_needs_release() else ""
		_text(reset,Vector2(right-55,68),17,MINT,true,true)
	else:
		_scoreboard(c)
		_feed(right)
	if p.dead:
		var dark := 1.-smoothstep(.0,.48,p.death_left)
		draw_rect(Rect2(Vector2.ZERO,size),Color(.01,.023,.023,.89*dark))
		var opacity := smoothstep(.15,.32,p.DEATH_TIME-p.death_left)
		var spot := Vector2(c.x,bottom)
		var shade := Color(INK,.58*opacity)
		_gradient(Rect2(c.x-223,bottom-62,223,76),Color(shade,.0),shade)
		_gradient(Rect2(c.x,bottom-62,223,76),shade,Color(shade,.0))
		if session.last_hit>=0:
			var nameplate: String = TEAM[session.last_hit].to_upper()
			var speeds := session.last_speeds
			_text("HIT BY "+nameplate,spot-Vector2(0,30),26,Color(IVORY,opacity),true,true)
			var recap := "%s   %.1f m/s      ·      YOU   %.1f m/s"%[nameplate,speeds.x,speeds.y]
			_text(recap,spot,19,Color(IVORY,opacity),true,true)
		else:
			_text("RESPAWNING",spot-Vector2(0,12),26,Color(IVORY,opacity),true,true)
		return
	_air_jump(Vector2(right-75,bottom-43))
	var boost := clampf(1.-p.dash_cooldown/p.DASH_PERIOD,.0,1.)
	var fast := velocity>=Duel.LETHAL_SPEED
	var score_color := EMBER if fast else IVORY
	var speed := str(roundi(velocity))
	_text(speed,Vector2(45,bottom),48,score_color,false,true)
	var w := DISPLAY.get_string_size(speed,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x
	_text("M/S",Vector2(52+w,bottom-3),20,score_color,false,true)
	var start := Vector2(46,bottom+9)
	draw_line(start,start+Vector2(87,0),INK,5.,true)
	draw_line(start,start+Vector2(87*minf(1.,velocity/10.),0),score_color,3.,true)
	_text("DASH",Vector2(right-61,bottom),29,IVORY if boost==1. else PALE,false,true)
	if _dash_hint==0. or (not pad and (_grapple_hint>0. or session.quick_hook)):
		_text("X" if pad else "SHIFT",Vector2(right-90,bottom-1),17,PALE,true,true)
	draw_line(Vector2(right-108,bottom+9),Vector2(right,bottom+9),INK,5.,true)
	draw_line(Vector2(right-108,bottom+9),Vector2(right-108+boost*108,bottom+9),MINT if boost==1. else IVORY,3.,true)
	if _trace.returning:
		var turn := "TURN IN  %d m"%ceili(_trace.turn_distance) if _trace.turn_distance>1. else "TURNING"
		_text(turn,Vector2(46,bottom-49),19,MINT,false,true)
	if p.protection>0.:
		_text("SHIELDED",Vector2(46,bottom-(76 if _trace.returning else 53)),18,MINT,false,true)
	if session.state==Duel.ACTIVE:
		_view_hint(pad)
		_reticle(c)
		if session.free_look:
			_text("FREE LOOK",c+Vector2(0,57),17,MINT,true,true)
	if controller and controller.reset_fraction>.0:
		_text("HOLD Y TO "+_reset_action().to_upper(),c+Vector2(0,104),18,IVORY,true,true)
		draw_line(c+Vector2(-66,115),c+Vector2(66,115),INK,5.,true)
		draw_line(c+Vector2(-66,115),c+Vector2(-66+132*controller.reset_fraction,115),EMBER,3.,true)
	elif p.grip.mode!=Grip.FREE:
		_climb_hint(c.x,bottom,p.grip,pad)
	elif _recover_time>.0 and _recover_time<3.8 and session.quick_miss<=.0:
		_recovery_hint(c.x,bottom,pad)
	elif _notice_time>0.:
		var a_notice := smoothstep(.0,.32,_notice_time)
		var y := 109.-7.*smoothstep(1.12,1.28,_notice_time)
		var tint := Color(INK,.56*a_notice)
		_gradient(Rect2(c.x-132,y-27,132,35),Color(tint,.0),tint)
		_gradient(Rect2(c.x,y-27,132,35),tint,Color(tint,.0))
		_text(_notice,Vector2(c.x,y),24,Color(_color,a_notice),true,true)
	elif session.intro==0.:
		_swing_hint(c,bottom,pad)
