extends RefCounted

const Canvas := preload("res://scripts/field_canvas.gd")
const ArenaKeys := Canvas.ArenaKeys
const CORAL := Canvas.CORAL
const Chase := Canvas.Chase
const DARK := Canvas.DARK
const DIFFICULTY := Canvas.DIFFICULTY
const Display := Canvas.Display
const Duel := Canvas.Duel
const EMBER := Canvas.EMBER
const HEADLINE := Canvas.HEADLINE
const IVORY := Canvas.IVORY
const MINT := Canvas.MINT
const OXBLOOD := Canvas.OXBLOOD
const PALE := Canvas.PALE
const PICKER_HALF := Canvas.PICKER_HALF
const Page := Canvas.Page
const SLIDER_END := Canvas.SLIDER_END
const SLIDER_START := Canvas.SLIDER_START
const STEP_GAP := Canvas.STEP_GAP
const SwingTrace := Canvas.SwingTrace
const TEAM := Canvas.TEAM
const TYPE := Canvas.TYPE
const Tuning := Canvas.Tuning


static func _row(ui: Canvas, label: String, p: Vector2, width: float, value := "", px := 26, h := 49.):
	var i := ui._boxes.size()
	var selected := i==ui._selected
	var pressed := i==ui._choice
	var box := Rect2(p+Vector2(-23,-h*.5),Vector2(width+32,h-1))
	ui._boxes.append(box)
	var choice := ui.page in [Page.TITLE,Page.PAUSE,Page.FINISH]
	if choice or selected:
		var face := box.grow(-4.)
		var drop := 1. if pressed else 4.
		face.position.y += 4. - drop
		ui._pill(Rect2(face.position+Vector2.DOWN*drop,face.size),OXBLOOD if selected else DARK)
		ui._pill(face,CORAL if selected else IVORY)
		if choice:
			ui._text(label,face.get_center()+Vector2(0,px*.29),px-3,IVORY if selected else DARK,true,false,HEADLINE)
			return
	ui._text(label,p+Vector2(0,px*.329),px,IVORY)
	if value:
		var span := TYPE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		ui._text(value,p+Vector2(width-span-25,7),20,IVORY,false,false,TYPE)
		if selected:
			ui._text("›",p+Vector2(width-13,7),22,IVORY)


static func _wordmark(ui: Canvas, words: String, at: Vector2, px: int):
	var left := at-Vector2(HEADLINE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0)
	var depth := Vector2(2,6)
	ui.draw_string_outline(HEADLINE,left+depth,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,8,OXBLOOD)
	ui.draw_string_outline(HEADLINE,left,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,CORAL)
	ui.draw_string(HEADLINE,left,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("ffedc6"))


static func animal_hit(ui: Canvas, point: Vector2) -> int:
	if ui.page!=Page.TITLE:
		return 0
	var delta := point-ui._animal_center()
	if absf(delta.y)>PICKER_HALF.y or absf(delta.x)>PICKER_HALF.x or absf(delta.x)<78.:
		return 0
	return signi(roundi(delta.x))


static func _animal_picker(ui: Canvas):
	var center := ui._animal_center()
	var plate := Rect2(center-Vector2(131,23),Vector2(262,46))
	ui._pill(Rect2(plate.position+Vector2.DOWN*4.,plate.size),DARK)
	ui._pill(plate,IVORY)
	ui._text(ui.book.species.to_upper(),center+Vector2.DOWN*7,24,DARK,true,false,HEADLINE)
	for side: int in [-1,1]:
		var point := center+Vector2.RIGHT*108.*side
		var hot := side==ui._animal_hover
		ui.draw_circle(point,19.,OXBLOOD if side==ui._animal_pressed else CORAL if hot else DARK,true,-1.,true)
		var tip := point+Vector2.RIGHT*4.*side
		var base := point-Vector2.RIGHT*3.*side
		ui.draw_polyline(PackedVector2Array([base+Vector2.UP*8,tip,base+Vector2.DOWN*8]),IVORY,4.,true)


static func title(ui: Canvas):
	var center := Vector2(ui.size.x*.25,ui.size.y*.5)
	_wordmark(ui,"CANOPY",center+Vector2(0,-143),117)
	_wordmark(ui,"ADVENTURE",center+Vector2(0,-71),76)
	var labels := ["THREE OAKS  ·  ARENA","HIGH CANYON  ·  PRACTICE","VIOLET REACH  ·  ARENA",
			"HOW TO PLAY","SETTINGS","QUIT"]
	for i in labels.size():
		var p := center+Vector2(-139,-7+50*i)
		_row(ui,labels[i],p,292,"",27,48.)
	_animal_picker(ui)
	if ui.book.knockouts:
		var record := "%d  KOs       %d  WINS       %d  BEST STREAK"%[ui.book.knockouts,ui.book.wins,ui.book.best]
		ui._text(record,Vector2(center.x,ui.size.y-53),18,IVORY,true,true)


static func pause(ui: Canvas):
	ui._edge()
	var start := Vector2(ui.size.x*.099,ui.size.y*.5)
	ui._text("Paused",start+Vector2(-5,-153),52,IVORY,false,false,HEADLINE)
	var retry := "RESET ROOM" if ui.session._grove.practice else "RESTART ARENA"
	for i in 6:
		_row(ui,["RESUME",retry,"HOW TO PLAY","SETTINGS","MAIN MENU","QUIT GAME"][i],start+Vector2(0,-87+i*48),322,"",24,48)


static func guide(ui: Canvas):
	ui._shade()
	var c := ui.size*.5
	ui._text("How to play",c+Vector2(0,-273),44,IVORY,true,false,HEADLINE)
	if ui.session._grove.practice:
		ui._text("Chain the hanging blocks or run up a canyon wall.",c+Vector2(0,-222),22,IVORY,true,false,TYPE)
		ui._text("Hold forward to go over the rim. Ease off to hang on.",c+Vector2(0,-191),19,PALE,true,false,TYPE)
	else:
		ui._text("Reach %d m/s and hit a slower rival for a knockout."%Duel.LETHAL_SPEED,c+Vector2(0,-222),22,IVORY,true,false,TYPE)
		ui._text("You both bounce if speeds differ by %.1f m/s or less, or if either player has a shield."%Duel.TIE_SPEED,c+Vector2(0,-191),19,PALE,true,false,TYPE)
	var controls := [
		["HOLD LEFT MOUSE  /  F","Swing. Release to coast or press Space to jump."],
		["W A S D","Move or climb. S steers back, even on a rope."],
		["SPACE","Double jump. Grapple for another air jump."],
		["HOLD "+ArenaKeys.label(ui.book.bindings.brake).to_upper(),"Brake a swing or glide without spending a jump."],
		["HOLD "+ArenaKeys.label(ui.book.bindings.dive).to_upper(),"Dive on the way down. Release to fall freely."],
		["ON A LEDGE","W pulls up. S drops. Jump while shimmying."],
		["Q   /   E   /   WHEEL","Shorten or lengthen the rope. Reel in to climb."],
		["MOUSE    /    TAP C","Aim and steer a swing. C finds a grip or recenters."],
		["C  +  1   /   2   /   3","Switch between Steady, Banked and Look ahead."],
		["HOLD "+ArenaKeys.label(ui.book.bindings.free_look).to_upper(),"Look around without turning or steering."],
		["SHIFT    /    HOLD RMB","Dash. Hold right mouse to track a rival."],
		["TAB    /    R","Check the standings. Press R to %s."%ui._reset_action()],
		["ESC    /    M    /    F11","Pause, mute sound or toggle fullscreen."],
	]
	if ui._using_pad():
		if ui.session._grove.practice:
			ui._text("Aim a little higher. On each rise, release RT and squeeze it again.",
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
			["VIEW    /    HOLD Y","Check the standings. Hold Y to %s."%ui._reset_action()],
			["MENU    /    B","Pause or resume. Press B to go back."],
		]
	else:
		var cast := ArenaKeys.label(ui.book.bindings.quick_cast)
		ui._text("Hold "+cast+" and tap W to swing. Tap again to switch. Release to coast.",
				c+Vector2(-362,-151),21,MINT,false,false,TYPE)
		_guide_row(ui,c,-118,[cast.to_upper()+"  +  W A D","Cast ahead, left or right. S starts a backward cast."])
		_guide_row(ui,c,-89,[cast.to_upper()+"  +  Q   /   E","Swing diagonally to the left or right."])
		_guide_row(ui,c,-60,[cast.to_upper()+"  +  R   /   F","Reach higher with R or recover from a fall with F."])
		ui.draw_line(c+Vector2(-362,-42),c+Vector2(362,-42),Color(PALE,.29),1.,true)
	for i in controls.size():
		_guide_row(ui,c,-130+i*33 if ui._using_pad() else -16+i*22,controls[i])
	_row(ui,"BACK",c+Vector2(-342,292),225)
	var key := c+Vector2(-65,281)
	ui.draw_line(key+Vector2.LEFT*14.,key+Vector2.RIGHT*14.,MINT,3.,true)
	ui.draw_polyline(PackedVector2Array([key+Vector2(-3,-6),key+Vector2(5,0),key+Vector2(-3,6)]),MINT,3.,true)
	ui._text("Every %d m"%SwingTrace.MARK_SPACING,key+Vector2(24,6),18,IVORY,false,false,TYPE)
	key.x += 158.
	ui.draw_line(key+Vector2.LEFT*30.,key+Vector2.LEFT*6.,MINT,3.,true)
	ui.draw_circle(key,6.,MINT,false,2.5,true)
	ui._text("Walkable",key+Vector2(16,6),18,IVORY,false,false,TYPE)
	key.x += 137.
	ui.draw_line(key+Vector2.LEFT*30.,key,Color("ff394c"),3.,true)
	ui._collision_mark(key)
	ui._text("Too steep",key+Vector2(16,6),18,IVORY,false,false,TYPE)
	ui._text("The path ends at the first hit or U-turn.",c+Vector2(132,314),18,PALE,true,false,TYPE)


static func _guide_row(ui: Canvas, c: Vector2,y: float,row: Array):
	ui._text(row[0],c+Vector2(-362,y),22,EMBER)
	ui._text(row[1],c+Vector2(-113,y-1),20,IVORY,false,false,TYPE)


static func settings(ui: Canvas):
	ui._shade()
	var c := ui.size*.5
	ui._text("Settings",c+Vector2(0,-263),48,IVORY,true,false,HEADLINE)
	var target: int = Duel.ROUND_TARGETS[ui.book.goal]
	var options := [
		["ROUND TARGET","%d KOs"%target if target>0 else "Endless"],
		["RIVALS",DIFFICULTY[ui.book.challenge]],
		["AIM ASSIST","On" if ui.book.assist else "Off"],
		["MOVEMENT & PATHS","Adjust"],
		["AUTO PAN","On" if ui.book.tracking else "Off"],
		["SWING CAMERA",Chase.VIEW_NAMES[ui.book.swing_view]],
		["LOOK SENSITIVITY","%d%%"%roundi(ui.book.sensitivity*100)],
		["KEYBINDINGS","Adjust"],
		["SOUND","Off" if ui.book.muted else "On"],
		["MUSIC","On" if ui.book.music else "Off"],
		["FULLSCREEN","On" if ui.book.fullscreen else "Off"],
		["RENDER QUALITY",Display.LABELS[ui.book.quality]],
	]
	var spacing := 35.
	if ui.session._grove.practice:
		options = options.slice(2)
		spacing = 42.
	for i in options.size():
		_row(ui,options[i][0],c+Vector2(-222,-210+i*spacing),462,options[i][1],22,spacing)
	var tip := ""
	if ui._items[ui._selected]=="quality":
		tip = ["Matches 3D detail to your display size.","Fewer effects and no motion blur for smoother play.","Renders at full resolution. Best on a fast GPU."][ui.book.quality]
	elif ui._items[ui._selected]=="movement":
		tip = "Tune running jumps, air control, braking, climbing and paths."
	elif ui._items[ui._selected]=="swing_view":
		tip = ["Shift the view into turns with a steady horizon.",
			"Lean the horizon slightly into turns.","Turn the view a little ahead of your swing."][ui.book.swing_view]
	elif ui._items[ui._selected]=="camera":
		tip = "Follow your path when you stop moving the camera."
	elif ui._items[ui._selected]=="bindings":
		tip = "Rebind free look, quick cast, air brake and dive."
	elif ui.session._grove.practice:
		tip = "Changes last until you close High Canyon."
	elif ui._caller==Page.PAUSE:
		tip = "Round target and rivals apply to the next round."
	ui._text(tip,c+Vector2(0,218),17,PALE,true,false,TYPE)
	_row(ui,"BACK",c+Vector2(-222,262),215)


static func bindings(ui: Canvas):
	ui._shade()
	var c := ui.size*.5
	ui._text("Keybindings",c+Vector2(0,-228),48,IVORY,true,false,HEADLINE)
	ui._text("Select an action and press a key. Changes apply immediately.",
			c+Vector2(0,-186),19,PALE,true,false,TYPE)
	var rows := [
		["FREE LOOK","Look around without turning or steering."],
		["QUICK CAST","Hold and tap a direction to grab or switch branches."],
		["AIR BRAKE","Hold to slow a swing or glide through the air."],
		["DIVE","Hold in freefall to pick up speed."],
	]
	for i in rows.size():
		var key := ui._items[i]
		var value := "Press a key…" if ui._binding==key else ArenaKeys.label(ui.book.bindings.get(key))
		_row(ui,rows[i][0],c+Vector2(-222,-133+i*74),462,value,24,45.)
		ui._text(rows[i][1],c+Vector2(-222,-95+i*74),18,PALE,false,false,TYPE)
	var tip := "Choose another action’s key to swap the two."
	if ui._binding!="":
		tip = "Use an unused letter, number, Ctrl or "+OS.get_keycode_string(KEY_ALT)+". Esc cancels."
		if ui._key_error:
			tip = "Key unavailable. "+tip
	ui._text(tip,c+Vector2(0,165),18,EMBER if ui._binding!="" else MINT,true,false,TYPE)
	_row(ui,"BACK",c+Vector2(-222,219),153,"",23)
	_row(ui,"RESET DEFAULTS",c+Vector2(42,219),201,"",23)


static func movement(ui: Canvas):
	ui._shade()
	var c := ui.size*.5
	ui._text("Movement & paths",c+Vector2(0,-275),46,IVORY,true,false,HEADLINE)
	var help := "Use the D-pad to adjust." if ui._using_pad() else "Drag a slider or use the left and right keys."
	ui._text(help+" Changes apply immediately.",c+Vector2(0,-236),18,PALE,true,false,TYPE)
	var y := -199.
	for key: String in Tuning.KNOBS:
		var spec: Array = Tuning.KNOBS[key]
		var selected := ui._boxes.size()==ui._selected
		if key in ["jump_height","path_time"]:
			ui.draw_line(c+Vector2(-270.,y-13.),c+Vector2(270.,y-13.),Color(PALE,.28),1.,true)
			y += 10.
		var p := c+Vector2(0,y)
		_row(ui,spec[Tuning.TITLE],p+Vector2(-266,0),548,"",21,36.)
		var value: Variant = ui.book.tuning.get(key)
		if value is bool:
			var color := Color(MINT,1. if value else .24)
			ui.draw_arc(p+Vector2.DOWN*139.,146.,-PI*.5-.4,-PI*.5+.4,24,color,3.,true)
			ui.draw_circle(p+Vector2(62,7),6.,color,false,2.5,true)
			ui._pill(Rect2(p+Vector2(118,-10),Vector2(42,20)),MINT if value else DARK.lerp(PALE,.34))
			ui.draw_circle(p+Vector2(150 if value else 128,0),7.,DARK if value else IVORY,true,-1.,true)
		else:
			var progress := inverse_lerp(spec[Tuning.LOW],spec[Tuning.HIGH],value)
			var left := p+Vector2.RIGHT*SLIDER_START
			var right := p+Vector2.RIGHT*SLIDER_END
			var handle := left.lerp(right,progress)
			var color := IVORY if selected else MINT
			ui.draw_line(left,right,Color(IVORY,.24),3.,true)
			ui.draw_line(left,handle,color,3.,true)
			ui.draw_circle(handle,7. if selected else 5.,color,true,-1.,true)
			for side: float in [-1.,1.]:
				var at := (left if side<0. else right)+Vector2.RIGHT*side*STEP_GAP
				var ink := Color(IVORY,.36) if (progress==.0 and side<0.) or (progress==1. and side>0.) else IVORY
				ui.draw_line(at+Vector2.LEFT*6.,at+Vector2.RIGHT*6.,ink,2.,true)
				if side>0.:
					ui.draw_line(at+Vector2.UP*6.,at+Vector2.DOWN*6.,ink,2.,true)
		ui._text(ui.book.tuning.label(key),p+Vector2(221,7),20,IVORY,true,false,TYPE)
		y += 36.
	var item := ui._items[ui._selected]
	var tip := "Return to Settings." if item=="back" else "Restore all movement and path settings."
	if item in Tuning.KNOBS:
		tip = Tuning.KNOBS[item][Tuning.TIP]
	ui._text(tip,c+Vector2(0,219),18,MINT,true,false,TYPE)
	_row(ui,"BACK",c+Vector2(-266,270),153,"",23)
	_row(ui,"RESET DEFAULTS",c+Vector2(79,270),201,"",23)


static func result(ui: Canvas):
	ui._edge()
	var c := Vector2(ui.size.x*.088,ui.size.y*.5)
	var label: String = "Victory" if ui.session.winner==0 else TEAM[ui.session.winner]+" wins"
	ui._text(label,c+Vector2(0,-172),48,IVORY,false,false,HEADLINE)
	ui._ranking(c+Vector2(0,-98))
	_row(ui,"REMATCH",c+Vector2(16,164),272)
	_row(ui,"MAIN MENU",c+Vector2(16,215),272)
