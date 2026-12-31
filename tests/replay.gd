extends SceneTree

const ArenaInput := preload("res://scripts/playback.gd")
const CaptureInput := preload("./capture_input.gd")
const Duel := preload("res://scripts/duel.gd")
const Explorer := preload("res://scripts/explorer.gd")
const OUT := "res://../build/gauntlet/"
const OPENING := [16,58,95,110,134,159,166,171,187,195,212,226,235,244,246,250,259,267,275,287,298,310,318,324,329,335,338,340,343,345,352,359,376,403,416]
const RECOVERY := [423,452,490,509,525,550,568,578,586,613,625,643,660,691,721,813,833,885,970,1020,1029,1053,1100,1220]
const MATCH := [421,439,461,476,482,488,491,493,495,497,503,511,537,548,552,558,571,586,602,614,625,640,661,670,680,684,688,698,707,718,725,741,761,771,785,790,797,803,813,820,831,838,854,867,883,893,900,904,910,912,919,937,952,968,975,982,1001,1025,1054,1090,1125,1160,1190,1225]
var headless := DisplayServer.get_name()=="headless"
var movie := not Engine.get_write_movie_path().is_empty()
var failed := false
var world
var hits := 0
var swings := 0
var knockouts := 0
var respawns := 0
var folder: String
var last_palm := [Vector3.INF, Vector3.INF]


func _initialize():
	play.call_deferred()


func expect(ok: bool,reason: String):
	if not ok:
		failed = true
		push_error(reason)


func shot(f: int):
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := folder.path_join("frame-%04d.png"%f)
	expect(image.save_png(path)==OK, "Could not save "+path)


func check_arms(rig: Explorer, frame: int):
	if rig.actor.dead:
		last_palm.fill(Vector3.INF)
		return
	var head := rig._frames[rig._bones.Head]*Vector3(0,.14,-.004)
	for i in 2:
		var side: String = Explorer.LABEL[i]
		var p := rig._frames[rig._bones["Arm"+side]].origin
		for bone in ["Elbow", "Hand", "Grip"]:
			var q := rig._frames[rig._bones[bone+side]].origin
			var near := Geometry3D.get_closest_point_to_segment(head,p,q)
			expect(head.distance_to(near)>.20,"%s%s crossed the head on frame %d"%[bone,side,frame])
			p = q
		var previous: Vector3 = last_palm[i]
		expect(not previous.is_finite() or previous.distance_to(p)<.54,
				"Palm %s jumped across the body on frame %d"%[side,frame])
		last_palm[i] = p


func check_support(rig: Explorer, frame: int):
	var gear := rig.armed.gear
	var right := rig._frames[rig._bones.HandR]*Vector3(-.037,-.078,.004)
	var left := rig._frames[rig._bones.HandL]*Vector3(.037,-.078,.004)
	expect(rig.actor.hooked and gear.outlet().distance_to(rig.actor.chest())<1.1 and
			right.distance_to(gear._tool*gear.TRIGGER)<.002 and left.distance_to(gear._tool*gear.FOREGRIP)<.002,
			"Lost the harness or either rifle grip during recovery at %d"%frame)


func play():
	if headless:
		root.size = Vector2i(1280,720)
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	if world.sounds:
		world.sounds.set_music(false)
	root.add_child(CaptureInput.new())
	var run: Duel = world.session
	var args := OS.get_cmdline_user_args()
	var demo := "--demo" in args
	run.bot_random.seed = ArenaInput.SHOWCASE_SEED if demo else 16
	var input := ArenaInput.new(root,world)
	var p := run.player
	var finish := 0
	var last_eye: Vector3 = world.camera.position
	var saw_pause := false
	var first_anchor := Vector3.INF
	run.scored.connect(func(w,_v,_at):
		hits+=int(w==0)
		knockouts+=int(w>=0))
	run.restored.connect(func(i): respawns+=int(i==0))
	run.grappled.connect(func(_at): swings+=1)
	var quick := "--quick" in args
	if not movie and not headless:
		folder = ProjectSettings.globalize_path(OUT+("match" if demo else "recovery"))
		DirAccess.make_dir_recursive_absolute(folder)
	var shots := OPENING + (MATCH if demo else RECOVERY)
	for f in (ArenaInput.SHOWCASE_FRAMES if demo else ArenaInput.RECOVERY_FRAMES):
		await process_frame
		if demo:
			input.demo(f)
			var eye: Vector3 = world.camera.position
			if run.started and run.state==Duel.ACTIVE:
				var step := eye.distance_to(last_eye)
				expect(step<1.,"Camera jumped %.2f m at frame %d"%[step,f])
			last_eye = eye
		else:
			input.run(f)
		if run.state==Duel.ACTIVE:
			check_arms(world.rigs[0],f)
			if not demo and f>=1132 and f<=1172:
				check_support(world.rigs[0],f)
		match f:
			160:
				expect(run.state==Duel.ACTIVE,"Menu did not launch the arena")
				expect(run.can_grapple and run.target_anchor_index>=0,"No bark anchor on the starting view")
			170:
				expect(p.hooked and world.arena.phase==0,"First cast missed or changed daylight early")
				first_anchor = p.current_anchor()
			255:
				expect(p.hooked and p.current_anchor().distance_to(first_anchor)>15. and p.velocity.z< -10.,
						"The midair transfer missed or stalled the crossing")
			296:
				expect(p.position.z< -3. and world.arena.phase==1,"The crossing missed sunset")
			370:
				expect(p.grounded and hits==1 and p.position.z< -20.,"Failed to land the east porch strike")
			500:
				if demo:
					expect(p.hooked and p.velocity.z>5.,"Missed the return anchor")
		if run.state==Duel.WON:
			finish += 1
			if finish>=68:
				break
		saw_pause = saw_pause or paused
		if f in shots and not headless and not movie:
			shot(f)
			if not DisplayServer.window_can_draw():
				RenderingServer.force_draw(false)
		if f%60==0 or ("--trace" in args and f%4==0):
			print(f," ",p.position.snapped(Vector3.ONE*.1)," v ",p.velocity.snapped(Vector3.ONE*.1)," hook ",p.hooked," dead ",p.dead," phase ",world.arena.phase," scores ",run.scores)
		if quick and f>=410:
			break
	if demo and not quick:
		expect(run.state==Duel.WON and run.winner==0 and hits==5,"Showcase must finish the round")
		expect(swings>=6 and respawns==0,"The route should finish without a reset")
	if not quick and not demo:
		expect(saw_pause and not paused,"Pause toggle failed")
		expect(respawns>0,"No player respawn during the replay")
		expect(swings>=5 and hits>=1,"Missed a transfer or strike in recovery")
	print("Recorder collected ",swings," swings ",respawns," returns ",hits," player KOs ",knockouts," overall KOs")
	world.shutdown(1 if failed else 0)
