extends "res://scripts/field_canvas.gd"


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
	var level := maxf(.0,deck.y)
	var grip := _grip_label(pad)
	var focus := "RS" if pad else "C"
	var low := session.low_grip>.0 or p.position.y<level-.7
	if low and not pad and not session.grip_blocked and not session.finding_grip():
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
			if not session.aim_help:
				_hint(x,bottom,grip,"AIM HIGH & GRAPPLE",ink,EMBER)
			elif session.grip_blocked:
				_hint(x,bottom,"LS" if pad else "WASD","MOVE FOR A CLEAR CAST",ink,EMBER)
			elif session.grip_ready():
				_hint(x,bottom,grip,"HOLD TO GRAPPLE",ink,MINT)
			else:
				_hint(x,bottom,focus,"FIND HIGH GRIP",ink)
		elif session.aim_help:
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
		var rising := p.in_window()
		var alpha := smoothstep(.32,1.,1.-_grapple_hint)*(1.-smoothstep(4.75,5.,session.elapsed))
		var x := c.x if _learned_switch else c.x-158
		_hint(x,bottom,_grip_label(pad),"RELEASE TO COAST" if rising else "KEEP HOLDING",
				alpha,EMBER if rising else IVORY)
		if session.quick_hook and not pad:
			if _learned_switch:
				return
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
