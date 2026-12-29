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
	hero.spawn(Vector3(0,.05,25.7))
	rival.spawn(Vector3(0,.05,25.7-distance))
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
		flinch = maxf(flinch,world.rigs[2]._pain)
		match tick:
			68:
				print("Rifle hits ",session.damage[0]," HP, ",hero.kit.rounds," shots, pain ",flinch)
				expect(hero.kit.loaded==25 and rival.kit.hp<80. and flinch>.12,"five shots produce a visible reaction")
			187:
				expect(hero.kit.loaded==30 and hero.kit.reserve==85,"standing magazine change")
				expect(sounds.count("magazine_out")==1 and sounds.count("seat")==1,"one removal and one seat")
			348:
				expect(rival.dead and rival.ragdoll_active and session.scores[0]==1,"tracking beam into a ragdoll")
				expect(hero.kit.recoil==Vector2.ZERO and hero.kit.charge>.5,"no laser kick")
	print("Rifle and beam cues ",sounds," HP ",rival.kit.hp)


func _swords():
	_stage(1.68)
	print("Sword frame ",Engine.get_process_frames())
	pad.press(KEY_3)
	pad.mouse(MOUSE_BUTTON_RIGHT,true)
	session._active = true
	session._brains[2].wait = 8.
	var start := hero.position
	for tick in 255:
		if tick==88:
			pad.mouse(MOUSE_BUTTON_RIGHT,false)
			session._brains[2].wait = 100.
		if tick in [99,100,144,171]:
			pad.mouse(MOUSE_BUTTON_LEFT,tick in [99,144])
		if tick<170:
			_aim()
		await physics_frame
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
	print("Sword exchange ",sounds," HP ",rival.kit.hp)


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
	root.add_child(world)
	current_scene = world
	root.add_child(preload("./capture_input.gd").new())
	if world.sounds:
		world.sounds.set_music(false)
	session = world.session
	hero = session.player
	rival = session.actors[2]
	session.cue.connect(func(_id,kind,_at,_dir): sounds.append(kind))
	pad = Controls.new(root,world)
	if "--close" in OS.get_cmdline_user_args():
		close = Camera3D.new()
		root.add_child(close)
		close.current = true
		world.hud.hide()
		world.trace.hide()
	await _rifles()
	await _swords()
	await _fall(false)
	await _fall(true)
	print("Armed encounters  ",failures," failures")
	world.shutdown(int(failures!=0))
