extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Controls := preload("res://scripts/playback.gd")
const Gear := preload("res://scripts/explorer_gear.gd")
const Kit := Canopy.Duel.Arsenal
const TAKES := ["No attack","Rifle","Laser","Sword","Controller"]
var world: Canopy
var pad: Controls
var hero: Canopy.Duel.Climber
var baseline: Array[Vector3] = []
var velocities: Array[Vector3] = []
var failures := 0
var side: Camera3D
var active := 0
var steer := 0
var last_socket := Vector3.INF
var socket := Vector3.INF
var cable_gap := .0
var cable_draws := 0
var clearance := INF
var flare_gap := .0
var flashes := 0
var target := Vector3.INF
var tracers := 0
var launch_gap := .0
var impact_gap := .0


func _initialize():
	_play.call_deferred()


func expect(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(TAKES[active]+" "+label)


func _axis(axis: JoyAxis,value: float):
	var e := InputEventJoypadMotion.new()
	e.device = 27
	e.axis = axis
	e.axis_value = value
	root.push_input(e)


func _button(button: JoyButton,down: bool):
	var e := InputEventJoypadButton.new()
	e.device = 27
	e.button_index = button
	e.pressed = down
	root.push_input(e)


func _track():
	var camera := world.camera
	var opponent := world.session.actors[2]
	var sight := camera.position.direction_to(opponent.chest()+Vector3.UP*.29)
	var yaw := atan2(-sight.x,-sight.z)
	var delta := Vector2(angle_difference(yaw,camera.rotation.y),camera.rotation.x-asin(sight.y))
	if active==4:
		var amount := (delta*60./Canopy.Controller.TURN_RATE).limit_length()
		var stick := amount.normalized()*lerpf(Canopy.Controller.LOOK_DEADZONE,1.,pow(amount.length(),1./1.66))
		_axis(JOY_AXIS_RIGHT_X,stick.x)
		_axis(JOY_AXIS_RIGHT_Y,stick.y)
	else:
		pad.move(delta.limit_length(.044)/Canopy.Controller.RADIANS_PER_PIXEL)


func _move(f: int):
	if f==0 or f==32:
		if active==4:
			_axis(JOY_AXIS_LEFT_Y,-1. if f==0 else .0)
		else:
			pad.key(KEY_W,f==0)
	if f==32 or f==185:
		if active==4:
			_button(JOY_BUTTON_LEFT_SHOULDER,f==32)
		else:
			pad.mouse(MOUSE_BUTTON_XBUTTON1,f==32)
	if f==42 or f==177:
		if active==4:
			_axis(JOY_AXIS_TRIGGER_LEFT,1. if f==42 else .0)
		else:
			pad.mouse(MOUSE_BUTTON_RIGHT,f==42)
	if f==43 or f==92:
		if active==4:
			_axis(JOY_AXIS_RIGHT_X,1. if f==43 else .0)
	if f>=43 and f<92 and active!=4:
		pad.move(Vector2(.064/.00244,.0))
	if f>=92 and f<161:
		_track()
	if steer!=0 and f in [106,130]:
		if active==4:
			_axis(JOY_AXIS_LEFT_X,float(steer) if f==106 else .0)
		else:
			pad.key(KEY_D if steer>0 else KEY_A,f==106)
	if f==161 and active==4:
		_axis(JOY_AXIS_RIGHT_X,.0)
		_axis(JOY_AXIS_RIGHT_Y,.0)
	if f==95 or f==161:
		if active==4:
			_axis(JOY_AXIS_TRIGGER_RIGHT,1. if f==95 else .0)
		elif active>0:
			pad.mouse(MOUSE_BUTTON_LEFT,f==95)
	if active==3 and f in [96,128]:
		pad.mouse(MOUSE_BUTTON_LEFT,f==128)


func _sample(draw: bool):
	if not hero.hooked:
		last_socket = Vector3.INF
		socket = Vector3.INF
		return
	var line := world.lines[0]
	if not draw:
		last_socket = socket
		var gear := world.rigs[0].armed.gear
		socket = gear.reel.global_transform*Gear.SOCKET
		var hilt := world.rigs[0].to_global(gear._tool.origin)
		var tip := hero.kit.blade[-1] if hero.kit.weapon==Kit.Weapon.SWORD else hero.kit.muzzle
		var gap := Geometry3D.get_closest_points_between_segments(socket,hero.swing_pivot,hilt,tip)
		clearance = minf(clearance,gap[0].distance_to(gap[1]))
	elif last_socket.is_finite() and line.rope.is_visible_in_tree():
		var outlet := last_socket.lerp(socket,Engine.get_physics_interpolation_fraction())
		var end := line.rope.global_transform*(Vector3.DOWN*.5)
		cable_gap = maxf(cable_gap,end.distance_to(outlet))
		cable_draws += 1
		if world.combat_effects and hero.kit.weapon==Kit.Weapon.RIFLE:
			var light := world.combat_effects._lights[0]
			if light.is_visible_in_tree():
				var rifle := world.rigs[0].armed.gear._tools[Kit.Weapon.RIFLE]
				var barrel := rifle.get_global_transform_interpolated()*Gear.MUZZLES[Kit.Weapon.RIFLE]
				flare_gap = maxf(flare_gap,light.global_position.distance_to(barrel))
				flashes += 1
				if target.is_finite():
					var tracer := world.combat_effects._tracers[0]
					expect(tracer.is_visible_in_tree(),"visible tracer on each shot")
					launch_gap = maxf(launch_gap,tracer.global_position.distance_to(barrel))
					impact_gap = maxf(impact_gap,tracer.to_global(Vector3.FORWARD).distance_to(target))
					target = Vector3.INF
					tracers += 1


func _weight_shift(rig: Canopy.Explorer):
	var direction := hero.velocity.slide(Vector3.UP).normalized()
	var stride := Vector2.ZERO
	var flex := Vector2.ZERO
	for i in 2:
		var side := "L" if i==0 else "R"
		var hip := rig.to_global(rig._frames[rig._bones["Thigh"+side]].origin)
		var knee := rig.to_global(rig._frames[rig._bones["Knee"+side]].origin)
		var ankle := rig.to_global(rig._frames[rig._bones["Boot"+side]].origin)
		flex[i] = rad_to_deg((knee-hip).angle_to(ankle-knee))
		stride[i] = (ankle-hip).dot(direction)
	print("Knee bend ",flex," degrees, ankle travel ",stride," m")
	expect(flex.x>15. and flex.y>15. and absf(stride.x-stride.y)>.1,"knees stagger along travel while aiming back")


func _prepare():
	cable_gap = .0
	cable_draws = 0
	clearance = INF
	flare_gap = .0
	flashes = 0
	target = Vector3.INF
	tracers = 0
	launch_gap = .0
	impact_gap = .0
	world.session.bot_random.seed = 16
	world.start(false)
	world.arena.changes_sky = false
	for brain in world.session._brains:
		brain.wait = 100.
	world.session.actors[2].spawn(Canopy.Grove.STATIONS[4]+Vector3.FORWARD*1.4)
	hero.tuning.current_path = false
	for tick in 62:
		if tick==15 and active in [2,3]:
			pad.press(KEY_2 if active==2 else KEY_3)
		await physics_frame
	if active==4:
		world.controller._connection(27,true)


func _take():
	await _prepare()
	var peak := .0
	var distance := .0
	var difference := .0
	var contact := .0
	var spacing := INF
	var backwards := 0
	var action := false
	var anchor := Vector3.INF
	var rig := world.rigs[0]
	var kit := hero.kit
	var start := Engine.get_process_frames()
	print("Crossing ",active," frame ",start)
	for tick in 235:
		_move(tick)
		await physics_frame
		if side:
			var at := hero.chest()
			side.position = at+Vector3(3.93,.12,-.32)
			side.look_at(at)
		if active==0:
			baseline.append(hero.position)
			velocities.append(hero.velocity)
		else:
			distance = maxf(distance,hero.position.distance_to(baseline[tick]))
			difference = maxf(difference,hero.velocity.distance_to(velocities[tick]))
		peak = maxf(peak,hero.velocity.length())
		if tick==34:
			anchor = hero.swing_pivot
		if tick==119:
			_weight_shift(rig)
		if steer>0 and tick==129:
			expect(hero.hooked and hero.velocity.x>8. and hero.position.x>-.5,"steer right during the backward pass")
			print("Right steering ",hero.velocity.x," m/s while attached")
		if tick>=100 and tick<161:
			var boots := rig.global_basis*(rig._frames[rig._bones.BootR].origin-rig._frames[rig._bones.BootL].origin)
			var travel := hero.velocity.slide(Vector3.UP).normalized()
			spacing = minf(spacing,Vector2(boots.dot(travel),boots.y).length())
		if tick in [34,100,170]:
			expect(hero.hooked and hero.swing_pivot==anchor,"same grapple throughout the turn")
		if tick>=95 and tick<161 and hero.hooked:
			if kit.aim_dir.dot(hero.velocity.normalized())<-.45 and kit.aim_dir.dot(hero.chest().direction_to(hero.swing_pivot))<.8:
				backwards += int(kit.firing)
			action = action or kit.fired or kit.beam or kit.sword_phase==Kit.Phase.ACTIVE
			var hand := rig._frames[rig._bones.HandR]*Vector3(-.037,-.078,.004)
			var goal := Vector3.ZERO if kit.weapon==2 else Gear.TRIGGER
			contact = maxf(contact,hand.distance_to(rig.armed.gear._tool*goal))
	expect(distance<.003 and difference<.003,"route or steering changed")
	expect(peak>18. and not hero.dead and not hero.hooked,"fast crossing and release")
	expect(action==(active>0),"attack while swinging")
	if active in [1,2,4]:
		expect(backwards>=15,"fire backward while attached to a different target")
		print("Rear opponent ",world.session.actors[2].position," damage ",world.session.damage[0])
		expect(world.session.damage[0]>.0,"hit the opponent behind the swing")
	expect(contact<.025,"right hand contact")
	print("Closest side view ankle separation ",spacing," m")
	expect(spacing>.2,"front and trailing boot separate in profile through the low swing")
	print("Cable ",cable_gap," m over ",cable_draws," frames, weapon clearance ",clearance," m")
	expect(clearance>.10 and is_finite(clearance),"blade and barrel stay clear of the cable")
	var draws := Engine.get_process_frames()-start
	expect(cable_gap<.01 and draws>0 and cable_draws*235>=130*draws,"cable follows the harness between physics steps")
	if world.combat_effects and active in [1,4]:
		print("Muzzle light ",flare_gap," m over ",flashes," draws")
		expect(flashes>0 and flare_gap<.005,"muzzle light stays on moving barrel")
		print("Tracers ",tracers," shots, muzzle gap ",launch_gap," m, impact gap ",impact_gap," m")
		expect(tracers==hero.kit.rounds and launch_gap<.005 and impact_gap<.005,"tracers from barrel to impact")
	print(TAKES[active],"  peak ",peak," m/s  deviation ",distance," m / ",difference," m/s  backwards ",backwards," frames  grip ",contact," m")


func _transfer():
	active = 1
	await _prepare()
	var immediate := "--immediate" in OS.get_cmdline_user_args()
	var kit := hero.kit
	var gear := world.rigs[0].armed.gear
	var first := Vector3.INF
	var pace := INF
	var after := 0
	var rig := world.rigs[0]
	var wrist := Vector3.INF
	var largest := .0
	var phases: Array[String] = []
	world.session.cue.connect(func(i,kind,_at,_dir):
		if i==0 and kind in Kit.RELOAD_CUES:
			phases.append(kind))
	print("Run frame ",Engine.get_process_frames())
	if "--side" in OS.get_cmdline_user_args():
		side = Camera3D.new()
		rig.add_child(side)
		side.position = Vector3(-1.46,1.54,-1.18)
		side.look_at(rig.to_global(Vector3(.0,1.27,-.205)),rig.global_basis.y)
		side.fov = 44.
		side.near = .04
		world.hud.hide()
		world.trace.hide()
	for tick in 451:
		if side and tick==224:
			side.make_current()
			side.reset_physics_interpolation()
		if tick<=185:
			_move(tick)
		if tick>=182 and tick<286:
			pad.aim(PI,.16)
		match tick:
			185:
				pad.key(KEY_S,true)
				pad.key(KEY_D,true)
			222: pad.key(KEY_D,false)
			241: pad.key(KEY_A,true)
			251: pad.press(KEY_R)
			285:
				pad.key(KEY_S,false)
				pad.key(KEY_A,false)
				pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
			423: pad.engage(false)
		if immediate and tick in [286,287]:
			pad.mouse(MOUSE_BUTTON_LEFT,tick==286)
		elif not immediate and tick>=286 and tick<423:
			pad.engage(true,.082,2)
		await physics_frame
		if tick in range(284,291):
			var hand := rig._frames[rig._bones.HandL].origin
			if wrist.is_finite():
				largest = maxf(largest,wrist.distance_to(hand))
			wrist = hand
		match tick:
			140:
				first = hero.swing_pivot
				expect(hero.hooked and kit.firing and kit.aim_dir.dot(hero.velocity.normalized())<-.45,"opening backward fire")
			250:
				expect(hero.grounded and hero.velocity.length()>11. and kit.loaded==19,"running landing after the volley")
				expect(world.session.damage[0]>.0 and not world.session.actors[2].dead,"wound the rival on the first pass")
			284:
				expect(not gear._mag.transform.is_equal_approx(gear._tools[0].transform),"remove the magazine while running")
			285:
				expect(hero.hooked and not hero.grounded and hero.swing_pivot.distance_to(first)>3.,"cast to a new branch")
				expect(kit.reload_left==.0 and kit.loaded==19 and kit.reserve==90,"recast keeps 19/90")
				expect(gear._mag.transform.is_equal_approx(gear._tools[0].transform),"recast restores the magazine")
				print("Recast frame ",Engine.get_process_frames()," speed ",hero.velocity.length()," ammo ",kit.loaded,"/",kit.reserve)
			286:
				if immediate:
					expect(kit.fired and kit.loaded==18 and kit.reserve==90 and hero.hooked,"return fire on tick after recast")
					print("Return fire ",kit.fired," magazine ",kit.loaded,"/",kit.reserve)
			290:
				var palm := rig._frames[rig._bones.HandL]*Vector3(.037,-.078,.004)
				expect(largest<.165 and palm.distance_to(gear._tool*Gear.FOREGRIP)<.005,"smooth return to foregrip")
				if immediate:
					return
		if tick>=251 and tick<285:
			pace = minf(pace,hero.velocity.length())
			expect(hero.grounded and kit.reload_left>.0 and kit.loaded==19,"reload along the branch")
		if tick>285 and hero.hooked and kit.fired:
			after += 1
	expect(pace>10. and phases==["magazine_out"],"keep the running stride and stop the reload sounds")
	expect(after>0 and after+kit.loaded==19 and kit.reserve==90,"resume fire from the interrupted magazine")
	expect(world.session.scores[0]==1 and world.session.actors[2].dead,"finish the same rival on the second line")
	print("Minimum run speed ",pace," m/s, ",after," shots after recast, ",phases)
	print("Peak wrist step during recast ",largest," m")


func _trunk():
	active = 1
	steer = -1
	await _prepare()
	var touched := false
	var nearest := INF
	var camera := world.camera
	for tick in 186:
		_move(tick)
		await physics_frame
		if tick<130:
			continue
		if tick<185:
			expect(hero.hooked,"stay connected through the trunk deflection")
		nearest = minf(nearest,camera.position.distance_to(hero.chest()))
		if hero.get_slide_collision_count()>0:
			touched = touched or hero.get_slide_collision(0).get_collider().name==&"Heartwood"
		expect(world.session.cover(hero.chest(),camera.position).is_empty(),"keep the lens on the near side of the trunk")
	expect(touched and nearest<1. and hero.velocity.x>10.,"glance off solid bark while turning left")
	expect(camera.hero_visible and camera.distance>3. and not hero.hooked,"return to chase view after clearing the trunk")


func _reversal():
	world.session.bot_random.seed = 16
	world.start(false)
	for brain in world.session._brains:
		brain.wait = 100.
	if side:
		side.make_current()
		side.near = .04
		hero.tuning.current_path = false
	var pivot := Vector3.INF
	var turning := false
	var started := 0
	for tick in range(-33,265):
		if tick==0 or tick==210:
			pad.mouse(MOUSE_BUTTON_XBUTTON1,tick==0)
			print("Cast" if tick==0 else "Release"," frame ",Engine.get_process_frames())
			if tick==0:
				started = Engine.get_process_frames()
		await physics_frame
		if side:
			var at := hero.chest()
			side.position = at+Vector3(-2.94,.87,-1.94)
			side.look_at(at)
		if tick==81:
			expect(hero.hooked and hero.velocity.z< -12.,"accelerate into the outward swing")
			pivot = hero.swing_pivot
		if tick in range(81,210):
			expect(hero.hooked and hero.swing_pivot==pivot,"hold the same swing pivot through reversal")
			if not turning and hero.velocity.z>=.0:
				turning = true
				print("Backswing frame ",Engine.get_process_frames()," speed ",hero.velocity)
		if tick==209:
			expect(turning and hero.velocity.z>14.,"accelerate back before release")
		if tick==210:
			expect(not hero.hooked and hero.velocity.z>14.,"carry return speed into flight")
			var draws := Engine.get_process_frames()-started
			print("Reversal cable ",cable_gap," m over ",cable_draws," draws")
			expect(cable_gap<.01 and cable_draws>draws*.9,"line leaves the harness through the turn")


func _crossings(turn: int):
	steer = turn
	baseline.clear()
	velocities.clear()
	for take in TAKES.size():
		active = take
		await _take()


func _play():
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	world.controller.playback = true
	root.add_child(world)
	current_scene = world
	if world.sounds:
		world.sounds.set_music(false)
	var shield := preload("./capture_input.gd").new()
	shield.pad_device = 27
	root.add_child(shield)
	hero = world.session.player
	world.session.cue.connect(func(i,kind,_at,_dir):
		if i==0 and kind=="rifle" and not hero.kit.barrel_blocked:
			target = hero.kit.impact)
	var witness := preload("./pose_watch.gd").new(_sample)
	witness.process_priority = 24
	root.add_child(witness)
	pad = Controls.new(root,world)
	if "--transfer" in OS.get_cmdline_user_args():
		await _transfer()
		print("Armed transfer  ",failures," failures")
		world.shutdown(int(failures!=0))
		return
	if "--side" in OS.get_cmdline_user_args():
		side = Camera3D.new()
		root.add_child(side)
		side.current = true
		world.hud.hide()
		world.trace.hide()
		side.fov = 45.
	if "--reversal" in OS.get_cmdline_user_args():
		await _reversal()
	else:
		if Engine.get_write_movie_path().is_empty():
			await _trunk()
			await _crossings(0)
		await _crossings(1)
	print("Armed crossings  ",failures," failures")
	world.shutdown(int(failures!=0))
