extends RefCounted

const Canvas := preload("res://scripts/field_hints.gd")
const Duel := Canvas.Duel
const Arsenal := Duel.Arsenal
const WEAPONS := ["AUTO RIFLE","LASER RIFLE","SWORD"]
const IVORY := Canvas.IVORY
const MINT := Canvas.MINT
const PALE := Canvas.PALE
const INK := Canvas.INK
const EMBER := Canvas.EMBER
const RED := Canvas.RED
const BLUE := Color("83e7ff")
const ICONS := [
	[Vector2(0,9),Vector2(19,9),Vector2(21,6),Vector2(28,6),Vector2(29,3),Vector2(39,3),
		Vector2(40,6),Vector2(59,6),Vector2(60,3),Vector2(62,3),Vector2(62,9),Vector2(76,9),
		Vector2(76,8),Vector2(81,8),Vector2(81,13),Vector2(76,13),Vector2(76,12),Vector2(62,12),
		Vector2(62,14),Vector2(42,14),Vector2(45,23),Vector2(38,25),Vector2(34,15),
		Vector2(27,15),Vector2(24,23),Vector2(19,23),Vector2(21,14),Vector2(12,14),Vector2(0,21)],
	[Vector2(1,6),Vector2(14,6),Vector2(17,3),Vector2(38,3),Vector2(43,7),Vector2(64,7),
		Vector2(68,3),Vector2(79,3),Vector2(79,20),Vector2(68,20),Vector2(64,16),Vector2(45,16),
		Vector2(41,20),Vector2(34,20),Vector2(32,16),Vector2(24,16),Vector2(22,23),
		Vector2(16,23),Vector2(18,16),Vector2(12,16),Vector2(1,20)],
	[Vector2(0,15),Vector2(17,15),Vector2(14,7),Vector2(18,7),Vector2(21,11),Vector2(61,6),
		Vector2(81,0),Vector2(74,9),Vector2(62,14),Vector2(23,18),Vector2(24,22),Vector2(20,25),
		Vector2(17,19),Vector2(0,20)]
]


static func _icon(ui: Canvas, at: Vector2, weapon: int, tint: Color):
	ui.draw_set_transform(at)
	ui.draw_colored_polygon(PackedVector2Array(ICONS[weapon]),tint)
	match weapon:
		Arsenal.Weapon.RIFLE:
			ui.draw_rect(Rect2(25,9,9,3),INK)
			for i in 5:
				ui.draw_rect(Rect2(42+4*i,9,2,2),INK)
		Arsenal.Weapon.LASER:
			ui.draw_rect(Rect2(17,7,19,6),INK)
			ui.draw_rect(Rect2(19,9,15,2),BLUE)
			ui.draw_rect(Rect2(73,3,3,17),INK)
			for i in 4:
				ui.draw_line(Vector2(47+4*i,9),Vector2(45+4*i,14),INK,2.,true)
		Arsenal.Weapon.SWORD:
			ui.draw_line(Vector2(22,15),Vector2(66,10),INK,1.6,true)
			for i in 3:
				ui.draw_line(Vector2(6+4*i,15),Vector2(4+4*i,19),INK,1.6,true)
	ui.draw_set_transform(Vector2.ZERO)


static func _panel(ui: Canvas, at: Vector2, width: float, left: bool):
	var cut := 15.
	var flat := width-cut if left else cut
	var edge := width if left else .0
	var side := .0 if left else width
	ui.draw_colored_polygon(PackedVector2Array([at+Vector2(side,0),at+Vector2(flat,0),
			at+Vector2(edge,cut),at+Vector2(edge,71),at+Vector2(side,71)]),Color(INK,.86))


static func _meter(ui: Canvas, at: Vector2, width: float, count: int, level: float, tint: Color):
	var step := width/count
	var filled := clampf(level,.0,1.)*count
	for i in count:
		var corner := at+Vector2.RIGHT*step*i
		var w := step-(2. if count<20 else 1.5)
		ui.draw_rect(Rect2(corner,Vector2(w,7)),Color(PALE,.2))
		if filled>i:
			ui.draw_rect(Rect2(corner,Vector2(w*minf(1.,filled-i),7)),tint)


static func _health(ui: Canvas, hero: Duel.Climber, at: Vector2):
	var kit := hero.kit
	var health := kit.hp/100.
	var critical := health<=.25
	var tint := (RED if critical else EMBER) if health<=.5 else MINT
	if kit.hit_left>.0:
		tint = tint.lerp(RED,kit.hit_left*2.5)
	_panel(ui,at,268.,true)
	ui.draw_rect(Rect2(at+Vector2(15,23),Vector2(20,7)),tint)
	ui.draw_rect(Rect2(at+Vector2(21.5,16.5),Vector2(7,20)),tint)
	ui._text(str(ceili(kit.hp)),at+Vector2(43,39),36,RED if critical else IVORY,false,false,Canvas.HEADLINE)
	ui._text("HP",at+Vector2(111,38),18,tint)
	var velocity := hero.velocity.length()
	var speed_ink := EMBER if velocity>=Duel.LETHAL_SPEED else IVORY
	ui.draw_line(at+Vector2(138,14),at+Vector2(138,40),Color(PALE,.29))
	ui._text(str(roundi(velocity)),at+Vector2(161,38),30,speed_ink,true)
	ui._text("M/S",at+Vector2(181,37),17,speed_ink)
	_meter(ui,at+Vector2(15,51),190.,5,health,tint)
	var dash := clampf(1.-hero.dash_cooldown/hero.DASH_PERIOD,.0,1.)
	var boost := MINT if dash==1. else PALE
	ui._text("DASH",at+Vector2(234,39),17,boost,true)
	for i in 2:
		var tip := at+Vector2(231+i*10,17)
		ui.draw_polyline(PackedVector2Array([tip+Vector2(-5,-5),tip,tip+Vector2(-5,5)]),boost,2.,true)
	_meter(ui,at+Vector2(215,51),40.,1,dash,boost)
	if hero.protection>.0:
		ui._text("SHIELDED    %.1f s"%hero.protection,at+Vector2(1,-12),19,MINT,false,true)
	elif ui._trace.returning:
		var turn := "TURN IN  %d m"%ceili(ui._trace.turn_distance) if ui._trace.turn_distance>.0 else "TURNING"
		ui._text(turn,at+Vector2(1,-12),19,MINT,false,true)


static func _blade_state(kit: Arsenal) -> String:
	if kit.guarding:
		return "GUARD"
	match kit.sword_phase:
		Arsenal.Phase.READY: return "RAISING"
		Arsenal.Phase.WINDUP: return "WINDUP"
		Arsenal.Phase.ACTIVE: return "HEAVY" if kit.heavy else "SLASH"
		Arsenal.Phase.RECOVERY: return "RECOVER"
	return "READY"


static func _weapon(ui: Canvas, hero: Duel.Climber, at: Vector2):
	var kit := hero.kit
	var changing := kit.switch_left>.0
	var draw_time := Arsenal.SWITCH_TIME*.5
	var weapon := kit.pending if changing and kit.switch_left<=draw_time else kit.weapon
	var pad := ui._using_pad()
	var prompt := ""
	var status := PALE
	var level := 1.
	var tint := IVORY
	var divisions := 1
	_panel(ui,at,248.,false)
	match weapon:
		Arsenal.Weapon.RIFLE:
			divisions = Arsenal.CAPACITY
			level = float(kit.loaded)/Arsenal.CAPACITY
			tint = IVORY if kit.loaded>6 else (EMBER if kit.loaded else RED)
			ui._text(str(kit.loaded),at+Vector2(154,40),39,tint,true,false,Canvas.HEADLINE)
			ui.draw_line(at+Vector2(184,39),at+Vector2(192,15),PALE,2.,true)
			ui._text(str(kit.reserve),at+Vector2(214,39),26,RED if not kit.reserve else PALE,true)
			if not kit.reserve:
				prompt = "NO RESERVE" if kit.loaded else "Out of ammo"
				status = EMBER if kit.loaded else RED
			elif kit.loaded<=6:
				var key := ui._key("reload",pad)
				var supported := hero.grounded and not hero.hooked and hero.grip.mode==Canvas.Grip.FREE
				var how := key+"  RELOAD" if supported else "LAND TO RELOAD"
				prompt = ("LOW" if kit.loaded else "EMPTY")+"    "+how
				status = tint
		Arsenal.Weapon.LASER:
			divisions = 4
			level = kit.charge
			tint = RED if kit.locked else (EMBER if level<=.2 else BLUE)
			ui._text("%d%%"%floori(level*100.+.00001),at+Vector2(184,40),34,tint,true,false,Canvas.HEADLINE)
			if kit.locked:
				prompt = "LOCKED    RECHARGING"
				status = RED
			elif kit.wants_fire() and not kit.beam and level>=1.:
				prompt = "RELEASE  "+ui._key("fire",pad)+"  TO REARM"
				status = MINT
			elif level<=.2:
				prompt = "LOW CHARGE"
				status = EMBER
		Arsenal.Weapon.SWORD:
			tint = MINT if kit.guarding else EMBER
			ui._text(_blade_state(kit),at+Vector2(178,39),24,tint,true)
			if kit.sword_phase==Arsenal.Phase.READY:
				level = kit.phase_time/.35
			elif kit.sword_phase==Arsenal.Phase.RECOVERY:
				level = kit.phase_time/(.45 if kit.heavy else .24)
	var offset := 1.-smoothstep(.0,1.,absf(kit.switch_left/draw_time-1.))
	var color := BLUE if weapon==Arsenal.Weapon.LASER else IVORY
	_icon(ui,at+Vector2(23,7+offset*8.),weapon,Color(color,1.-offset*.88))
	ui._text(WEAPONS[weapon],at+Vector2(63,47),17,PALE,true)
	_meter(ui,at+Vector2(15,53),220.,divisions,level,tint)
	var progress := -.1
	if changing:
		prompt = "DRAWING   "+WEAPONS[kit.pending]
		progress = 1.-kit.switch_left/Arsenal.SWITCH_TIME
	elif kit.reload_left>.0:
		prompt = "RELOADING   %.1f s"%kit.reload_left
		progress = 1.-kit.reload_left/kit.reload_duration
	if progress>=.0:
		status = MINT
		var start := at+Vector2(15,-4)
		ui.draw_line(start,start+Vector2.RIGHT*219.,INK,6.)
		ui.draw_line(start,start+Vector2.RIGHT*219.*progress,MINT,3.)
	if prompt!="":
		ui._text(prompt,at+Vector2(124,-13),22,status,true,true)
	elif not ui.session.started:
		var blade := weapon==Arsenal.Weapon.SWORD
		var primary := ui._key("fire",pad)+("   SLASH" if blade else "   FIRE")
		var secondary := ui._key("aim",pad)+("   GUARD" if blade else "   AIM")
		ui._text(primary+"       "+secondary,at+Vector2(124,-13),18,IVORY,true,true)


static func draw(ui: Canvas, hero: Duel.Climber):
	var base := ui.size.y-101.
	_health(ui,hero,Vector2(37,base))
	_weapon(ui,hero,Vector2(ui.size.x-285,base))
