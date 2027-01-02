extends RefCounted

const Kit := preload("res://scripts/field_kit.gd")
const Canvas := preload("res://scripts/field_hints.gd")
const Canyon := Canvas.Canyon
const Chase := Canvas.Chase
const DARK := Canvas.DARK
const DISPLAY := Canvas.DISPLAY
const Duel := Canvas.Duel
const EMBER := Canvas.EMBER
const Grip := Canvas.Grip
const FEEDBACK := Rect2(-39,-19,78,25)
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
	if ui.session.target_anchor_available() and (ui.session.target_anchor_index>=0 or ui.session.recovery_target_ready()) and not camera.is_position_behind(ui.session.target_anchor):
		var marker := camera.unproject_position(ui.session.target_anchor)
		var side := smoothstep(PLATE_HALF,PLATE_HALF+28.,absf(marker.x-ui.size.x*.5))
		visibility = maxf(side,smoothstep(38.,64.,absf(marker.y-42.)))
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


static func _sight(ui: Canvas, c: Vector2, camera: Camera3D, kit: Duel.Arsenal, clear: float):
	var kick := maxf(.0,1.-kit.shot_age/.14)
	var gap := maxf(clear,(4. if kit.aiming else 7.)+kick*4.)
	if kit.weapon==Duel.Arsenal.Weapon.RIFLE:
		for direction: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
			var a := c+direction*gap
			var b := a+direction*6.
			ui.draw_line(a,b,INK,4.,true)
			ui.draw_line(a,b,IVORY,2.,true)
	elif kit.weapon==Duel.Arsenal.Weapon.SWORD:
		if kit.guarding:
			ui.draw_arc(c,17.,PI*7./6.,PI*11./6.,26,INK,5.,true)
			ui.draw_arc(c,17.,PI*7./6.,PI*11./6.,26,MINT,2.5,true)
		elif kit.sword_phase==Duel.Arsenal.Phase.READY:
			ui.draw_arc(c,13.,-PI*.5,PI*1.5,36,INK,4.,true)
			ui.draw_arc(c,13.,-PI*.5,-PI*.5+TAU*kit.phase_time/Duel.Arsenal.LIFT_TIME,36,EMBER,2.5,true)
	ui.draw_circle(c,2.4 if clear>4. else 3.4,INK,true,-1.,true)
	ui.draw_circle(c,1.3 if clear>4. else 2.,IVORY,true,-1.,true)
	if kit.obstructed and kit.impact.is_finite() and camera.is_position_in_frustum(kit.impact):
		var stop := camera.unproject_position(kit.impact)
		if kit.barrel_blocked or kit.aiming or kit.wants_fire():
			ui.draw_circle(stop,10.,INK,false,4.,true)
			ui.draw_circle(stop,10.,RED,false,2.,true)
			ui._collision_mark(stop)
		else:
			ui.draw_circle(stop,5.,INK,false,3.5,true)
			ui.draw_circle(stop,5.,RED,false,1.8,true)
	if kit.confirmed_left>.0 or ui._award>.0:
		var opacity := smoothstep(.0,.1,maxf(kit.confirmed_left,ui._award))
		var tint := EMBER if ui._award>.0 or kit.headshot else IVORY
		var inner := maxf(clear,8.)
		var radius := inner+7.+ui._award*21.+kit.confirmed_left*12.
		for i in 4:
			var d := Vector2.RIGHT.rotated(PI*.25+i*PI*.5)
			ui.draw_line(c+d*inner,c+d*radius,Color(INK,opacity*.84),4.,true)
			ui.draw_line(c+d*inner,c+d*radius,Color(tint,opacity),2.,true)
	if kit.hit_left>.0:
		var source := camera.global_basis.inverse()*-kit.hit_dir
		var angle := Vector2(source.x,source.z-source.y*.3).angle()
		var opacity := smoothstep(.0,.18,kit.hit_left)
		var spread := .19+kit.hit_power*.26
		var radius := 92.-kit.hit_power*9.
		ui.draw_arc(c,radius,angle-spread,angle+spread,24,Color(INK,opacity*.65),8.,true)
		ui.draw_arc(c,radius,angle-spread,angle+spread,24,Color(RED,opacity),5.,true)
		var direction := Vector2.from_angle(angle)
		var apex := c+direction*(radius+10.)
		ui.draw_colored_polygon(PackedVector2Array([apex,c+direction.rotated(-.12)*radius,
				c+direction.rotated(.12)*radius]),Color(RED,opacity))


static func _headshot(c: Vector2, occupied: Array[Rect2], last: Vector2) -> Vector2:
	for offset: Vector2 in [last,Vector2(94,-19),Vector2(-94,-19),Vector2(94,43),Vector2(-94,43)]:
		if offset==Vector2.ZERO:
			continue
		var text := Rect2(c+offset+FEEDBACK.position,FEEDBACK.size)
		if not occupied.any(text.intersects):
			return offset
	return Vector2(0,-94)


static func _cast_marker(ui: Canvas, c: Vector2, camera: Camera3D, hero: Duel.Climber):
	var point := ui.session.recast_target_anchor
	if not point.is_finite() or camera.is_position_behind(point):
		return
	var place := camera.unproject_position(point)
	var delta := place-c
	var limit := c-Vector2(28.,40.)
	var fraction := maxf(absf(delta.x)/limit.x,absf(delta.y)/limit.y)
	var ink := EMBER if hero.in_window() else MINT
	if fraction>1.:
		var p := c+delta/fraction
		var toward := delta.normalized()
		var side := toward.orthogonal()
		var arrow := PackedVector2Array([p-toward*6.+side*7.,p+toward*2.,p-toward*6.-side*7.])
		ui.draw_polyline(arrow,Color(INK,.81),5.,true)
		ui.draw_polyline(arrow,ink,2.3,true)
	else:
		ui._anchor_marker(place,16. if hero.in_window() else 13.)
		ui.draw_circle(place,5.,INK,true,-1.,true)
		ui.draw_circle(place,3.,ink,true,-1.,true)


static func reticle(ui: Canvas, c: Vector2):
	var hero := ui.session.player as Duel.Climber
	var camera := ui.session.get_viewport().get_camera_3d()
	var face := ui._hero.interpolated_face() if ui.session.state==Duel.ACTIVE else hero.chest()
	var pixel := Vector2.INF
	var margin := .0
	var clear := .0
	var feedback := hero.kit.headshot and hero.kit.confirmed_left>.0
	var occupied: Array[Rect2] = []
	if camera.is_position_in_frustum(face):
		pixel = camera.unproject_position(face)
		margin = pixel.distance_to(camera.unproject_position(face+camera.global_basis.x*.21))
	_air_brake(ui,hero,pixel,margin)
	if ui.session._grove.solo and ui.session.quick_hook and hero.hooked and not ui.session.free_look:
		_cast_marker(ui,c,camera,hero)
	elif ui.session.target_anchor_available() and not camera.is_position_behind(ui.session.target_anchor):
		var marker := camera.unproject_position(ui.session.target_anchor)
		var close := marker.distance_to(c)<35.
		if feedback:
			occupied.append(Rect2(marker-Vector2(31,22),Vector2(62,44)))
		ui._anchor_marker(marker,32. if close else 14.)
		if not close:
			ui.draw_circle(marker,3.9,Color(INK,.74),true,-1.,true)
			ui.draw_circle(marker,2.6,MINT,true,-1.,true)
		if (not hero.hooked and ui._recover_time>.0 and ui._recover_time<3.8
				and not ui.session.has_recovery_target() and ui.session.quick_miss<=.0):
			ui._text(ui._grapple_label(ui._using_pad()),marker+Vector2(0,34),17,MINT,true,true)
	if not ui.session._grove.solo and hero.hooked and not hero.kit.aiming and not hero.kit.wants_fire():
		var reel := maxi(0,roundi(hero.rope_length))
		var line := EMBER if hero.in_window() else IVORY
		var ink := 1.-smoothstep(.0,.36,ui._award)
		ink *= smoothstep(margin+11.,margin+41.,pixel.distance_to(c+Vector2(0,37)))
		for i in range(1,ui.session.actors.size()):
			var other := ui.session.actors[i]
			var gap := hero.position.distance_to(other.position)
			if other.visible and not other.dead and ui.session.clear_view[i] and gap<5.41 and not camera.is_position_behind(other.chest()):
				var across := absf(camera.unproject_position(other.chest()).x-c.x)
				ink = minf(ink,maxf(smoothstep(2.57,5.41,gap),smoothstep(68.,151.,across)))
		if ink>.01:
			ui._text("ROPE  %d m"%reel,c+Vector2(0,41),18,Color(line,ink),true,true)
	if ui.session.peaceful:
		ui.draw_circle(c,3.,INK,true,-1.,true)
		ui.draw_circle(c,1.6,EMBER if hero.hooked and hero.in_window() else IVORY,true,-1.,true)
		return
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
		if ui.session._grove.practice and hero.position.distance_to(rival.position)>13.:
			continue
		if above.is_finite() and danger>0.:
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
		if usable and above.distance_to(c)<230. and i<ui.session.rigs.size():
			var head: Vector3 = ui.session.rigs[i].interpolated_face()
			var eye := camera.unproject_position(head)
			var size := eye.distance_to(camera.unproject_position(head+camera.global_basis.x*.216))
			clear = maxf(clear,minf(19.,size)*(1.-smoothstep(size,size+22.,eye.distance_to(c))))
			above.y = minf(above.y,eye.y-size-9.)
			if feedback:
				occupied.append(Rect2(eye,Vector2.ZERO).grow(size+4.))
		var behind := camera.global_basis.z.dot(face-rival.chest())>.0
		if behind and not charging and above.distance_to(pixel)<margin+12.:
			continue
		if charging:
			_danger(ui,pin,danger)
		if charging or rival.position.distance_to(hero.position)<13.:
			var nameplate: String = TEAM[i].to_upper()
			if rival.protection>.0:
				nameplate+="   •   SHIELDED"
			var label := pin+Vector2.UP*29. if charging else above+Vector2.UP*12.
			if feedback:
				var width := DISPLAY.get_string_size(nameplate,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
				occupied.append(Rect2(label-Vector2(width*.5+4.,20.),Vector2(width+8.,28.)))
			var tint := IVORY if charging else rival.tint
			tint.a *= smoothstep(68.,81.,label.y)
			ui._text(nameplate,label,18,tint,true,true)
		if not charging:
			_chevron(ui,Vector2(above.x,maxf(above.y,10.)),rival.tint)
	_sight(ui,c,camera,hero.kit,clear)
	if feedback:
		var opacity := smoothstep(.0,.1,hero.kit.confirmed_left)
		ui._headshot_offset = _headshot(c,occupied,ui._headshot_offset)
		var label := c+ui._headshot_offset
		ui._text("HEADSHOT",label,17,Color(EMBER,opacity),true,true)
		ui._trace.dim_under((label+FEEDBACK.get_center())/ui.size,FEEDBACK.size/ui.size)
	elif ui._headshot_offset!=Vector2.ZERO:
		ui._trace.dim_under()
		ui._headshot_offset = Vector2.ZERO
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
	var label := "AIR JUMP"
	if ui.session.peaceful and ui._jump_ready:
		label = ui._key("jump",ui._using_pad())+"  "+label
	ui._text(label,at+Vector2(15,6),18,tint,false,true)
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
		var y := 46.+j*25+26.*(1.-ui._score_ink)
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
	if ui._score_ink<1.:
		var compact := "%d KOs"%ui.session.scores[0]
		if ui.session.target>0:
			compact = "%d  /  %d KOs"%[ui.session.scores[0],ui.session.target]
		ui._text(compact,Vector2(ui.size.x-86,42),21,Color(IVORY,1.-ui._score_ink),true,true)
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


static func coin_direction(ui: Canvas) -> Vector2:
	var trial := ui.session.trial
	if not trial:
		return Vector2.ZERO
	var coin := trial.nearest(ui.session.player.chest())
	var camera := ui.get_viewport().get_camera_3d()
	if not coin.is_finite() or camera.is_position_in_frustum(coin):
		return Vector2.ZERO
	var view := camera.get_camera_transform().affine_inverse()*coin
	var offset := Vector2(view.x,-view.y)
	return Vector2.DOWN if offset.is_zero_approx() else offset.normalized()


static func _trial(ui: Canvas, c: Vector2):
	var trial := ui.session.trial
	var at := Vector2(ui.size.x-184,47)
	ui._pill(Rect2(at-Vector2(162,26),Vector2(324,52)),DARK)
	ui._text(Canvas.clock(trial.elapsed),at+Vector2(-83,10),32,IVORY,true)
	ui.draw_line(at+Vector2(-8,-13),at+Vector2(-8,13),Color(PALE,.35),1.)
	ui.draw_circle(at+Vector2(19,0),10.,EMBER,true,-1.,true)
	ui.draw_circle(at+Vector2(19,0),7.,Color("ad5a20"),false,1.6,true)
	var progress := "%d / %d"%[trial.total-trial.remaining.size(),trial.total]
	ui._text(progress,at+Vector2(87,9),26,EMBER,true)
	ui._pill(Rect2(at+Vector2(-88,30),Vector2(176,32)),DARK)
	ui._text("BEST    "+ui.record(),at+Vector2(0,53),20,IVORY,true)
	if trial.countdown>.0:
		ui._text(str(ceili(trial.countdown)),c-Vector2(0,102),90,EMBER,true,true,HEADLINE)
		return
	var dir := coin_direction(ui)
	if dir==Vector2.ZERO:
		return
	var bounds := c-Vector2(58,118)
	var point := c+dir/maxf(absf(dir.x)/bounds.x,absf(dir.y)/bounds.y)
	var base := point-dir*13.
	var wing := dir.orthogonal()*8.
	var arrow := PackedVector2Array([base-wing,point,base+wing])
	ui.draw_polyline(arrow,INK,8.,true)
	ui.draw_polyline(arrow,EMBER,4.,true)
	ui.draw_circle(base-dir*7.,6.,INK,true,-1.,true)
	ui.draw_circle(base-dir*7.,4.,EMBER,true,-1.,true)


static func draw(ui: Canvas):
	if ui.session.intro>.21:
		return
	var p := ui.session.player as Duel.Climber
	var c := ui.size*.5
	var bottom := ui.size.y-44.
	var right := ui.size.x-46.
	if ui._flash>0.:
		ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color(.55,.08,.013,ui._flash*.72))
	var pad := ui._using_pad()
	var solo := ui.session.peaceful
	var scores: bool = ui._show_scores or (ui.controller and ui.controller.scores and (ui.controller.score_age>=.15 or p.dead))
	if not solo and scores:
		ui._shade()
		ui._text(ui.session._grove.title,c+Vector2(0,-132),45,IVORY,true,false,HEADLINE)
		ui._ranking(c+Vector2(-Canvas.BOARD_HALF,-58))
		return
	if ui.session.trial:
		_trial(ui,c)
	elif ui.session._grove.practice and (not solo or not ui.session.started or scores):
		ui._text(ui.session._grove.title.to_upper(),Vector2(right-55,45),21,IVORY,true,true)
		var reset := "HOLD VIEW + Y   RESET" if pad else ui._key("recall")+"   RESET"
		ui._text(reset,Vector2(right-68,68),17,MINT,true,true)
	elif not solo:
		_scoreboard(ui,c)
		_feed(ui,right)
	if p.dead:
		var dark := 1.-smoothstep(.0,.48,p.death_left)
		ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color(.01,.023,.023,.89*dark))
		var opacity := smoothstep(.15,.32,Duel.Arsenal.RESPAWN-p.death_left)
		var spot := Vector2(c.x,bottom)
		var shade := Color(INK,.58*opacity)
		ui._gradient(Rect2(c.x-223,bottom-62,223,76),Color(shade,.0),shade)
		ui._gradient(Rect2(c.x,bottom-62,223,76),shade,Color(shade,.0))
		var result: String = "FELL" if ui.session.last_hit<0 else "KO BY "+TEAM[ui.session.last_hit].to_upper()
		if ui.session.recalled and ui.session.last_hit<0:
			result = "RECALLED"
		ui._text(result,spot-Vector2(0,30),26,Color(IVORY,opacity),true,true)
		ui._text("RESPAWN IN  %.1f s"%maxf(.0,p.death_left),spot,19,Color(PALE,opacity),true,true)
		return
	if not solo:
		Kit.draw(ui,p)
	_air_jump(ui,Vector2(199,bottom-75))
	if ui.session.state==Duel.ACTIVE:
		if not solo or ui._view_held or not ui.session.started:
			_view_hint(ui,pad)
		reticle(ui,c)
		if ui.session.free_look:
			var label := Vector2(c.x,46.) if solo else c+Vector2(0,57)
			ui._text("FREE LOOK",label,17,MINT,true,true)
	if ui.controller and ui.controller.reset_fraction>.0:
		ui._text("HOLD VIEW + Y TO "+ui._reset_action().to_upper(),c+Vector2(0,104),18,IVORY,true,true)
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
