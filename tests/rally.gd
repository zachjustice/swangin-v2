extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const InputShield := preload("./capture_input.gd")
const Playback := preload("res://scripts/playback.gd")
const PoseWatch := preload("./pose_watch.gd")
const Grip := Canopy.Duel.Climber.SurfaceGrip.Mode
var live := false
var sample := false
var casts := 0
var shots := 0
var tracking := 0
var overlap := 0
var low := INF
var controls: Playback
var observing := "--observe" in OS.get_cmdline_user_args()
var failures := 0
var tick := 0
var last_pose := {}
var palm := Vector3.INF
var bough: TriangleMesh
var branch_base: Vector3


func _initialize():
	_run.call_deferred()


func _expect(ok: bool, action: String):
	if not ok:
		failures += 1
		var message := "Rally +%d missed %s"%[tick,action]
		if observing: print(message)
		else: push_error(message)


func _follow_pose(rig: Canopy.Explorer):
	for label: StringName in [&"HandL",&"HandR",&"BootL",&"BootR",&"KneeL",&"KneeR"]:
		var pose := rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(label))
		if last_pose.has(label):
			var last: Transform3D = last_pose[label]
			var turn := last.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())
			var step := pose.origin.distance_to(last.origin)
			var limit := .54 if live and label in [&"HandL",&"HandR"] else .32
			_expect(turn<1. and step<limit,"%s follows through (%.3f m, %.1f degrees)"%[label,step,rad_to_deg(turn)])
		last_pose[label] = pose


func _sample_pose(draw: bool, game: Canopy):
	if not sample or game.session.state!=game.session.ACTIVE or game.session.player.dead:
		return
	var rig := game.rigs[0]
	if not draw:
		_follow_pose(rig)
	var grip := (game.session.player as Canopy.Duel.Climber).grip
	if not draw and grip.mode==Grip.WALL and rig._climb.weight<1.:
		for side in 2:
			var glove := rig._frames[rig._bones[&"HandL" if side==0 else &"HandR"]]
			var center := rig.to_global(glove*Vector3(.024 if side==0 else -.024,-.08,0))
			for point: Vector3 in [center,rig.tips[2*side]]:
				var hit := game.session._ray(point+grip.normal*.6,point+grip.normal*.035)
				_expect(hit.is_empty(),"keep both gloves clear of bark while turning into the catch")
	if grip.mode!=Grip.MANTLE or grip.progress<=.24:
		palm = Vector3.INF
		return
	if not draw:
		var high := grip.top+Vector3.UP*.25
		var hit := game.session._ray(high,high-Vector3.UP*.5)
		if not hit or not hit.collider.has_meta(&"bark"):
			_expect(false,"bough below climber")
			return
		bough = hit.collider.get_meta(&"bark")
		branch_base = hit.collider.global_position
	if not bough:
		return
	var bones := rig.skeleton
	var load := grip.progress<.5
	var hand := bones.get_bone_global_pose(bones.find_bone(&"HandR"))
	var elbow := bones.get_bone_global_pose(bones.find_bone(&"ElbowR"))
	_expect((hand.origin-elbow.origin).angle_to(-hand.basis.y)<PI*.5,"right wrist supports the pull-up")
	if not load:
		var knee := bones.get_bone_global_pose(bones.find_bone(&"KneeR"))
		var ankle := bones.get_bone_global_pose(bones.find_bone(&"BootR"))
		var fingers := bones.get_bone_global_pose(bones.find_bone(&"FingersR"))
		var gap := Geometry3D.get_closest_points_between_segments(
				hand.origin,fingers*Vector3(0,-.033,0),knee.origin,ankle.origin)
		_expect(gap[0].distance_to(gap[1])>.13,"trailing fingers clear the shin")
	var limb := hand if load else bones.get_bone_global_pose(bones.find_bone(&"BootL"))
	var tip := limb*(Vector3(-.024,-.08,0) if load else Vector3(0,-.079,-.212))
	var frame := bones.get_global_transform_interpolated() if draw else bones.global_transform
	var at := frame*tip-branch_base
	var axis := (Vector3.UP+frame.basis.z).normalized()
	var bark := bough.intersect_segment(at+axis*.4,at-axis*.4)
	_expect(bark and at.distance_to(bark.position)<.065,"weight on visible bark")
	if draw and load:
		if palm.is_finite():
			_expect(at.distance_to(palm)<.012,"palm stays on its hold between draws")
		palm = at


func _pause_climb(game: Canopy):
	game.pause(true)
	_expect(paused,"pause on bark")
	for i in 5:
		await process_frame
		_sample_pose(true,game)
	await physics_frame
	game.pause(false)
	controls.key(KEY_W,true)


func _practice(game: Canopy):
	var hero := game.session.player as Canopy.Duel.Climber
	game.start(false)
	for brain in game.session._brains:
		brain.wait = 100.
	game.session.actors[2].spawn(Canopy.Grove.STATIONS[5])
	for f in 62:
		await physics_frame
	for f in 120:
		tick = f
		if f in [0,14]: controls.key(KEY_W,f==0)
		if f in [7,34,81,116]: controls.press(KEY_SPACE)
		if f==49:
			controls.key(KEY_ALT,true)
			controls.press(KEY_W)
		if f==60: controls.press(KEY_SHIFT)
		if f==100: controls.key(KEY_ALT,false)
		await physics_frame
		match f:
			34: _expect(not hero._air_jump and hero.velocity.y>9.,"first air jump")
			49: _expect(hero.hooked and hero._air_jump,"refill")
			81: _expect(not hero.hooked and hero._air_jump and hero.velocity.y>9.,"rope jump")
			116: _expect(not hero._air_jump and hero.velocity.y>9.,"second air jump")
	game.session.release_inputs()
	hero.spawn(Vector3(5.45,-4.7,16))
	hero.rotation.y = PI*.5
	hero.velocity = Vector3(-8,-3,0)
	game.camera.start(false)
	game.camera.yaw = PI*.5
	game.camera.pitch = -.21
	game.camera._dolly = .0
	game.camera._look_time = 4.
	sample = true
	for f in 120:
		tick = f
		if f in [26,45]: controls.key(KEY_D,f==26)
		if f in [65,92]: controls.key(KEY_W,f==65)
		if f==76 and "--pause-climb" in OS.get_cmdline_user_args():
			await _pause_climb(game)
		await physics_frame
		match f:
			25: _expect(hero.grip.mode==Grip.LEDGE,"catch bough")
			40: _expect(hero.grip.mode==Grip.LEDGE and hero.velocity.length()>3.,"shimmy")
			76: _expect(hero.grip.mode==Grip.MANTLE,"pull onto the bough")
			104: _expect(hero.grounded,"stand on bark")
	sample = false
	last_pose.clear()
	game._action("home")


func _run():
	if DisplayServer.get_name()=="headless" and root.size==Vector2i(64,64):
		root.size = root.content_scale_size
	seed(47)
	var game: Canopy = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.add_child(InputShield.new())
	var watch := PoseWatch.new(_sample_pose.bind(game))
	root.add_child(watch)
	var run := game.session
	var hero := run.player as Canopy.Duel.Climber
	if game.sounds:
		game.sounds.set_music(false)
	controls = Playback.new(root,game)
	if Engine.get_write_movie_path().is_empty():
		await _practice(game)
		game.free()
		seed(47)
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		current_scene = game
		run = game.session
		hero = run.player
		controls = Playback.new(root,game)
		watch.sample = _sample_pose.bind(game)
	live = true
	run.bot_random.seed = Playback.SHOWCASE_SEED
	run.grappled.connect(func(_at): casts+=1)
	var eye := game.camera.transform
	var step := .0
	var turn := .0
	var step_at := 0
	var turn_at := 0
	var finish := 0
	print("Rally start frame ",Engine.get_process_frames())
	for f in Playback.SHOWCASE_FRAMES:
		tick = f
		sample = f>=163
		controls.demo(f)
		await physics_frame
		if run.state==run.WON:
			finish += 1
			if finish>=68:
				break
		if run.state==run.ACTIVE and run.started:
			shots += int(hero.kit.fired)
			tracking += int(hero.kit.beam)
			var attacking := 0
			for i in run.actors.size():
				var kit := run._kit(i)
				attacking += int(kit.firing or kit.sword_phase==Canopy.Duel.Arsenal.Phase.ACTIVE)
			overlap += int(attacking>1)
			low = minf(low,hero.position.y)
			var travel := eye.origin.distance_to(game.camera.position)
			var angle := rad_to_deg(eye.basis.get_rotation_quaternion().angle_to(game.camera.quaternion))
			if travel>step:
				step = travel
				step_at = tick
			if angle>turn:
				turn = angle
				turn_at = tick
		eye = game.camera.transform
		match f:
			255: _expect(hero.hooked and hero.kit.aiming and shots>0,"fire on the transfer")
			370: _expect(hero.grounded and run.scores[0]==1,"land the porch strike")
			510: _expect(hero.hooked and run.scores[0]>=2,"strike on the return swing")
			720: _expect(hero.grounded and hero.position.z>20.,"home landing")
	_expect(run.state==run.WON and run.scores[0]==5 and run.falls[0]==0,"win without a respawn")
	_expect(casts>=6 and shots>=9 and tracking>45 and overlap>=30,"armed exchanges on three crossings")
	_expect(step<1. and turn<6.,"continuous camera")
	print("Armed rally  ",casts," casts  ",shots," rounds  ",tracking," beam ticks  ",overlap," overlapping attacks  low ",low)
	print("Rally  ",failures," differences  scores ",run.scores,
		"  max eye step %.2f m at +%d  turn %.2f° at +%d"%[step,step_at,turn,turn_at])
	game.shutdown(int(failures>0 and not observing))
