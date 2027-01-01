extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Controls := preload("res://scripts/playback.gd")
const Duel := Canopy.Duel
const Kit := Duel.Arsenal
var world: Canopy
var session: Duel
var hero: Duel.Climber
var rival: Duel.Climber
var pad: Controls
var close: Camera3D
var sounds: Array[String] = []
var failures := 0
var spark := Vector3.INF


func _initialize():
	_play.call_deferred()


func expect(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)


func _stage(distance: float):
	world.start(false)
	for brain in session._brains:
		brain.wait = 100.
	world.arena.changes_sky = false
	var floor := Canopy.Canyon.LAUNCH+Vector3(0,.05,2.)
	hero.spawn(floor)
	rival.spawn(floor+Vector3.FORWARD*distance)
	hero.protection = .0
	rival.protection = .0
	rival.rotation.y = PI
	session._shooters[2].sight = Vector3.BACK
	world.camera.start(false)
	world.camera.yaw = .0
	world.camera.pitch = -.065
	world.camera.auto_pan = false
	if close:
		close.position = hero.chest()+Vector3(maxf(2.95,distance*1.08),.28,-.56*distance)
		close.look_at(hero.chest()+Vector3.FORWARD*distance*.51)
		close.fov = 43.
		close.reset_physics_interpolation()
	sounds.clear()


func _aim(height := .19):
	var toward := world.camera.position.direction_to(rival.chest()+Vector3.UP*height)
	pad.aim(atan2(-toward.x,-toward.z),asin(toward.y))


func _rifles():
	_stage(3.6)
	print("Rifles frame ",Engine.get_process_frames())
	var flinch := .0
	var rig := world.rigs[2]
	var shoulder := .0
	var pulses := 0
	var brace_low := INF
	var brace_high := -INF
	for tick in 385:
		match tick:
			12,235: pad.mouse(MOUSE_BUTTON_RIGHT,true)
			38,252: pad.mouse(MOUSE_BUTTON_LEFT,true)
			67,347: pad.mouse(MOUSE_BUTTON_LEFT,false)
			71,351: pad.mouse(MOUSE_BUTTON_RIGHT,false)
			79: pad.press(KEY_R)
			203: pad.press(KEY_2)
		if (tick<71 or tick>=235) and not rival.dead:
			_aim(.7 if tick>=286 else .19)
		if close and tick>=75 and tick<204:
			var t := smoothstep(75.,204.,tick)
			close.position = hero.chest()+Vector3(-1.29-.22*t,.34,-1.34+.47*t)
			close.look_at(hero.chest()+Vector3(0,.32,-.34))
			if tick==75:
				close.reset_physics_interpolation()
		if close and tick==204:
			close.position = hero.chest()+Vector3(3.47,.57,-2.44)
			close.look_at(hero.chest()+Vector3.FORWARD*1.96)
			close.reset_physics_interpolation()
		await physics_frame
		flinch = maxf(flinch,rig._pain)
		var arm := rig._frames[rig._bones.ArmL].origin.y
		var tilt := rig._frames[rig._bones.Chest].basis.x.y
		if tick>=38 and tick<=67 and shoulder-arm>.02:
			pulses += 1
		if tick>=266 and tick<286:
			brace_low = minf(brace_low,arm)
			brace_high = maxf(brace_high,arm)
		shoulder = arm
		match tick:
			39:
				expect(pulses==1 and absf(tilt)<.01,"struck arm leads the torso")
			42:
				expect(tilt>.02,"chest follows the struck arm")
			68:
				print("Rifle hits ",session.damage[0]," HP, ",hero.kit.rounds," shots, ",pulses," pulses")
				expect(hero.kit.loaded==25 and is_equal_approx(rival.kit.hp,76.) and flinch>.12 and pulses==5,"five arm hits for 24 HP")
			187:
				expect(hero.kit.loaded==30 and hero.kit.reserve==85,"standing magazine change")
				expect(sounds.count("magazine_out")==1 and sounds.count("seat")==1,"one removal and one seat")
			285:
				print("Laser shoulder travel while braced ",brace_high-brace_low," m")
				expect(tilt>.035 and brace_high-brace_low<.015,"settle into one brace under continuous fire")
			348:
				expect(rival.dead and rival.ragdoll_active and session.scores[0]==1,"tracking beam into a ragdoll")
				expect(hero.kit.recoil==Vector2.ZERO and hero.kit.charge>.5,"no laser kick")
	print("Rifle and beam cues ",sounds," HP ",rival.kit.hp)


func _check_block():
	for id in [0,2]:
		var gear := world.rigs[id].armed.gear
		var sword := gear._tools[Kit.Weapon.SWORD]
		var point := sword.to_local(spark)
		var gap := INF
		for k in range(1,Kit.EDGE.size()):
			var near := Geometry3D.get_closest_point_to_segment(point,Kit.EDGE[k-1],Kit.EDGE[k])
			gap = minf(gap,near.distance_to(point))
		print("Guard edge ",id," to spark ",gap," m")
		expect(gap<.025,"sparks on both cutting edges")
	expect(spark.distance_to(hero.chest())>.48,"guard clear of the tunic")
	spark = Vector3.INF


func _swords():
	_stage(1.68)
	print("Sword frame ",Engine.get_process_frames())
	pad.press(KEY_3)
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	session._active = true
	session._brains[2].wait = 8.
	var start := hero.position
	var rig := world.rigs[0]
	var target := world.rigs[2]
	var rest := Vector3.ZERO
	var yield_distance := .0
	var peak := -INF
	var low := INF
	var toes: Array[Vector3] = []
	var slip := .0
	for tick in 255:
		if tick==88:
			pad.mouse(MOUSE_BUTTON_RIGHT,false)
			session._brains[2].wait = 100.
		if tick in [99,100,144,171]:
			pad.mouse(MOUSE_BUTTON_LEFT,tick in [99,144])
		if tick<170:
			_aim()
		await physics_frame
		if spark.is_finite():
			_check_block()
		if tick>=108 and tick<=128:
			var chest := target.to_global(target._frames[target._bones.Chest].origin)-rival.position
			if tick==108:
				rest = chest
			yield_distance = maxf(yield_distance,(chest-rest).dot(rival.kit.hit_dir))
			if tick==128:
				print("Light cut chest travel ",yield_distance," m, recovery error ",chest.distance_to(rest)," m")
				expect(yield_distance>.08 and chest.distance_to(rest)<.04,"defender absorbs the cut and regains balance")
		if tick>=144 and tick<=185:
			for i in 2:
				var boot := rig._frames[rig._bones[&"BootL" if i==0 else &"BootR"]]
				var toe := rig.to_global(boot*Vector3(0,-.102,-.148))
				if tick==144:
					toes.append(toe)
				slip = maxf(slip,toe.distance_to(toes[i]))
			if hero.kit.sword_phase==Kit.Phase.ACTIVE:
				var height := rig._frames[rig._bones.Hip].origin.y
				peak = maxf(peak,height)
				low = minf(low,height)
		match tick:
			20: start = hero.position
			87:
				print("Guard ",sounds," HP ",hero.kit.hp)
				expect(hero.kit.hp==100. and sounds.count("guard")==2,"guard both alternating cuts")
			128:
				print("After light ",rival.kit.hp," HP")
				expect(rival.kit.hp==60. and hero.kit.struck.size()==1,"one light hit with the animated blade")
			185:
				expect(rival.dead and session.scores[0]==1 and session.damage[0]==100.,"heavy finisher and actual damage")
				expect(hero.position.distance_to(start)<.015,"no lunge during either attack")
				print("Heavy downswing hip travel ",peak-low," m, toe slip ",slip," m")
				expect(peak-low>.045 and slip<.035,"heavy cut settles on planted feet")
	print("Sword exchange ",sounds," HP ",rival.kit.hp)


func _miss():
	_stage(3.25)
	pad.press(KEY_3)
	print("Miss frame ",Engine.get_process_frames())
	for tick in 68:
		_aim()
		if tick in [30,31]:
			pad.mouse(MOUSE_BUTTON_LEFT,tick==30)
		await physics_frame
	expect(sounds.count("light")==1 and rival.kit.hp==100. and hero.kit.struck.is_empty(),"follow through outside reach")


func _reactions():
	_stage(4.)
	var rig := world.rigs[2]
	if close:
		close.position = rival.chest()+Vector3(-.33,.34,2.68)
		close.look_at(rival.chest()+Vector3.UP*.06)
		close.reset_physics_interpolation()
	print("Reactions frame ",Engine.get_process_frames())
	var boxes := Duel.Hurtboxes.new()
	for tick in 24:
		await physics_frame
	for joint: int in [0,1,9]:
		for side: float in [-1.,1.]:
			if joint==9 and side>0:
				continue
			boxes.sample(rig,rival.chest())
			var center := boxes.starts[joint].lerp(boxes.ends[joint],.5)
			var right := rig.global_basis.x
			var ray := -rig.global_basis.z if joint==1 else rig.global_basis.z
			var from := center+right*side*(.08 if joint<2 else .0)-ray*.66
			var distance := boxes.trace(from,ray,1.)
			var zone: String = Duel.Hurtboxes.NAMES[joint]
			expect(distance<INF and boxes.zone==zone,"exposed "+zone)
			if not is_finite(distance) or boxes.zone!=zone:
				continue
			var bone: int = rig._bones.Head if joint==0 else rig._bones.Chest
			var start := rig._frames[bone].basis.x.y
			var knee := rig._frames[rig._bones.KneeL].origin
			var hit := {"victim":2,"position":from+ray*distance,"zone":boxes.zone,"side":boxes.side}
			session._gun_contact(0,hit,ray,6.,"rifle",.5)
			await physics_frame
			expect(rival.kit.hit_zone==zone and rival.kit.hit_side==side,"react on the struck side of "+zone)
			print("Reaction ",zone," side ",side," result ",rival.kit.hit_side," HP ",rival.kit.hp)
			for tick in 34:
				await physics_frame
				if tick==0 and joint==9:
					var step := knee.distance_to(rig._frames[rig._bones.KneeL].origin)
					expect(step>.02 and absf(rig._frames[bone].basis.x.y-start)<.01,"struck knee leads the torso")
				if tick==3:
					var tilt := rig._frames[bone].basis.x.y-start
					print("Tilt ",zone," ",tilt)
					expect(tilt*side<-.025,"opposing tilt on "+zone)


func _fall(swing: bool):
	world.start(false)
	world.camera.auto_pan = true
	for brain in session._brains:
		brain.wait = 100.
	if swing:
		for tick in 62:
			await physics_frame
	var impact := 115 if swing else 18
	print("Death on ",("rope" if swing else "foot")," frame ",Engine.get_process_frames())
	var velocity := Vector3.ZERO
	var start := Vector3.ZERO
	var hidden := 0
	var gap := .0
	var eye := world.camera
	var step := .0
	var turn := .0
	for tick in impact+97:
		if tick==0:
			pad.key(KEY_W,true)
		if tick==32 and swing:
			pad.key(KEY_W,false)
			pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
		if tick==impact:
			velocity = hero.release_velocity() if hero.hooked else hero.velocity
			start = hero.chest()
			expect(hero.hooked==swing and velocity.length()>(20. if swing else 9.),"fast lethal contact")
			session._events.append(Duel.Contact.new(1,0,.94,100.,Vector3.RIGHT,start,"torso","rifle"))
		var previous := eye.transform
		await physics_frame
		if close:
			close.position = hero.chest()+Vector3(3.95,.3,-.44)
			close.look_at(hero.chest())
			if tick==0:
				close.reset_physics_interpolation()
		if tick==impact:
			print("Last velocity ",velocity," launch ",hero.velocity)
			expect(hero.dead and not hero.hooked and hero.velocity.dot(velocity.normalized())>velocity.length()*.76,"inherit release momentum")
		if tick==impact+7:
			expect(hero.ragdoll_active and (hero.chest()-start).dot(velocity.normalized())>.75,"ragdoll carries the body forward")
		if tick>impact:
			var body := hero.chest()
			gap = maxf(gap,eye.position.distance_to(body))
			hidden += int(not eye.is_position_in_frustum(body) or not session._view_ray(eye.position,body).is_empty())
			step = maxf(step,eye.position.distance_to(previous.origin))
			turn = maxf(turn,eye.quaternion.angle_to(previous.basis.get_rotation_quaternion()))
	print("Fall camera ",gap," m, hidden ",hidden," frames, step ",step," m, turn ",rad_to_deg(turn)," degrees")
	expect(hidden==0 and gap<10. and step<.8 and turn<deg_to_rad(4.),"follow the moving ragdoll without losing the view")
	pad.key(KEY_W,false)
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func _play():
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	world.controller.playback = true
	root.add_child(world)
	current_scene = world
	root.add_child(preload("./capture_input.gd").new())
	if world.sounds:
		world.sounds.set_music(false)
	world.arena.practice = false
	session = world.session
	hero = session.player
	rival = session.actors[2]
	session.cue.connect(func(_id,kind,at,_dir):
		sounds.append(kind)
		if kind=="guard":
			spark = at)
	pad = Controls.new(root,world)
	if "--close" in OS.get_cmdline_user_args():
		close = Camera3D.new()
		root.add_child(close)
		close.current = true
	if close or "--clean" in OS.get_cmdline_user_args():
		world.hud.hide()
		world.trace.hide()
	await _rifles()
	await _swords()
	await _fall(false)
	await _fall(true)
	await _miss()
	await _reactions()
	print("Armed encounters  ",failures," failures")
	world.shutdown(int(failures!=0))
