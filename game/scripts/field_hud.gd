extends RefCounted

const Canvas := preload("res://scripts/field_hints.gd")
const Canyon := Canvas.Canyon
const Chase := Canvas.Chase
const DARK := Canvas.DARK
const DISPLAY := Canvas.DISPLAY
const Duel := Canvas.Duel
const EMBER := Canvas.EMBER
const Grip := Canvas.Grip
const HEADLINE := Canvas.HEADLINE
const INK := Canvas.INK
const IVORY := Canvas.IVORY
const MINT := Canvas.MINT
const PALE := Canvas.PALE
const PLATE_HALF := Canvas.PLATE_HALF
const RED := Canvas.RED
const TEAM := Canvas.TEAM


static func score_clearance(ui: Canvas) -> float:
	var hero := ui.session.player
	if hero.dead or ui.session.state!=Duel.ACTIVE:
		return 1.
	var camera := ui.session.get_viewport().get_camera_3d()
	var visibility := 1.
	if ui.session.grip_available() and (ui.session.aiming_grip>=0 or ui.session.grip_ready()) and not camera.is_position_behind(ui.session.aim_point):
		var grip := camera.unproject_position(ui.session.aim_point)
		var side := smoothstep(PLATE_HALF,PLATE_HALF+28.,absf(grip.x-ui.size.x*.5))
		visibility = maxf(side,smoothstep(38.,64.,absf(grip.y-42.)))
	for i in range(1,ui.session.actors.size()):
		var rival := ui.session.actors[i]
		if rival.dead or not ui.session.clear_view[i]:
			continue
		var gap := hero.position.distance_to(rival.position)
		var head := rival.position+Vector3.UP*1.76
		if gap>12. or camera.is_position_behind(head):
			continue
		var point := camera.unproject_position(head)
		var across := smoothstep(PLATE_HALF-6.,PLATE_HALF+64.,absf(point.x-ui.size.x*.5))
		var over := smoothstep(39.,109.,absf(point.y-42.))
		visibility = minf(visibility,maxf(maxf(across,over),smoothstep(7.,12.,gap)))
	return visibility


static func reticle(ui: Canvas, c: Vector2):
	var hero := ui.session.player
	var able := ui.session.grip_available()
	var marker := c
	var camera := ui.session.get_viewport().get_camera_3d()
	var face := ui._hero.interpolated_face() if ui.session.state==Duel.ACTIVE else hero.chest()
	var pixel := Vector2.INF
	var margin := .0
	if camera.is_position_in_frustum(face):
		pixel = camera.unproject_position(face)
		margin = pixel.distance_to(camera.unproject_position(face+camera.global_basis.x*.21))
	_air_brake(ui,hero as Duel.Climber,pixel,margin)
	var lock := able and (ui.session.aiming_grip>=0 or ui.session.grip_ready())
	if lock and not camera.is_position_behind(ui.session.aim_point):
		marker = camera.unproject_position(ui.session.aim_point)
		if marker.distance_to(c)>24.:
			ui.draw_circle(c,3.,Color(INK,.64),true,-1,true)
			ui.draw_circle(c,1.8,IVORY,true,-1,true)
		ui._grip_marker(marker,14.)
	if (able and not hero.hooked and not ui._using_pad() and ui._recover_time>.0 and
			ui._recover_time<3.8 and not ui.session.finding_grip() and ui.session.quick_miss<=.0):
		ui._text("LMB",marker+Vector2(0,28),17,MINT,true,true)
	ui.draw_circle(marker,3.93,Color(INK,.74),true,-1,true)
	ui.draw_circle(marker,2.59,IVORY,true,-1,true)
	if hero.hooked:
		var reel := maxi(0,roundi(hero.rope_length))
		var lifting := (hero as Duel.Climber).in_window()
		var line := EMBER if lifting else IVORY
		var ink := 1.-smoothstep(.0,.36,ui._award)
		ink *= smoothstep(margin+11.,margin+41.,pixel.distance_to(c+Vector2(0,27)))
		for i in range(1,ui.session.actors.size()):
			var other := ui.session.actors[i]
			var gap := hero.position.distance_to(other.position)
			if not other.dead and ui.session.clear_view[i] and gap<5.41 and not camera.is_position_behind(other.chest()):
				var across := absf(camera.unproject_position(other.chest()).x-c.x)
				ink = minf(ink,maxf(smoothstep(2.57,5.41,gap),smoothstep(68.,151.,across)))
		if ink>.01:
			ui._text("ROPE  %d m"%reel,c+Vector2(0,34),18,Color(line,ink),true,true)
		ui.draw_arc(c,10.,PI,TAU,20,Color(INK,.63),4.,true)
		ui.draw_arc(c,10.,PI,TAU,20,line,2.,true)
	if able and not lock:
		ui._grip_marker(c,15. if hero.hooked else 10.)
	if ui._award>0.:
		for i in 4:
			var d := Vector2.RIGHT.rotated(PI*.25+i*PI*.5)
			ui.draw_line(c+d*8,c+d*(17+ui._award*10),Color(EMBER,ui._award/.41),2.6,true)
	var hidden := -1
	var urgency := .0
	for i in range(1,ui.session.actors.size()):
		var rival := ui.session.actors[i] as Duel.Climber
		if rival.dead:
			continue
		var danger := ui.session.threat(i)
		var above := Vector2.INF
		if ui.session.clear_view[i] and not camera.is_position_behind(rival.position):
			above = camera.unproject_position(rival.position+Vector3.UP*2.26)
		var chest := Vector2.INF
		var selected := i==ui.session.lock_index
		if ui.session._grove.practice and not selected and hero.position.distance_to(rival.position)>13.:
			continue
		if above.is_finite() and (selected or danger>0.):
			chest = camera.unproject_position(rival.chest())
		var under_score := above.y<73. and absf(above.x-c.x)<PLATE_HALF+4. and ui._score_ink>.25
		var usable := not under_score and Rect2(Vector2.ZERO,ui.size).has_point(above)
		var pin := ui._warning_pin(above,chest,ui.size) if danger>0. else Vector2.INF
		var charging := pin.is_finite()
		if not charging and danger>urgency:
			hidden = i
			urgency = danger
		if not usable and not charging:
			continue
		var behind := camera.global_basis.z.dot(face-rival.chest())>.0
		if behind and not selected and not charging and above.distance_to(pixel)<margin+12.:
			continue
		if charging:
			_danger(ui,pin,danger)
		if selected or charging or rival.position.distance_to(hero.position)<13.:
			var nameplate: String = TEAM[i].to_upper()
			if rival.protection>.0:
				nameplate+="   •   SHIELDED"
			var label := pin+Vector2.UP*29. if charging else above+Vector2.UP*12.
			var tint := IVORY if charging else rival.tint
			tint.a *= smoothstep(68.,81.,label.y)
			ui._text(nameplate,label,18,tint,true,true)
		if selected:
			var extent := clampf((chest-above).length()*.73,14.,62.)
			for sign_x: float in [-1.,1.]:
				var a := chest+Vector2.RIGHT*extent*sign_x
				var b := a-Vector2.RIGHT*sign_x*6.
				var outline := PackedVector2Array([b+Vector2.UP*9.,a,b+Vector2.DOWN*9.])
				var opacity := 1.
				if behind:
					var clearance := b.distance_to(pixel)-margin
					opacity = smoothstep(1.,14.,clearance)
				ui.draw_polyline(outline,Color(INK,INK.a*opacity),4.6,true)
				ui.draw_polyline(outline,Color(RED if charging else EMBER,opacity),2.4,true)
		elif not charging:
			_chevron(ui,Vector2(above.x,maxf(above.y,10.)),rival.tint)
	if hidden>0:
		var rush := urgency>.76
		var foe := ui.session.actors[hidden] as Duel.Climber
		var delta := camera.basis.inverse()*(foe.position-hero.position)
		var dir := Vector2(delta.x,delta.z-delta.y*.33).normalized()
		var tip := c+dir*(125. if rush else 112.)
		var tint := RED if rush else Color("ffc75d")
		for j in 2:
			var apex := tip-dir*9.*j
			var corner := PackedVector2Array([apex-dir.rotated(.81)*17.,apex,apex-dir.rotated(-.81)*17.])
			ui.draw_polyline(corner,INK,7.,true)
			ui.draw_polyline(corner,tint,3.7,true)


static func _air_jump(ui: Canvas, at: Vector2):
	if ui._jump_visible==.0:
		return
	var pulse := sin(PI*sqrt(ui._jump_flash/.36))
	var alpha := smoothstep(.0,1.,ui._jump_visible)
	var tint := Color(MINT.lerp(IVORY,pulse),alpha) if ui._jump_ready else Color(PALE,alpha*.55)
	ui._text("AIR JUMP",at+Vector2(15,6),18,tint,false,true)
	var leaf := PackedVector2Array()
	for p: Vector2 in [Vector2(-7,6),Vector2(-6,-2),Vector2(-1,-6),Vector2(8,-9),
			Vector2(6,0),Vector2(2,5),Vector2(-7,6)]:
		leaf.append(at+Vector2.UP*pulse*3.+p*(1.+.22*pulse))
	ui.draw_polyline(leaf,Color(INK,alpha*.95),4.,true)
	if ui._jump_ready:
		ui.draw_colored_polygon(leaf,tint)
		ui.draw_line(leaf[0],leaf[0].lerp(leaf[3],.7),Color(INK,alpha*.8),1.6,true)
	else:
		ui.draw_polyline(leaf,tint,1.8,true)


static func _air_brake(ui: Canvas, hero: Duel.Climber,face: Vector2,margin: float):
	var left := hero.air_brake_left
	var capacity := hero.tuning.brake_capacity
	if left>=capacity and not hero.air_braking:
		return
	var at := ui.size*.5+Vector2(-104.,76.)
	if face.is_finite():
		at = face+Vector2(-26.,-margin*1.4-10.)
		var clearance := smoothstep(47.,95.,absf(at.y-ui.size.y*.5))
		at.x = lerpf(minf(at.x,ui.size.x*.5-68.),at.x,clearance)
	at = at.clamp(Vector2(42.,112.),ui.size-Vector2(42.,100.))
	var active := hero.air_braking
	var tint := (RED if left<minf(5.,capacity*.25) else EMBER) if active else MINT
	var alpha := 1. if active else .9*smoothstep(.0,.35,capacity-left)
	var start := PI+.39
	var end := TAU-.39
	ui.draw_arc(at,29.,start,end,36,Color(INK,alpha*.86),6.,true)
	if left>.0:
		ui.draw_arc(at,29.,start,lerpf(start,end,left/capacity),36,Color(tint,alpha),3.,true)
	ui._text("%ds"%ceili(left),at-Vector2(0,5),20,Color(tint.lerp(IVORY,.2),alpha),true,true)


static func _danger(ui: Canvas, at: Vector2, charge: float):
	var tint := Color("ffce64").lerp(Color("ff5c42"),smoothstep(.0,.8,charge))
	for i in 2:
		var tip := at+Vector2.UP*(2.+i*lerpf(13.,9.,charge))
		var span := 13.+3.*i
		var stroke := PackedVector2Array([tip+Vector2(-span,-7.),tip,tip+Vector2(span,-7.)])
		ui.draw_polyline(stroke,INK,7.8,true)
		ui.draw_polyline(stroke,tint,4.2,true)


static func _chevron(ui: Canvas, p: Vector2,col: Color):
	ui.draw_polyline(PackedVector2Array([p+Vector2(-6,-5),p,p+Vector2(6,-5)]),INK,4.,true)
	ui.draw_polyline(PackedVector2Array([p+Vector2(-6,-5),p,p+Vector2(6,-5)]),col,2.,true)


static func _feed(ui: Canvas, right: float):
	for j in ui._ko_feed.size():
		var row: Array = ui._ko_feed[j]
		var y := 46.+j*25
		var opacity := smoothstep(0.,.5,row[2])
		var primary: int = row[0] if row[0]>=0 else row[1]
		var labels := ["FELL",TEAM[primary]] if row[0]<0 else [TEAM[row[1]],"KO",TEAM[primary]]
		var x := right
		for k in labels.size():
			var label: String = labels[k].to_upper()
			var col := PALE
			if k==labels.size()-1:
				col = ui.session.actors[primary].tint
			elif k==0 and row[0]>=0:
				col = ui.session.actors[row[1]].tint
			var px := 16 if col==PALE else 19
			x -= DISPLAY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			ui._text(label,Vector2(x,y),px,Color(col,opacity),false,true)
			x -= 9.


static func _view_hint(ui: Canvas, pad: bool):
	var label: String = Chase.VIEW_NAMES[ui.book.swing_view].to_upper()
	ui._text("CAMERA",Vector2(43,45),17,PALE,false,true)
	if not pad:
		ui.draw_rect(Rect2(104,25,43,25),Color(INK,.74))
		ui.draw_rect(Rect2(104,25,43,25),Color(MINT,.8),false,1.)
		ui._text("C + %d"%(ui.book.swing_view+1),Vector2(126,44),18,MINT,true)
	ui._text(label,Vector2(105 if pad else 156,45),20,IVORY,false,true)
	if ui._view_held:
		for i in Chase.VIEW_NAMES.size():
			var name_text: String = Chase.VIEW_NAMES[i].to_upper()
			ui._text("%d    %s"%[i+1,name_text],Vector2(43,77+24*i),19,
					MINT if i==ui.book.swing_view else IVORY,false,true)
	elif not ui.session.started:
		ui._text("MENU    PAUSE" if pad else "ESC    PAUSE       HOLD C    CAMERA MODES",Vector2(43,74),16,IVORY,false,true)


static func _scoreboard(ui: Canvas, c: Vector2):
	var goal := "ENDLESS" if ui.session.target==0 else "FIRST TO %d KOs"%ui.session.target
	var plate := Rect2(c.x-PLATE_HALF,12,PLATE_HALF*2.,56)
	var ink := Color(DARK,ui._score_ink)
	ui._pill(Rect2(plate.position+Vector2.DOWN*5,plate.size),Color(DARK,ui._score_ink*ui._score_ink))
	ui._pill(plate,Color(IVORY,ui._score_ink))
	ui._text(goal,Vector2(c.x,31),16,ink,true)
	for i in 4:
		var x := c.x+(i-1.5)*106.
		var col := ui.session.actors[i].tint
		ui.draw_circle(Vector2(x-39,48),7,Color(col,ui._score_ink),true,-1.,true)
		ui._text(TEAM[i].to_upper(),Vector2(x-8,55),18,ink,true)
		ui._text(str(ui.session.scores[i]),Vector2(x+33,56),21,ink,true,false,HEADLINE)


static func draw(ui: Canvas):
	if ui.session.intro>.21:
		return
	var p := ui.session.player as Duel.Climber
	var c := ui.size*.5
	var bottom := ui.size.y-44.
	var right := ui.size.x-46.
	var velocity := p.velocity.length()
	if ui._flash>0.:
		ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color(.55,.08,.013,ui._flash*.72))
	var pad := ui._using_pad()
	if ui._show_scores or (ui.controller and ui.controller.scores):
		ui._shade()
		ui._text("High Canyon" if ui.session._grove.practice else "Three Oaks",c+Vector2(0,-132),45,IVORY,true,false,HEADLINE)
		ui._ranking(c+Vector2(-174,-58))
		return
	if ui.session._grove.practice:
		ui._text("HIGH CANYON",Vector2(right-55,45),21,IVORY,true,true)
		var reset := "HOLD Y   RESET" if pad else "R   RESET"
		if not pad and ui.session._quick_held:
			reset = "R   HIGH GRIP" if not ui.session.quick_cast_needs_release() else ""
		ui._text(reset,Vector2(right-55,68),17,MINT,true,true)
	else:
		_scoreboard(ui,c)
		_feed(ui,right)
	if p.dead:
		var dark := 1.-smoothstep(.0,.48,p.death_left)
		ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color(.01,.023,.023,.89*dark))
		var opacity := smoothstep(.15,.32,p.DEATH_TIME-p.death_left)
		var spot := Vector2(c.x,bottom)
		var shade := Color(INK,.58*opacity)
		ui._gradient(Rect2(c.x-223,bottom-62,223,76),Color(shade,.0),shade)
		ui._gradient(Rect2(c.x,bottom-62,223,76),shade,Color(shade,.0))
		if ui.session.last_hit>=0:
			var nameplate: String = TEAM[ui.session.last_hit].to_upper()
			var speeds := ui.session.last_speeds
			ui._text("HIT BY "+nameplate,spot-Vector2(0,30),26,Color(IVORY,opacity),true,true)
			var recap := "%s   %.1f m/s      ·      YOU   %.1f m/s"%[nameplate,speeds.x,speeds.y]
			ui._text(recap,spot,19,Color(IVORY,opacity),true,true)
		else:
			ui._text("RESPAWNING",spot-Vector2(0,12),26,Color(IVORY,opacity),true,true)
		return
	_air_jump(ui,Vector2(right-75,bottom-43))
	var boost := clampf(1.-p.dash_cooldown/p.DASH_PERIOD,.0,1.)
	var fast := velocity>=Duel.LETHAL_SPEED
	var score_color := EMBER if fast else IVORY
	var speed := str(roundi(velocity))
	ui._text(speed,Vector2(45,bottom),48,score_color,false,true)
	var w := DISPLAY.get_string_size(speed,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x
	ui._text("M/S",Vector2(52+w,bottom-3),20,score_color,false,true)
	var start := Vector2(46,bottom+9)
	ui.draw_line(start,start+Vector2(87,0),INK,5.,true)
	ui.draw_line(start,start+Vector2(87*minf(1.,velocity/10.),0),score_color,3.,true)
	ui._text("DASH",Vector2(right-61,bottom),29,IVORY if boost==1. else PALE,false,true)
	if ui._dash_hint==0. or (not pad and (ui._grapple_hint>0. or ui.session.quick_hook)):
		ui._text("X" if pad else "SHIFT",Vector2(right-90,bottom-1),17,PALE,true,true)
	ui.draw_line(Vector2(right-108,bottom+9),Vector2(right,bottom+9),INK,5.,true)
	ui.draw_line(Vector2(right-108,bottom+9),Vector2(right-108+boost*108,bottom+9),MINT if boost==1. else IVORY,3.,true)
	if ui._trace.returning:
		var turn := "TURN IN  %d m"%ceili(ui._trace.turn_distance) if ui._trace.turn_distance>1. else "TURNING"
		ui._text(turn,Vector2(46,bottom-49),19,MINT,false,true)
	if p.protection>0.:
		ui._text("SHIELDED",Vector2(46,bottom-(76 if ui._trace.returning else 53)),18,MINT,false,true)
	if ui.session.state==Duel.ACTIVE:
		_view_hint(ui,pad)
		reticle(ui,c)
		if ui.session.free_look:
			ui._text("FREE LOOK",c+Vector2(0,57),17,MINT,true,true)
	if ui.controller and ui.controller.reset_fraction>.0:
		ui._text("HOLD Y TO "+ui._reset_action().to_upper(),c+Vector2(0,104),18,IVORY,true,true)
		ui.draw_line(c+Vector2(-66,115),c+Vector2(66,115),INK,5.,true)
		ui.draw_line(c+Vector2(-66,115),c+Vector2(-66+132*ui.controller.reset_fraction,115),EMBER,3.,true)
	elif p.grip.mode!=Grip.FREE:
		ui._climb_hint(c.x,bottom,p.grip,pad)
	elif ui._recover_time>.0 and ui._recover_time<3.8 and ui.session.quick_miss<=.0:
		ui._recovery_hint(c.x,bottom,pad)
	elif ui._notice_time>0.:
		var a_notice := smoothstep(.0,.32,ui._notice_time)
		var y := 109.-7.*smoothstep(1.12,1.28,ui._notice_time)
		var tint := Color(INK,.56*a_notice)
		ui._gradient(Rect2(c.x-132,y-27,132,35),Color(tint,.0),tint)
		ui._gradient(Rect2(c.x,y-27,132,35),tint,Color(tint,.0))
		ui._text(ui._notice,Vector2(c.x,y),24,Color(ui._color,a_notice),true,true)
	elif ui.session.intro==0.:
		ui._swing_hint(c,bottom,pad)
