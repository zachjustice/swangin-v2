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


func _key(action: String, pad := false) -> String:
	return book.bindings.name_for(action,pad).to_upper()


func _grapple_label(pad: bool) -> String:
	if session.quick_hook and session.player.hooked:
		var showing_pad := session._quick_sources==2 or (pad and session._quick_sources==3)
		return "RB" if showing_pad else _key("quick_cast")
	if pad and (not session._hook_held or (controller and controller.swing)):
		return _key("grapple",true)
	return _key("grapple" if session.keyboard_hook else "grapple_alt")


func _quick_cast_hint(x: float,y: float,amount: float,recover: bool):
	var key := _key("quick_cast")
	if session.quick_cast_needs_release():
		_hint(x,y,key,"RELEASE THEN CAST",amount,EMBER)
	elif recover:
		_hint(x,y,key+" + "+_key("grapple"),"RECOVER",amount,EMBER)
	else:
		_hint(x,y,"HOLD "+key,"TAP W TO SWING",amount,MINT)


func _recovery_hint(x: float,bottom: float,pad: bool):
	var p := session.player as Duel.Climber
	var ink := smoothstep(.0,.08,_recover_time)*(1.-smoothstep(3.45,3.8,_recover_time))
	var station := _return_pad if _return_pad>=0 else session.nearest_pad
	var deck := session._grove.spawn_points[station]
	var level := maxf(.0,deck.y)
	var grapple_key := _grapple_label(pad)
	var focus := _key("free_look",true) if pad else "C"
	var low := session.low_recovery_time>.0 or p.position.y<level-.7
	if low and not pad and not session.recovery_blocked and not session.has_recovery_target():
		if session.low_recovery_time>.0 and session.quick_hook and p.hooked and p.recovering:
			_hint(x,bottom,grapple_key,"HOLD LINE",ink,MINT)
			return
		if not p.hooked or session.low_recovery_time>.0 or p.swing_pivot.y<level:
			_quick_cast_hint(x,bottom,ink,true)
			return
		if session.quick_hook and session.quick_key==KEY_F and p.velocity.y>.0:
			_hint(x,bottom,grapple_key,"HOLD TO CLIMB",ink,MINT)
			return
	if session.low_recovery_time>.0:
		if p.grounded and not p.hooked:
			if not session.aim_help:
				_hint(x,bottom,grapple_key,"AIM HIGH & GRAPPLE",ink,EMBER)
			elif session.recovery_blocked:
				_hint(x,bottom,"LS" if pad else "WASD","MOVE FOR A CLEAR CAST",ink,EMBER)
			elif session.recovery_target_ready():
				_hint(x,bottom,grapple_key,"HOLD TO GRAPPLE",ink,MINT)
			else:
				_hint(x,bottom,focus,"FIND HIGH ANCHOR",ink)
		elif session.aim_help:
			var ready := session.recovery_target_ready()
			_hint(x-131,bottom,focus,"FIND HIGH ANCHOR",ink,MINT if ready else IVORY)
			_hint(x+106,bottom,grapple_key,"RELEASE & RECAST",ink,MINT if ready else EMBER)
		else:
			_hint(x,bottom,grapple_key,"AIM HIGHER & RECAST",ink,EMBER)
	elif _return_pad>=0 and p.position.y>level-.7:
		var gap := Vector2(deck.x-p.position.x,deck.z-p.position.z)
		if p.hooked:
			_hint(x+111,bottom,grapple_key,"RELEASE",ink,EMBER)
		if not p.hooked and p.velocity.y<.0 and p.dash_cooldown<=.0 and gap.length()>5.2:
			_hint(x,bottom,_key("sprint",pad),"DASH TO LAND",ink)
		else:
			_hint(x-95 if p.hooked else x,bottom,"LS" if pad else "WASD","STEER TO LAND",ink)
	elif p.position.y>level-.7:
		if p.hooked:
			_hint(x-113,bottom,grapple_key,"RELEASE",ink,EMBER)
		if p.dash_cooldown<=.0:
			_hint(x+86 if p.hooked else x,bottom,_key("sprint",pad),"DASH TO LAND",ink)
	elif p.hooked and p.swing_pivot.y<level:
		_hint(x,bottom,grapple_key,"AIM HIGHER & RECAST",ink)
	elif p.hooked:
		var reel := "VIEW + X" if pad else ("WHEEL UP" if session.quick_hook else _key("reel_in"))
		_hint(x-142,bottom,reel,"REEL IN TO CLIMB",ink,EMBER)
		_hint(x+107,bottom,grapple_key,"RELEASE ON THE RISE",ink)
	else:
		_hint(x-119,bottom,focus,"FIND HIGH ANCHOR",ink)
		_hint(x+99,bottom,grapple_key,"HOLD TO GRAPPLE",ink)


func _climb_hint(x: float,y: float,grip: Duel.Climber.SurfaceGrip,pad: bool):
	if grip.mode==Grip.WALL:
		if grip.blocked:
			_hint(x-100,y,"LS" if pad else "A D","MOVE SIDEWAYS",1.,MINT)
		else:
			_hint(x-100,y,"LS" if pad else "WASD","CLIMB",1.,MINT)
		_hint(x+90,y,_key("jump",pad),"JUMP OFF",1.)
	elif grip.mode==Grip.LEDGE:
		if grip.blocked:
			_hint(x-183,y,"LS" if pad else "A / D","SHIMMY CLEAR",1.,EMBER)
		else:
			_hint(x-163,y,"LS" if pad else "A / D","SHIMMY",1.)
		if grip.jumps_away(Vector2(session._local_move.x,-session._local_move.z)):
			_hint(x,y,_key("jump",pad),"JUMP OFF",1.,MINT)
		else:
			_hint(x,y,"LS UP" if pad else "W","PULL UP",1.,MINT)
		_hint(x+160,y,"LS DOWN" if pad else "S","DROP",1.)


func _swing_hint(c: Vector2,bottom: float,pad: bool):
	var p := session.player as Duel.Climber
	if session._grove.solo and session.quick_hook and p.hooked and session.quick_key==KEY_F and session._climb_to>p.position.y:
		_hint(c.x,bottom,_grapple_label(pad),"HOLD TO CLIMB",1.,MINT)
		return
	if session._grove.solo and session.aim_help and session.quick_hook and p.hooked and (
			not session.free_look and not session.recast_target_anchor.is_finite() and p.hang_time>.7):
		var center := session._grove.spawn_points[0].lerp(session._grove.spawn_points[1],.5)
		var away := (p.position-center).slide(Vector3.UP)
		if away.length()>34. and away.dot(-get_viewport().get_camera_3d().basis.z)>10.:
			_hint(c.x,bottom,_key("free_look",true) if pad else "C","LOOK BACK INTO THE TREE",1.,MINT)
			return
	if session.quick_miss>.0:
		var alpha := smoothstep(.0,.16,session.quick_miss)
		_text("NO CLEAR ANCHOR",Vector2(c.x,bottom),21,Color(EMBER,alpha),true,true)
		return
	var kit := p.kit
	if (kit.firing or kit.aiming or kit.reload_left>.0 or kit.switch_left>.0 or kit.hit_left>.0
			or kit.shot_age<.4 or kit.sword_phase!=Duel.Arsenal.Phase.IDLE):
		return
	if session._grove.practice:
		_practice_hint(c.x,bottom,pad,p)
		return
	if not p.hooked and _grapple_hint>.0:
		if pad:
			_hint(c.x-136,bottom,_key("grapple",true),"HOLD TO SWING",_grapple_hint)
			_hint(c.x+115,bottom,_key("fire",true),"FIRE",_dash_hint)
		else:
			_quick_cast_hint(c.x-146,bottom,_grapple_hint,false)
			_hint(c.x+115,bottom,_key("grapple"),"HOLD TO GRAPPLE",_grapple_hint)
		return
	if p.hooked and session.elapsed<5. and (not _learned_switch or _quick_casts==2):
		var rising := p.in_window()
		var alpha := smoothstep(.32,1.,1.-_grapple_hint)*(1.-smoothstep(4.75,5.,session.elapsed))
		var x := c.x if _learned_switch else c.x-158
		_hint(x,bottom,_grapple_label(pad),"RELEASE TO COAST" if rising else "KEEP HOLDING",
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
	elif _aim_hint>.0:
		_hint(c.x-136,bottom,_key("aim",pad),"GUARD" if p.kit.weapon==2 else "AIM",_aim_hint)
	if not _learned_switch:
		_hint(c.x+115,bottom,_key("sprint",pad),"DASH INTO RIVALS",_dash_hint)


func _practice_hint(x: float, y: float, pad: bool, p: Duel.Climber):
	if p.hooked:
		var rising := p.in_window()
		if not session._grove.solo and Canyon.approaching_pad(p):
			var jump := "JUMP TO PAD" if rising else "JUMP TO PAD ON THE RISE"
			_hint(x,y,_key("jump",pad),jump,1.,EMBER if rising else IVORY)
			return
		var key := _grapple_label(pad)
		var action_text := "RELEASE TO COAST" if rising else "HOLD TO SWING"
		if session._grove.solo and session.elapsed>7.:
			return
		var next := session.recast_target_anchor.is_finite() or not session.aim_help
		if session._grove.solo and session.quick_hook and next and (rising or p.hang_time>1.):
			_hint(x-111,y,key,"KEEP HOLDING",1.)
			var change := "TILT FOR NEXT ANCHOR" if pad else "TAP FOR NEXT ANCHOR"
			_hint(x+115,y,"LS" if pad else "W",change if rising else "ON THE RISE",1.,MINT)
		elif pad and rising and not session.quick_hook:
			_hint(x,y,key,"RELEASE & PRESS FOR NEXT ANCHOR",1.,MINT)
		elif session._grove.solo and session.quick_hook and session.aim_help and not session.recast_target_anchor.is_finite():
			_hint(x,y,key,action_text,1.,EMBER if rising else IVORY)
		elif session.quick_hook and not pad and (rising or p.hang_time>1.):
			var transfer := "TAP FOR NEXT ANCHOR" if rising else "TAP ON THE RISE"
			_hint(x-117,y,key,action_text,1.,EMBER if rising else IVORY)
			_hint(x+126,y,"W",transfer,1.,MINT if rising else IVORY)
		else:
			_hint(x,y,key,action_text,1.,EMBER if rising else IVORY)
	elif session._grove.solo and session.elapsed>7.:
		return
	elif not p.grounded and p.air_time>.18:
		var dive := _key("dive",pad)
		var brake := _key("brake",pad)
		_hint(x-85,y,dive,"HOLD TO DIVE",1.,EMBER if p.diving else IVORY)
		_hint(x+98,y,brake,"BRAKE",1.,MINT if p.air_braking else IVORY)
	elif not session._grove.solo and p.grounded and Canyon.facing_out(p.position,-get_viewport().get_camera_3d().basis.z):
		_hint(x,y,_key("free_look",true) if pad else "C","TURN TO SWING BACK",1.,MINT)
	elif pad:
		_hint(x-99,y,_key("grapple",pad),"HOLD TO SWING",1.,MINT)
		_hint(x+100,y,_key("jump",pad),"JUMP",1.)
	else:
		_quick_cast_hint(x-120,y,1.,false)
		_hint(x+131,y,_key("grapple"),"HOLD TO GRAPPLE",1.)
