extends "./traversal.gd"
## Test the rendered joints, soles and rope ends on the same input as the films.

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


func _rope(tick: int, stacked := false):
	var link := world.lines[0]
	if not link.visible:
		return
	_expect(link.rope.visible==hero.hooked,"line visibility at %d"%tick)
	if not hero.hooked:
		return
	# Headless runs have no drawing pass between physics ticks.
	link._process(.0)
	var a := link.rope.global_transform*(Vector3.DOWN*.5)
	var b := link.rope.global_transform*(Vector3.UP*.5)
	var grip := rig.get_global_transform_interpolated()*_joint("HandR")*Canopy.Explorer.PALM
	var segment := Geometry3D.get_closest_point_to_segment(grip,a,b)
	_expect(grip.distance_to(segment)<.002,"rope off glove at %d"%tick)
	_expect(b.distance_to(hero.anchor)<a.distance_to(hero.anchor),"rope direction at %d"%tick)
	if stacked:
		var palm := Canopy.Explorer.PALM
		palm.x *= -1.
		var lower := rig.get_global_transform_interpolated()*_joint("HandL")*palm
		_expect(lower.distance_to(Geometry3D.get_closest_point_to_segment(lower,a,b))<.025,
				"supporting glove off rope")
		_expect(b.distance_to(hero.anchor)<.002,"line stopped short of wood")


func _sole_gap() -> float:
	var nearest := INF
	for key in [&"BootL",&"BootR"]:
		var sole := rig.to_global(_joint(key)*Vector3(0,-.107,0))
		var hit := world.session._ray(sole+Vector3.UP*.25,sole+Vector3.DOWN*.25)
		if hit and hit.normal.y>.55:
			nearest = minf(nearest,absf(sole.y-hit.position.y))
	return nearest


func _on_bark(boot: Transform3D) -> bool:
	# The capsule can stand on a curved lip while a toe clips the visible
	# bark. Sample heel, midsole and toe of the same boot against its mesh.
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
		var curl := _joint(&"HandR").basis.y.angle_to(_joint(&"GripR").basis.y)
		_expect(curl>.9 if hero.hooked else curl<.3,"grip missed the slack release at %d"%f)
	if hero.hooked:
		_expect(hero.rope_length>hero.chest().distance_to(hero.anchor)+.12,"lost slack at %d"%f)
	_expect(_on_bark(_joint("BootL")) or _on_bark(_joint("BootR")),"unsupported soles at %d"%f)
	_settled_ticks += 1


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
	var low := -1
	var peak := -1
	var width := 0
	var reach := .0
	for f in frames:
		var before := hero.velocity
		var anchor := hero.anchor
		_input_tick(f)
		await physics_frame
		_rope(f,route=="release" and f in [55,65])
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
		if route in ["release","blue","fast","left"]:
			if before.y<0. and hero.velocity.y>=0. and hero.hooked and not hero.grounded:
				low = f
			if hero.hooked and forward>.58:
				width += 1
				if forward>reach:
					reach = forward
					peak = f
		match route:
			"release":
				if f==6: _expect(wrist.y>1.58,"reach for the cast")
				if f==54: _expect(forward<.1 and maxf(left.z,right.z)>.5,"boots trail under load")
				if f in [77,87]:
					_expect(hero.hooked==(f<87) and maxf(left.z,right.z)>.23 and forward>.43
							and _joint("HandL").origin.distance_to(wrist)>.9,"open on the rising exit")
				if f==118: _expect(not hero.grounded and minf(left.y,right.y)<.16,"reach before landing")
				if f==120: _expect(hero.grounded and _sole_gap()<.06,"sole at contact")
			"pivot":
				if f>=70: _expect(forward<.55,"false kick on a falling turn")
			"interrupt":
				if f in [38,46]: _expect(hero.hooked and hero.anchor!=anchor,"immediate recast")
				var extension := wrist.distance_to(_joint("ArmR").origin)
				if f in [42,50]: _expect(extension<.49,"retract on transfer")
				if f==54: _expect(extension>.55,"reach for the second catch")
			"shelf","outer":
				if f==(81 if route=="shelf" else 108):
					_expect(hero.grounded and hero.hooked and _sole_gap()<.075,"step onto the rim")
			"lip":
				if f==15: _expect(not hero.hooked and hero.velocity.y>10.,"jump off the line")
				if f==68: _expect(hero.air_braking and maxf(left.z,right.z)<.0,"brace both boots")
	if route in ["release","blue","fast","left"]:
		_expect(low>0 and absi(peak-low)<=1 and reach>.70,"kick at bottom")
		_expect(width>=5 and width<=7,"kick duration")
		print(route," low ",low," peak ",peak," extended ",width)
	for key in [KEY_W,KEY_ALT,KEY_E,KEY_A,KEY_SPACE]:
		pad.key(key,false)
	pad.mouse(MOUSE_BUTTON_LEFT,false)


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
		var anchor := hero.anchor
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
			_expect(hero.hooked and hero.anchor!=anchor,"immediate loaded recast at %d"%f)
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
	pad.mouse(MOUSE_BUTTON_LEFT,false)


# Clip the sloping bough while rising in a dash, then tumble off the fork.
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
	for f in 120:
		await physics_frame
		if not hero.dead: break
	_expect(not hero.dead and not hero.ragdoll_active,"did not return")
	for key: StringName in [&"BootL",&"BootR"]:
		_expect(_joint(key).origin.y<.25,key+" carried the tumble into respawn")


# Jump at the bottom of a hard landing, while the chest is still folded.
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
	# Small scale drift in a composed arm frame must not snap the wrist to identity.
	var previous := Basis(Vector3.UP,.9).scaled(Vector3.ONE*1.00002)
	for pinned in [false,true]:
		var arm := Canopy.Explorer.IK.follow_arm(previous,Basis(Vector3.UP,2.1),pinned,1./60.)
		_expect(arm.is_equal_approx(Basis(Vector3.UP,.9+26./60.)),"arm roll lost its starting pose")
	await _run("release","raccoon",124)
	await _loaded_transfer(63,KEY_E)
	await _loaded_transfer(65,KEY_Q)
	await _loaded_transfer(70,KEY_R)
	await _run("blue","panda",72)
	await _run("fast","bear",62)
	await _run("left","squirrel",97)
	await _run("right","bear",99)
	await _run("interrupt","fox",64)
	await _run("pivot","raccoon",86)
	await _run("shelf","bear",90)
	await _run("outer","panda",167)
	await _run("lip","fox",70)
	await _graze()
	await _rebound()
	print("Swing poses  ",failures," failures")
	world.shutdown(1 if failed else 0)
