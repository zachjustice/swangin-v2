extends SceneTree
## A single first-to-five from the title screen. Three live rivals, no resets.
## Use the same inputs on the original game with --observe to inspect divergence.

const Canopy := preload("res://scripts/canopy.gd")
const InputShield := preload("./capture_input.gd")
const Playback := preload("res://scripts/playback.gd")
const Grip := Canopy.Duel.Climber.SurfaceGrip.Mode
const HOLDS := [
	[KEY_W,0,14],[KEY_ALT,49,100],[KEY_W,49,55],[KEY_D,171,189],
	[KEY_ALT,258,275],[KEY_ALT,429,520],[KEY_W,600,649],[KEY_D,636,667],
]
const TRACK := [[48,69],[213,245],[258,324],[336,395],[496,572],[668,746]]
var controls: Playback
var observing := "--observe" in OS.get_cmdline_user_args()
var failures := 0
var tick := 0
var last_pose := {}
var palm := Vector3.INF
var bough: TriangleMesh
var branch_base: Vector3


# Sample after the rig on both clocks. A slow display skips poses, and a fast
# one can draw several times between solves of the same loaded hand.
class PoseCheck extends Node:
	var sample: Callable

	func _physics_process(_dt: float):
		sample.call(false)

	func _process(_dt: float):
		sample.call(true)


func _initialize():
	_run.call_deferred()


func _drive():
	# A desktop focus change clears the brake. Reassert the scripted hold
	# without repeating edge-triggered actions such as jumps or casts.
	if tick>=218 and tick<=246: controls.key(KEY_V,tick<246)
	for interval in HOLDS:
		if tick==interval[1] or tick==interval[2]:
			controls.key(interval[0],tick==interval[1])
	for interval in TRACK:
		if tick in interval:
			controls.mouse(MOUSE_BUTTON_RIGHT,tick==interval[0])
	match tick:
		7,34,81,116,188,406,660: controls.press(KEY_SPACE)
		60,284,364,532,713: controls.press(KEY_SHIFT)
		258,429: controls.press(KEY_F)


func _expect(ok: bool, action: String):
	if not ok:
		failures += 1
		var message := "Rally +%d missed %s"%[tick,action]
		if observing: print(message)
		else: push_error(message)


# Check the visible joints in body space. A strike can change targets,
# leave a grip or take a second KO before the first pose has unwound.
func _follow_pose(rig: Canopy.Explorer):
	for label: StringName in [&"HandL",&"HandR",&"BootL",&"BootR",&"KneeL",&"KneeR"]:
		var pose := rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(label))
		if last_pose.has(label):
			var last: Transform3D = last_pose[label]
			var turn := last.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())
			_expect(turn<1. and pose.origin.distance_to(last.origin)<.32,label+" follows through")
		last_pose[label] = pose


# The collision hull sits outside the visible timber. Follow the rendered
# pose through the handoff from the loaded glove to the uphill toe.
func _sample_pose(draw: bool, game: Canopy):
	if game.session.state!=game.session.ACTIVE:
		return
	var rig := game.rigs[0]
	if not draw:
		_follow_pose(rig)
	var grip := (game.session.player as Canopy.Duel.Climber).grip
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


# Keep the menu out of the standard recording. The body stops at its latest
# physics position but the display clock continues sampling subframes.
func _pause_climb(game: Canopy):
	game.pause(true)
	_expect(paused,"pause on bark")
	for i in 5:
		await process_frame
		_sample_pose(true,game)
	await physics_frame
	game.pause(false)
	controls.key(KEY_W,true)


func _run():
	seed(47)
	var game: Canopy = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.add_child(InputShield.new())
	var run := game.session
	var hero := run.player as Canopy.Duel.Climber
	run.bot_random.seed = Playback.SHOWCASE_SEED
	game.book.goal = run.ROUND_TARGETS.find(5)
	controls = Playback.new(root,game)
	for pre in 135:
		await physics_frame
		if pre==60: controls.press(KEY_ENTER)
	print("Rally start frame ",Engine.get_process_frames())
	var check := PoseCheck.new()
	check.sample = _sample_pose.bind(game)
	root.add_child(check)
	var eye := game.camera.transform
	var step := .0
	var turn := .0
	var step_at := 0
	var turn_at := 0
	for f in 930:
		tick = f
		if f==624 and "--pause-climb" in OS.get_cmdline_user_args():
			await _pause_climb(game)
		_drive()
		await physics_frame
		match tick:
			34: _expect(not hero._air_jump and hero.velocity.y>9.,"first air jump")
			49: _expect(hero.hooked and hero._air_jump,"refill")
			70: _expect(run.scores[0]==1,"counterdash")
			81: _expect(not hero.hooked and hero._air_jump and hero.velocity.y>9.,"rope jump")
			116: _expect(not hero._air_jump and hero.velocity.y>9.,"second air jump")
			180: _expect(hero.grip.mode==Grip.LEDGE and hero.velocity.length()>3.,"shimmy")
			188: _expect(hero.grip.mode==Grip.FREE and hero.velocity.y>9.,"ledge leap")
			234: _expect(hero.air_braking and hero._air_jump,"glide")
			268: _expect(hero.hooked,"recovery cast")
			322: _expect(run.scores[0]==2 and hero.grounded,"land the second strike")
			390: _expect(run.scores[0]==4,"double knockout")
			575: _expect(hero.grip.mode==Grip.WALL,"wall catch")
			624: _expect(hero.grip.mode==Grip.MANTLE,"pull onto the fork")
			648: _expect(hero.grounded,"stand on bark")
		if run.state==run.ACTIVE:
			var travel := eye.origin.distance_to(game.camera.position)
			var angle := rad_to_deg(eye.basis.get_rotation_quaternion().angle_to(game.camera.quaternion))
			if travel>step:
				step = travel
				step_at = tick
			if angle>turn:
				turn = angle
				turn_at = tick
		eye = game.camera.transform
	_expect(run.state==run.WON and run.scores[0]==5 and run.falls[0]==0,"win without a respawn")
	_expect(step<1. and turn<6.,"continuous camera")
	print("Rally  ",failures," differences  scores ",run.scores,
		"  max eye step %.2f m at +%d  turn %.2f° at +%d"%[step,step_at,turn,turn_at])
	game.shutdown(int(failures>0 and not observing))
