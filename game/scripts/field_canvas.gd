extends Control

signal action(id: String)
signal recenter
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
const BOARD_HALF := 292.
const SLIDER_START := -57.
const SLIDER_END := 129.
const STEP_GAP := 27.

enum Page { TITLE, PLAY, PAUSE, GUIDE, OPTIONS, MOVEMENT, BINDINGS, FINISH, MAPS }
var page := Page.TITLE
var session: Duel
var _hero: Explorer
var _trace: SwingTrace
var controller
var book: Logbook
var elapsed := 0.
var _caller := Page.TITLE
var _items: Array[String] = []
var _boxes: Array[Rect2] = []
var _selected := 0
var _choice := -1
var _animal_hover := 0
var _animal_pressed := 0
var _binding := ""
var _key_error := false
var _view_held := false
var _notice := ""
var _color := IVORY
var _notice_time := 0.
var _show_scores := false
var _flash := .0
var _award := .0
var _headshot_offset := Vector2.ZERO
var _jump_flash := .0
var _jump_visible := .0
var _jump_ready := true
var _score_ink := 1.
var _grapple_hint := 1.
var _dash_hint := 1.
var _quick_casts := 0
var _learned_switch := false
var _aim_hint := 0.
var _recover_time := .0
var _return_pad := -1
var _ko_feed := []


func _text(words: String, pos: Vector2, px: int, color := IVORY, center := false, shadow := false, font: Font = DISPLAY):
	if center:
		pos.x -= font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	pos = pos.round()
	if shadow:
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


static func clock(seconds: float) -> String:
	var ticks := roundi(seconds*100.)
	return "%d:%02d.%02d"%[floori(ticks/6000.),floori(ticks/100.)%60,ticks%100]


func record() -> String:
	var best: float = book.records.get(session._grove.title,.0)
	return clock(best) if best>.0 else "–:––.––"


func _reset_action() -> String:
	return "reset the room" if session._grove.practice else "respawn"


func _ranking(origin: Vector2):
	var order := [0,1,2,3]
	order.sort_custom(func(a,b): return session.scores[a]>session.scores[b] or (session.scores[a]==session.scores[b] and session.falls[a]<session.falls[b]))
	var fields := ["KOs","DEATHS","ASSISTS","DAMAGE","STREAK","BEST"]
	var columns := [146,218,295,392,486,554]
	_text("RANGER",origin+Vector2(11,-15),18,PALE)
	for i in fields.size():
		_text(fields[i],origin+Vector2(columns[i],-15),17,PALE,true)
	draw_line(origin,origin+Vector2(BOARD_HALF*2.,0),Color(PALE,.37),1.,true)
	for j in order.size():
		var i: int = order[j]
		var row := origin+Vector2(0,32+j*47)
		if i==0:
			draw_rect(Rect2(row-Vector2(4,31),Vector2(BOARD_HALF*2.+8.,45.)),Color(EMBER,.09))
		_diamond(row+Vector2(13,-8),8,session.actors[i].tint)
		var col := EMBER if i==0 else IVORY
		_text(TEAM[i].to_upper(),row+Vector2(31,0),24,col)
		var values := [session.scores[i],session.falls[i],session.assists[i],"%.1f"%session.damage[i],session.chains[i],session.best[i]]
		for k in columns.size():
			_text(str(values[k]),row+Vector2(columns[k],0),24 if k==0 else 22,col,true)
	draw_line(origin+Vector2(0,188),origin+Vector2(BOARD_HALF*2.,188),Color(PALE,.37),1.,true)


func _collision_mark(center: Vector2):
	for outline in [true,false]:
		for side: float in [-1.,1.]:
			var stroke := Vector2(5.,5.*side)
			draw_line(center-stroke,center+stroke,INK if outline else Color("ff394c"),6. if outline else 3.4,true)


func _anchor_marker(p: Vector2,r: float):
	for side: float in [-1.,1.]:
		var tip := p+Vector2.RIGHT*r*side
		var base := tip-Vector2.RIGHT*r*.42*side
		var bracket := PackedVector2Array([base+Vector2.UP*r*.59,tip,base+Vector2.DOWN*r*.59])
		draw_polyline(bracket,Color(INK,.81),4.6,true)
		draw_polyline(bracket,MINT,2.3,true)


static func _warning_pin(above: Vector2,chest: Vector2,window: Vector2) -> Vector2:
	var frame := Rect2(Vector2.ZERO,window)
	if not frame.has_point(above) and not frame.has_point(chest):
		return Vector2.INF
	var y := maxf(above.y,clampf(above.y+18.,89.,110.))
	return Vector2(clampf(above.x,22.,window.x-22.),minf(y,window.y-5.))


func _using_pad() -> bool:
	return controller and controller.using_pad


func _animal_center() -> Vector2:
	var offset := minf(size.y*.44,size.x*.25)
	var bottom := minf(size.y-68.,size.y*.5+size.x*.55)
	return Vector2(size.x*.5+offset,bottom).round()
