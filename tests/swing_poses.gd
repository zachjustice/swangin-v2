extends "./traversal.gd"

var rig: Canopy.Explorer
var failures := 0
var _last := {}
var _settled_ticks := 0


func _expect(ok: bool, reason: String):
	if not ok:
		failures += 1
		_check(false,reason)


func _joint(key: StringName) -> Transform3D:
	return rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(key))


func _curl(side: String) -> float:
	return _joint("Hand"+side).basis.y.angle_to(_joint("Grip"+side).basis.y)


func _rope(tick: int, stacked := false):
	var link := world.lines[0]
	if not link.visible:
		return
	_expect(link.rope.visible==hero.hooked,"line visibility at %d"%tick)
	if not hero.hooked:
		return
	link._process(.0)
	var a := link.rope.global_transform*(Vector3.DOWN*.5)
	var b := link.rope.global_transform*(Vector3.UP*.5)
	var grip := rig.get_global_transform_interpolated()*_joint("HandR")*Canopy.Explorer.PALM
	var segment := Geometry3D.get_closest_point_to_segment(grip,a,b)
	_expect(grip.distance_to(segment)<.002,"rope off glove at %d"%tick)
	_expect(b.distance_to(hero.swing_pivot)<a.distance_to(hero.swing_pivot),"rope direction at %d"%tick)
	if stacked:
		_expect(minf(_curl("L"),_curl("R"))>.9,"opened a hand under load at %d"%tick)
		var palm := Canopy.Explorer.PALM
		palm.x *= -1.
		var lower := rig.get_global_transform_interpolated()*_joint("HandL")*palm
		_expect(lower.distance_to(Geometry3D.get_closest_point_to_segment(lower,a,b))<.025,
				"supporting glove off rope")
		var separation := (grip-lower).dot((b-a).normalized())
		_expect(separation>.065 and separation<.15,"right glove above left at %d"%tick)
		_expect(b.distance_to(hero.swing_pivot)<.002,"line stopped short of wood")


func _sole_gap() -> float:
	var nearest := INF
	for key in [&"BootL",&"BootR"]:
		var sole := rig.to_global(_joint(key)*Vector3(0,-.107,0))
		var hit := world.session._ray(sole+Vector3.UP*.25,sole+Vector3.DOWN*.25)
		if hit and hit.normal.y>.55:
			nearest = minf(nearest,absf(sole.y-hit.position.y))
	return nearest


func _on_bark(boot: Transform3D) -> bool:
	var up := Vector3.UP*.35
	for point in [Vector3(0,-.107,.031),Vector3(0,-.107,0),
			Vector3(0,-.102,-.148),Vector3(0,-.097,-.182)]:
		var at := rig.to_global(boot*point)
		var hit := world.session._ray(at+up,at-up)
		if not hit or not hit.collider.has_meta(&"bark"):
			return false
		var wood: TriangleMesh = hit.collider.get_meta(&"bark")
		var local: Vector3 = at-hit.collider.global_position
		var surface := wood.intersect_segment(local+up,local-up)
		if not surface or surface.normal.y<.5 or absf(local.y-surface.position.y)>.04:
			return false
	return true


func _prepare():
	await super()
	if route=="crossing" and return_shift>0:
		for i in range(1,4):
			world.session._kit(i).hp = 12.


func _observe(f: int):
	super(f)
	if f==LENGTHS[route]-1 and not failed:
		_expect(_settled_ticks==72,"missed part of the fork stance")
		if not failed:
			print("Slack stance passed on 29 attached and 43 released ticks")
	if failed or f<488 or f>580:
		return
	rig = world.rigs[0]
	for key in [&"BootL",&"BootR",&"HandL",&"HandR"]:
		var at := _joint(key).origin
		var limit := .26 if key in [&"BootL",&"BootR"] else .34
		if _last.has(key):
			_expect(at.distance_to(_last[key])<limit,"%s jumped at %d"%[key,f])
		_last[key] = at
	if f<509:
		return
	_expect(hero.grounded and hero.hooked==(f<538),"lost fork stance at %d"%f)
	if f==537 or f==541:
		var curl := _curl("R")
		_expect(curl>.9 if hero.hooked else curl<.3,"grip missed the slack release at %d"%f)
	if hero.hooked:
		_expect(hero.rope_length>hero.chest().distance_to(hero.swing_pivot)+.12,"lost slack at %d"%f)
	_expect(_on_bark(_joint("BootL")) or _on_bark(_joint("BootR")),"unsupported soles at %d"%f)
	_settled_ticks += 1


func _around_anchor(f: int, last: Dictionary):
	for side in Canopy.Explorer.LABEL:
		var hand := rig.global_basis*_joint("Hand"+side).origin
		if last.has(side):
			_expect(hand.distance_to(last[side])<.14,"grip jumped around the anchor at %d"%f)
		last[side] = hand
		var height := _joint("Knee"+side).origin.y-_joint("Thigh"+side).origin.y
		if f>=80 and f<=86:
			_expect(hero.velocity.y>3. and height>.0,"unfolded while climbing past the anchor at %d"%f)
		if f>=104 and f<=108:
			_expect(hero.velocity.y< -6. and height<-.15,"second tuck on the descent at %d"%f)


func _run(name: String, skin: String, frames: int):
	route = name
	world.camera.auto_pan = true
	await _prepare()
	hero.protection = .0
	hero.tuning.current_path = false
	rig.set_species(skin)
	var old_l := _joint("BootL").origin
	var old_r := _joint("BootR").origin
	var old_wrist := _joint("HandR").origin
	var last := {}
	var low := -1
	for f in frames:
		var before := hero.velocity
		var anchor := hero.swing_pivot
		_input_tick(f)
		await physics_frame
		var bottom := before.y<0. and hero.velocity.y>=0. and hero.hooked and not hero.grounded
		var loaded := (bottom and route in ["release","blue","fast","left"]) or (
				route in ["release","low","left","right","curve"] and f>=50 and hero.rope_acceleration>.0)
		if route=="interrupt" and f>=64:
			_expect(hero.hooked and hero.rope_acceleration>.0 and world.lines[0].visible,
					"lost the second catch at %d"%f)
			loaded = true
		_rope(f,loaded)
		var left := _joint("BootL").origin
		var right := _joint("BootR").origin
		var wrist := _joint("HandR").origin
		var forward := -minf(left.z,right.z)
		if f>0 and route!="lip":
			_expect(maxf(left.distance_to(old_l),right.distance_to(old_r))<.26,"foot jump at %d"%f)
			_expect(wrist.distance_to(old_wrist)<.34,"grip jump at %d"%f)
		old_l = left
		old_r = right
		old_wrist = wrist
		if bottom and route in ["release","blue","fast","left"]:
			low = f
			var hips := _joint("Hip").origin
			_expect(minf(left.z,right.z)>hips.z+.10,"boots still trail the hips at the bottom")
			_expect(maxf(left.y,right.y)<hips.y-.48,"lengthen both legs through the bottom")
		match route:
			"low":
				if f>=69 and f<=77:
					_expect(hero.hooked==(f<70),"let go at the low pass")
					for side in Canopy.Explorer.LABEL:
						_expect(_curl(side)>.9 if f<70 else _curl(side)<.8,"open both hands on input")
						var leg := _joint("Boot"+side).origin-_joint("Thigh"+side).origin
						_expect(leg.z>.17 and leg.y<-.6,"skip the fold on a low release")
			"right","curve":
				if f>=50 and hero.hooked: _around_anchor(f,last)
			"release":
				if f==6: _expect(wrist.y>1.58,"reach for the cast")
				if f==54: _expect(forward<.1 and maxf(left.z,right.z)>.5,"boots trail under load")
				if f==82:
					var split := _joint("KneeR").origin.y-_joint("KneeL").origin.y
					_expect(hero.hooked and split>.06 and split<.18,"small knee lead before the early exit")
				if f==86:
					_expect(hero.hooked and minf(left.y,right.y)>_joint("Hip").origin.y-.4,
							"draw both heels up before the early exit")
				if f==87:
					_expect(not hero.hooked and minf(left.y,right.y)>_joint("Hip").origin.y-.4,
							"keep the interrupted fold on release")
				if f==118: _expect(not hero.grounded and minf(left.y,right.y)<.16,"reach before landing")
				if f==120:
					_expect(hero.grounded and _sole_gap()<.06,"sole at contact")
					last.toe = rig.to_global(rig._frames[rig._bones.BootR]*Vector3(0,-.102,-.148))
				if f>120 and f<=124:
					var toe := rig.to_global(rig._frames[rig._bones.BootR]*Vector3(0,-.102,-.148))
					_expect(toe.distance_to(last.toe)<.005,"toe drift during compression at %d"%f)
			"pivot":
				if f>=70: _expect(forward<.55,"false kick on a falling turn")
			"interrupt":
				if f in [38,46]: _expect(hero.hooked and hero.swing_pivot!=anchor,"immediate recast")
				for key in ["BootL","BootR","Hip"]:
					var point := rig.global_basis*_joint(key).origin
					if f>=36 and f<=52:
						var limit := .065 if key=="Hip" else .18
						_expect(point.distance_to(last[key])<limit,"%s snapped on recast at %d"%[key,f])
					last[key] = point
				var extension := wrist.distance_to(_joint("ArmR").origin)
				if f in [42,50]: _expect(extension<.49,"retract on transfer")
				if f==54: _expect(extension>.55,"reach for the second catch")
			"shelf","outer":
				if f==(81 if route=="shelf" else 108):
					_expect(hero.grounded and hero.hooked and _sole_gap()<.075,"step onto the rim")
			"lip":
				if f==14:
					_expect(hero.hooked and rig._arc.weight==.0 and _curl("R")>.9,"grip the slack line")
				if f==15: _expect(not hero.hooked and hero.velocity.y>10.,"jump off the line")
				if f in [15,16]: _expect(_curl("R")<.8,"open the rope hand on the jump")
				if f==25: _expect(hero.air_braking and rig._arc.brace>.0,"begin braking on input")
				if f==68: _expect(hero.air_braking and maxf(left.z,right.z)<.0,"brace both boots")
	if route in ["release","blue","fast","left"]:
		_expect(low>0,"no low pass")
		print(route," low ",low)
	for key in [KEY_W,KEY_ALT,KEY_E,KEY_A,KEY_D,KEY_SPACE]:
		pad.key(key,false)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func _regrab(cast: int):
	route = "regrab"
	world.camera.auto_pan = true
	await _prepare()
	hero.tuning.current_path = false
	var last := {}
	for f in 58:
		if f==0 or f==cast: pad.key(KEY_W,f==0)
		if f in [cast,cast+10,45]: pad.mouse(MOUSE_BUTTON_XBUTTON1,f==cast or f==45)
		await physics_frame
		if f<cast: continue
		_expect(hero.hooked==(f<cast+10 or f>=45),"missed the quick release or second cast at %d"%f)
		for side in ["L","R"]:
			var hand := rig._frames[rig._bones["Hand"+side]].basis.get_rotation_quaternion()
			if last.has(side):
				_expect(hand.angle_to(last[side])<.47,"wrist snapped on recast at %d"%f)
			last[side] = hand
		if f<41: continue
		for key in [&"BootL",&"BootR"]:
			var at := _joint(key).origin
			if last.has(key):
				_expect(at.distance_to(last[key])<.18,"restarted the running launch on recast at %d"%f)
			last[key] = at
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func _loaded_transfer(tick: int, key: Key):
	route = "release"
	world.camera.auto_pan = true
	await _prepare()
	hero.protection = .0
	hero.tuning.current_path = false
	var previous := Vector3.ZERO
	var origin := Vector3.ZERO
	var worst := .0
	for f in tick+18:
		var anchor := hero.swing_pivot
		_input_tick(f)
		if f==tick:
			pad.key(KEY_ALT,true)
			pad.key(key,true)
		if f==tick+6: pad.key(key,false)
		if f==tick+8: pad.press(KEY_W)
		await physics_frame
		if f<tick-1: continue
		_rope(f,f==tick-1 and tick<=65)
		if f==tick or f==tick+8:
			_expect(hero.hooked and hero.swing_pivot!=anchor,"immediate loaded recast at %d"%f)
		var wrist := _joint("HandL").origin
		if f==tick-1:
			origin = wrist
		else:
			worst = maxf(worst,previous.distance_to(wrist))
		if f==tick+7:
			_expect(wrist.distance_to(origin)>.48,"supporting hand stayed on the old grip")
		previous = wrist
	_expect(worst<.20,"supporting hand jumped %.3f m on %s at %d"%[worst,OS.get_keycode_string(key),tick])
	pad.key(KEY_ALT,false)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func _graze():
	route = "graze"
	await _prepare()
	hero.spawn(Vector3(1.78,2.82,-5.4))
	hero.velocity = Vector3(-12.9,6.9,17.74)
	hero.rotation.y = atan2(-hero.velocity.x,-hero.velocity.z)
	hero.dash_cooldown = .6
	hero.protection = .0
	var touched := false
	var last := {}
	for f in 17:
		await physics_frame
		touched = touched or (hero.grounded and hero.velocity.y>.0)
		for key: StringName in [&"BootL",&"BootR",&"KneeL",&"KneeR"]:
			var at := _joint(key).origin
			if f>0:
				_expect(at.distance_to(last[key])<.32,"%s jumped over the fork at %d"%[key,f])
			last[key] = at
	_expect(touched and not hero.grounded,"no rising contact")
	world.session._eliminate(hero,null)
	for f in 182:
		await physics_frame
		if not hero.dead: break
	_expect(not hero.dead and not hero.ragdoll_active,"did not return")
	for key: StringName in [&"BootL",&"BootR"]:
		_expect(_joint(key).origin.y<.25,key+" carried the tumble into respawn")


func _rebound():
	route = "rebound"
	await _prepare()
	hero.spawn(hero.position+Vector3.UP*3.1)
	hero.velocity = Vector3.DOWN*14.
	var head := Vector3.INF
	for f in 26:
		if f==17: pad.press(KEY_SPACE)
		await physics_frame
		if f==16: _expect(hero.grounded,"missed landing")
		if f==17: _expect(not hero.grounded and hero.velocity.y>9.,"late push-off")
		var at := rig._frames[rig._bones.Head].origin
		if head.is_finite():
			_expect(head.distance_to(at)<.14,"head snapped on rebound at %d"%f)
		head = at


func _coast():
	hero.player_step(1./60.,Vector3.ZERO,Vector2.ZERO,false,Vector3.ZERO,.0)
	hero.rotation.y = .0
	await physics_frame


func _off_axis(f: int, direction: Vector3):
	if f==10:
		var feet := (_joint("BootL").origin+_joint("BootR").origin)*.5
		var drift := rig.global_basis*(feet-_joint("Hip").origin)
		_expect(drift.x*direction.x<-.01,"boots did not lag behind the sideways acceleration")
	if f==20:
		var spine := _joint("Chest").origin-_joint("Hip").origin
		_expect(spine.x*direction.x<-.009,"torso did not bank toward the line")
	if f==110:
		var travel := hero.velocity.slide(Vector3.UP).normalized()
		_expect(-rig.global_basis.z.dot(travel)>.85,"did not turn with the return pass")
		for side in Canopy.Explorer.LABEL:
			var leg := rig.global_basis*(_joint("Boot"+side).origin-_joint("Thigh"+side).origin)
			_expect(leg.dot(travel)<-.35,"boots did not trail on the return pass")


func _pass(radius: float, speed: float, direction := Vector3.FORWARD) -> Dictionary:
	route = "%d m at %d m/s toward %s"%[radius,speed,direction]
	hero.spawn(Vector3(0,80,0))
	hero.hooked = true
	hero.swing_pivot = hero.chest()+Vector3.UP*radius
	hero.rope_length = radius
	hero._take_up = .0
	rig._first = true
	for f in 90: await _coast()
	var boots := [_joint("BootL").origin,_joint("BootR").origin]
	var peak := -INF
	var fold := -1
	var lift := [-1,-1]
	var apex := false
	var passes := 0
	hero.velocity = direction*speed
	for f in (480 if speed>.0 else 180):
		await _coast()
		_expect(hero.hooked and not hero.grounded and world.lines[0].visible,"interrupted hang")
		_rope(f,true)
		if direction.x!=.0: _off_axis(f,direction)
		var lower := INF
		for i in 2:
			var side: String = Canopy.Explorer.LABEL[i]
			var thigh := _joint("Thigh"+side).origin
			var leg := _joint("Knee"+side).origin-thigh
			lower = minf(lower,leg.y)
			if lift[i]<0 and leg.z<=leg.y: lift[i] = f
			if speed==.0:
				var foot := _joint("Boot"+side).origin
				_expect(foot.y<thigh.y-.78 and foot.distance_to(boots[i])<.005,"restless hang")
		peak = maxf(peak,lower)
		if fold<0 and lower>.05: fold = f
		if not apex and hero.velocity.y<.0:
			apex = true
			if speed>=12.: _expect(lower>.08,"lost the tuck at the turn")
		elif apex and hero.velocity.y>=.0:
			passes += 1
			apex = false
			if passes==2: break
	_expect(speed==.0 or passes==2,"missed a reversal")
	return {"peak":peak,"fold":fold,"delay":absi(lift[1]-lift[0])}


func _slowdown():
	var facing := rig.global_rotation.y
	var foot := _joint("BootL").origin
	hero.velocity = hero.velocity.normalized()*4.
	for f in 130:
		await _coast()
		_expect(absf(angle_difference(facing,rig.global_rotation.y))<.15,"spun through a quiet sway")
		var next := _joint("BootL").origin
		_expect(next.distance_to(foot)<.06,"boot jumped on slowdown")
		foot = next
		for side in Canopy.Explorer.LABEL:
			var height := _joint("Knee"+side).origin.y-_joint("Thigh"+side).origin.y
			_expect(height<-.30,"pumped a knee after slowing down")


func _response():
	world.session.set_physics_process(false)
	world.controller.set_physics_process(false)
	world.camera.set_physics_process(false)
	rig.set_species("raccoon")
	await _pass(8.,.0)
	var gentle := await _pass(8.,4.)
	var ordinary := await _pass(8.,12.)
	_expect(ordinary.delay==2,"second thigh should reach 45 degrees two ticks behind the first")
	var fast := await _pass(8.,17.)
	_expect(gentle.peak<-.32,"pumped knees on a gentle sway")
	_expect(ordinary.peak>.14 and absf(ordinary.peak-fast.peak)<.04,"changed full tuck with speed")
	_expect(fast.fold>0 and fast.fold<ordinary.fold,"fast tuck did not arrive sooner")
	await _slowdown()
	var long_pass := await _pass(14.,12.)
	var shallow := await _pass(28.,12.)
	_expect(long_pass.fold>ordinary.fold+8 and shallow.fold>long_pass.fold+8,"long rope tucked early")
	_expect(absf(ordinary.peak-shallow.peak)<.04,"lost the full tuck on a shallow arc")
	await _slowdown()
	var quicker := await _pass(28.,17.)
	_expect(quicker.fold>fast.fold and quicker.fold<shallow.fold-3,"speed lost on a long rope")
	_expect(absf(shallow.peak-quicker.peak)<.04,"overextended the faster gather")
	await _pass(8.,12.,Vector3.LEFT)
	await _pass(8.,12.,(Vector3.RIGHT+Vector3.FORWARD).normalized())


func _play():
	if "--late-return" in args:
		await super()
		return
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	world.add_child(lens)
	pad = Playback.new(root,world)
	hero = world.session.player
	rig = world.rigs[0]
	var previous := Basis(Vector3.UP,.9).scaled(Vector3.ONE*1.00002)
	for pinned in [false,true]:
		var arm := Canopy.Explorer.IK.follow_arm(previous,Basis(Vector3.UP,2.1),pinned,1./60.)
		_expect(arm.is_equal_approx(Basis(Vector3.UP,.9+26./60.)),"arm roll lost its starting pose")
	await _regrab(32)
	await _regrab(24)
	await _run("release","raccoon",125)
	await _run("low","raccoon",90)
	await _loaded_transfer(63,KEY_E)
	await _loaded_transfer(65,KEY_Z)
	await _loaded_transfer(70,KEY_T)
	await _run("blue","panda",72)
	await _run("fast","bear",62)
	await _run("left","squirrel",97)
	await _run("right","bear",99)
	await _run("curve","raccoon",136)
	await _run("interrupt","fox",86)
	await _run("pivot","raccoon",86)
	await _run("shelf","bear",90)
	await _run("outer","panda",167)
	await _run("lip","fox",70)
	await _graze()
	await _rebound()
	await _response()
	print("Swing poses  ",failures," failures")
	world.shutdown(1 if failed else 0)


func _unarmed() -> bool:
	return true
