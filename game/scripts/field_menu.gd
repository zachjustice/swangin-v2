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
const MODES := {
	"explore":["Explore","Roam solo without weapons."],
	"trial":["Time Trial","Collect every coin in any order."],
	"combat":["Practice Combat","Train against armed rivals."]
}
const ARSENAL := {
	"fire":"FIRE  /  SLASH", "aim":"AIM  /  GUARD", "reload":"RELOAD",
	"rifle":"RIFLE", "laser":"LASER", "sword":"SWORD", "previous":"PREVIOUS WEAPON",
	"next":"CYCLE FORWARD", "reverse":"CYCLE BACK"
}
const MOVEMENT := {
	"grapple":"GRAPPLE", "grapple_alt":"SECOND GRAPPLE KEY", "quick_cast":"QUICK CAST",
	"high_cast":"CAST HIGH", "reel_in":"REEL IN", "reel_out":"REEL OUT", "jump":"JUMP",
	"sprint":"DASH  /  SPRINT", "brake":"AIR BRAKE", "dive":"DIVE", "free_look":"FREE LOOK",
	"recall":"RESET"
}
const FIXED_PAD := {"quick_cast":"View + RB","reel_in":"View + X","reel_out":"View + B","recall":"View + Y"}


static func _row(ui: Canvas, label: String, p: Vector2, width: float, value := "", px := 26, h := 49.):
	var i := ui._boxes.size()
	var selected := i==ui._selected
	var pressed := i==ui._choice
	var box := Rect2(p+Vector2(-23,-h*.5),Vector2(width+32,h-1))
	ui._boxes.append(box)
	var choice := ui.page in [Page.TITLE,Page.MAPS,Page.PAUSE,Page.FINISH]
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
	var labels := []
	for mode in MODES:
		labels.append(MODES[mode][0].to_upper())
	labels.append_array(["HOW TO PLAY","SETTINGS","QUIT"])
	for i in labels.size():
		var p := center+Vector2(-139,-20+45*i+(10 if i>=3 else 0))
		_row(ui,labels[i],p,292,"",27,45.)
	_animal_picker(ui)
	if ui.book.knockouts:
		var record := "%d  KOs       %d  WINS       %d  BEST STREAK"%[ui.book.knockouts,ui.book.wins,ui.book.best]
		ui._text(record,Vector2(center.x,ui.size.y-53),18,IVORY,true,true)


static func maps(ui: Canvas):
	ui._edge()
	var center := Vector2(ui.size.x*.25,ui.size.y*.5)
	var mode: Array = MODES[ui.session.mode]
	ui._text(mode[0],center+Vector2(0,-113),52,IVORY,true,false,HEADLINE)
	ui._text(mode[1],center+Vector2(0,-72),23,PALE,true,false,TYPE)
	var labels := {"sunreach":"SUNREACH","canyon":"HIGH CANYON","back":"BACK"}
	for item in ui._items:
		var y := 117 if item=="back" else -8+ui._boxes.size()*52
		_row(ui,labels[item],center+Vector2(-139,y),292,"",27,49.)


static func pause(ui: Canvas):
	ui._edge()
	var start := Vector2(ui.size.x*.099,ui.size.y*.5)
	ui._text("Paused",start+Vector2(-5,-153),52,IVORY,false,false,HEADLINE)
	var retry := "RESET ROOM" if ui.session._grove.practice else "RESTART ARENA"
	if ui.session.trial:
		retry = "RETRY"
	for i in 6:
		_row(ui,["RESUME",retry,"HOW TO PLAY","SETTINGS","MAIN MENU","QUIT GAME"][i],start+Vector2(0,-87+i*48),322,"",24,48)


static func guide(ui: Canvas):
	ui._shade()
	var c := ui.size*.5
	var pad := ui._using_pad()
	var keys := ui.book.bindings
	var cast := keys.name_for("quick_cast").to_upper()+" + "
	var fire := keys.name_for("fire",pad).to_upper()
	var grapple_key := keys.name_for("grapple",pad).to_upper()
	var reset := "VIEW + Y" if pad else keys.name_for("recall").to_upper()
	var target: int = ui.session.target if ui._caller==Page.PAUSE else Duel.ROUND_TARGETS[ui.book.goal]
	var rule := "Most KOs leads." if target==0 else "First to %d KOs wins."%target
	ui._text("How to play",c+Vector2(0,-278),46,IVORY,true,false,HEADLINE)
	var intro := rule+" Start with 100 HP. Health and ammunition reset when you respawn."
	if ui._caller==Page.TITLE:
		intro = "Explore either map, race for coins in Time Trial or practise combat in High Canyon."
	elif ui.session.trial:
		intro = "Collect every gold coin in any order. The clock stops when you pick up the last one."
	elif ui.session._grove.solo:
		intro = "Run the limbs of Sunreach. Swing through the hollow or head past the leaves and turn back."
	elif ui.session._grove.practice:
		intro = "Chain the hanging blocks or run up a canyon wall. Hold forward to climb over the rim."
	ui._text(intro,c+Vector2(0,-232),22,IVORY,true,false,TYPE)
	var weapons := _pair(keys,"rifle","laser",pad)+"  /  "+keys.name_for("sword",pad).to_upper()
	var change := _pair(keys,"next","previous",pad)
	if pad:
		weapons = weapons.replace("D-PAD ","").replace("LEFT","←").replace("UP","↑").replace("RIGHT","→")
		if weapons=="←  /  ↑  /  →":
			weapons = "D-PAD   ←   ↑   →"
	elif keys.keys.next==ArenaKeys.ACTIONS.next and keys.keys.reverse==ArenaKeys.ACTIONS.reverse:
		change = "WHEEL  /  "+keys.name_for("previous").to_upper()
	var combat := [
		[fire,"Hold to fire. Tap for a diagonal cut."],
		["HOLD "+fire,"Raise the sword for a heavy strike."],
		[keys.name_for("aim",pad),"Aim a rifle or guard against frontal cuts."],
		[weapons,"Draw rifle, laser or sword."],
		[change,"Cycle weapons or draw the previous one."],
		[keys.name_for("reload",pad),"Reload on foot. Leaping or casting cancels."],
		["LASER","An empty cell locks for five seconds."],
		["COVER","Wood stops attacks. Leaves let them pass."],
		["RAM AT 10+ M/S","Hit a rival more than 0.5 m/s slower."],
		["SHIELD","Lasts two seconds or until you attack."],
		["VIEW" if pad else "TAB","Hold to see the standings."],
		[("HOLD " if pad else "")+reset,"Reset this room." if ui.session._grove.practice else "Respawn. This counts as a death."]
	]
	var motion := [
		["LEFT STICK" if pad else "W A S D","Run, climb or steer in the air."],
		[keys.name_for("sprint",pad),"Press to dash. Hold to sprint."],
		[keys.name_for("jump",pad),"Jump twice. Grappling restores an air jump."],
		[grapple_key if pad else _pair(keys,"grapple","grapple_alt",false),"Hold to swing. Release to coast."],
		[_pair(keys,"brake","dive",pad),"Hold to brake or dive."],
		["ON A LEDGE","Up pulls you over. Down lets go."]
	]
	if pad:
		motion.append_array([
			["VIEW + RB","Hold RB for a forward quick cast."],
			["KEEP RB HELD","Tilt the left stick again to switch anchors."],
			["VIEW + X  /  B","Reel in or let out the rope."],
			["RIGHT STICK","Aim. Turn with a rifle raised to fire behind."],
			[keys.name_for("free_look",true),"Tap to recenter. Hold for free look."],
			["MENU  /  B","Pause or resume. B goes back."]
		])
	else:
		motion.append_array([
			[cast+"W A S D","Tap a direction to cast or transfer."],
			[cast+_pair(keys,"reel_in","reel_out",false),"Cast diagonally left or right."],
			[cast+_pair(keys,"high_cast","grapple",false),"Reach higher or recover from a fall."],
			[_pair(keys,"reel_in","reel_out",false),"Reel in or out. Use the wheel on a quick cast."],
			["C  /  "+keys.name_for("free_look"),"Tap C to recenter. Hold free look to turn."],
			["C + 1  /  2  /  3","Choose a swing camera."]
		])
	if ui.session.peaceful and pad:
		motion[9][1] = "Aim your grapple or turn to look back."
	if ui.session.trial:
		_guide_column(ui,c+Vector2(-576,-184),"TIME TRIAL",[
			["COUNTDOWN","Start moving when the countdown ends."],
			["GOLD COINS","Swing close to collect them."],
			["SHORTCUTS","Skip ahead and circle back at any time."],
			["GOLD ARROW","Find the nearest coin when it leaves view."],
			["FALLS","Keep your coins while the clock runs."],
			["PAUSE","Freeze the clock or countdown."],
			["RETRY","Start over with all coins restored."],
			["RECORD","Beat your best finish on this map."]
		])
	elif ui.session._grove.solo:
		_guide_column(ui,c+Vector2(-576,-184),"SUNREACH",[
			["THE FORK","Start on the broad limb facing the gap."],
			["MINT BRACKETS","Hold the grapple to catch that spot."],
			["ON THE RISE","Watch the rope turn amber as you rise."],
			["TRANSFER","Tilt again while holding RB." if pad else "Keep "+keys.name_for("quick_cast").to_upper()+" held and tap W again."],
			["LAND RUNNING","Steer along the grain as you touch down."],
			["CLIMB","Reel in below a high limb."],
			["GOLD CHEVRONS","Catch the bark and climb."],
			["TURN BACK","Look through the crown for an opening."],
			["BELOW THE TREE","Aim up and recast before the clouds."],
			[("HOLD " if pad else "")+reset,"Return to the starting limb."]
		])
	elif ui._caller==Page.PAUSE and ui.session.peaceful:
		_guide_column(ui,c+Vector2(-576,-184),"HIGH CANYON",[
			["CROSSING","Grapple a hanging block to swing across."],
			["TRANSFER","Release on the rise and cast again."],
			["LANDING","Jump on the rise to reach a pad."],
			["CLIMB","Hold forward to climb over the rim."],
			[("HOLD " if pad else "")+reset,"Return to the starting platform."]
		])
	else:
		_guide_column(ui,c+Vector2(-576,-184),"COMBAT",combat)
	_guide_column(ui,c+Vector2(18,-184),"MOVEMENT",motion)
	var tip := "Aim behind you on a swing to shoot without steering. The mint brackets mark your target anchor."
	if ui.session._grove.solo:
		tip = "Press "+grapple_key+" toward visible wood. Any solid branch can take a grapple."
	elif ui.session._grove.practice:
		tip = "Release "+grapple_key+" on the rise. Press it again to catch the next block."
	ui._text(tip,c+Vector2(0,239),21,MINT,true,false,TYPE)
	_row(ui,"BACK",c+Vector2(-548,296),205)
	var key := c+Vector2(-238,294)
	ui.draw_line(key+Vector2.LEFT*14.,key+Vector2.RIGHT*14.,MINT,3.,true)
	ui.draw_polyline(PackedVector2Array([key+Vector2(-3,-6),key+Vector2(5,0),key+Vector2(-3,6)]),MINT,3.,true)
	ui._text("Every %d m"%SwingTrace.MARK_SPACING,key+Vector2(24,6),18,IVORY,false,false,TYPE)
	key.x += 170.
	ui.draw_line(key+Vector2.LEFT*30.,key+Vector2.LEFT*6.,MINT,3.,true)
	ui.draw_circle(key,6.,MINT,false,2.5,true)
	ui._text("Walkable",key+Vector2(16,6),18,IVORY,false,false,TYPE)
	key.x += 157.
	ui.draw_line(key+Vector2.LEFT*30.,key,Color("ff394c"),3.,true)
	ui._collision_mark(key)
	ui._text("Too steep",key+Vector2(16,6),18,IVORY,false,false,TYPE)
	var menu := "The path ends at first contact or a U-turn." if pad else "Esc pauses. M mutes. F11 toggles fullscreen."
	ui._text(menu,c+Vector2(394,300),17,PALE,true,false,TYPE)


static func _pair(keys: ArenaKeys, left: String, right: String, pad: bool) -> String:
	return (keys.name_for(left,pad)+"  /  "+keys.name_for(right,pad)).to_upper()


static func _guide_column(ui: Canvas, at: Vector2, title_text: String, rows: Array):
	ui._text(title_text,at,22,MINT)
	ui.draw_line(at+Vector2(0,13),at+Vector2(555,13),Color(PALE,.28))
	for i in rows.size():
		var row := at+Vector2(0,43+31*i)
		var key: String = rows[i][0].to_upper()
		var words: String = rows[i][1]
		var px := 21
		while px>12 and Canvas.DISPLAY.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>180.:
			px -= 1
		ui._text(key,row,px,EMBER)
		px = 19
		while px>15 and TYPE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>367.:
			px -= 1
		ui._text(words,row+Vector2(188,0),px,IVORY,false,false,TYPE)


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
		["CONTROLS","Rebind"],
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
	if ui._items[ui._selected]=="assist":
		tip = "Guide grapple casts and ease the right stick near visible rivals."
		if ui._caller==Page.PAUSE and ui.session.peaceful:
			tip = "Guide grapple casts toward nearby anchors."
	elif ui._items[ui._selected]=="quality":
		tip = ["Matches 3D detail to your display size.","Fewer effects and no motion blur for smoother play.","Renders at full resolution. Best on a fast GPU."][ui.book.quality]
	elif ui._items[ui._selected]=="movement":
		tip = "Tune running jumps, air control, braking, climbing and paths."
	elif ui._items[ui._selected]=="swing_view":
		tip = ["Shift the view into turns with a steady horizon.",
			"Lean the horizon slightly into turns.","Turn the view a little ahead of your swing."][ui.book.swing_view]
	elif ui._items[ui._selected]=="camera":
		tip = "Follow your path when you stop moving the camera."
	elif ui._items[ui._selected]=="bindings":
		tip = "Change keyboard, mouse and controller bindings."
	elif ui._caller==Page.PAUSE and ui.session._grove.practice:
		tip = "Changes last until you leave "+ui.session._grove.title+"."
	elif ui._caller==Page.PAUSE:
		tip = "Round target and rivals apply to the next round."
	ui._text(tip,c+Vector2(0,218),17,PALE,true,false,TYPE)
	_row(ui,"BACK",c+Vector2(-222,262),215)


static func bindings(ui: Canvas):
	ui._shade()
	var c := ui.size*.5
	ui._text("Controls",c+Vector2(0,-267),48,IVORY,true,false,HEADLINE)
	ui._text("Choose an action, then press a key, mouse button or controller button.",
			c+Vector2(0,-228),20,PALE,true,false,TYPE)
	var keys := ui.book.bindings
	for column in 2:
		var head := c+Vector2(-491+524*column,-183)
		ui._text("ARSENAL" if column==0 else "MOVEMENT",head,18,MINT)
		ui._text("KEY / MOUSE",head+Vector2(267,0),17,PALE,true)
		ui._text("CONTROLLER",head+Vector2(404,0),17,PALE,true)
		ui.draw_line(head+Vector2(0,11),head+Vector2(462,11),Color(PALE,.35))
	for i in ARSENAL.size()+MOVEMENT.size():
		var action := ui._items[i]
		var arms := action in ARSENAL
		var row := i if arms else i-ARSENAL.size()
		var position := c+Vector2(-491 if arms else 33,-148+32*row)
		_row(ui,ARSENAL[action] if arms else MOVEMENT[action],position,462,"",21,32.)
		if ui._binding==action:
			ui._text("Waiting for input…",position+Vector2(334,7),19,IVORY,true,false,TYPE)
			continue
		var pad: String = keys.name_for(action,true) if action in ArenaKeys.PAD else FIXED_PAD.get(action,"–")
		ui._text(keys.name_for(action),position+Vector2(267,7),19,IVORY,true,false,TYPE)
		ui._text(pad,position+Vector2(404,7),19,IVORY if action in ArenaKeys.PAD else PALE,true,false,TYPE)
	var tip := "Selecting an occupied input swaps the two actions. View combinations stay fixed."
	if ui._binding!="":
		tip = "Esc or Menu cancels. The wheel only works for weapon changes and reload."
		if ui._key_error:
			tip = "Input unavailable. "+tip
	ui._text(tip,c+Vector2(0,252),18,EMBER if ui._binding!="" else MINT,true,false,TYPE)
	_row(ui,"BACK",c+Vector2(-225,301),153,"",23)
	_row(ui,"RESET DEFAULTS",c+Vector2(42,301),201,"",23)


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
	var c := Vector2(ui.size.x*.057,ui.size.y*.5)
	if ui.session.trial:
		var trial := ui.session.trial
		if ui.age<.8:
			var phase := smoothstep(.0,.8,ui.age)
			for i in 20:
				var ray := Vector2.from_angle(i*TAU/20.)
				var spark := ui.size*Vector2(.71,.46)+ray*lerpf(50.,175.+float(i%3)*25.,phase)
				ui.draw_line(spark,spark+ray*12.,Color(EMBER,1.-phase),4.,true)
		ui._text(ui.session._grove.title.to_upper(),c+Vector2(0,-175),23,MINT)
		ui._text("Course complete",c+Vector2(0,-112),52,IVORY,false,false,HEADLINE)
		ui._text(Canvas.clock(trial.elapsed),c+Vector2(0,-26),68,EMBER,false,false,HEADLINE)
		ui._text("PERSONAL BEST     "+ui.record(),c+Vector2(0,21),25,IVORY)
		_row(ui,"RETRY",c+Vector2(16,107),272)
		_row(ui,"RETURN TO MENU",c+Vector2(16,159),272)
		return
	var label: String = "Victory" if ui.session.winner==0 else TEAM[ui.session.winner]+" wins"
	ui._text(label,c+Vector2(0,-172),48,IVORY,false,false,HEADLINE)
	ui._ranking(c+Vector2(0,-98))
	_row(ui,"REMATCH",c+Vector2(16,164),272)
	_row(ui,"MAIN MENU",c+Vector2(16,215),272)
