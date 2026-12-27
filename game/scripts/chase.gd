extends Camera3D
## The shoulder camera widens with speed. Manual aim overrides tracking.

const Duel := preload("res://scripts/duel.gd")
enum SwingView { STEADY, BANKED, LOOK_AHEAD }
const VIEW_NAMES := ["Steady","Banked","Look ahead"]
# Leave sky above the first limb and the feet clear of the launch hint.
const PITCH := .20
# Stop before the pole so the camera yaw still defines forward movement.
const MAX_PITCH := deg_to_rad(89.5)
const YAW := .13
const HORIZON := 1200.
const ARM := 5.14
const MIN_AUTO_ARM := 2.64
const DOOR_SHOULDER := .187
const SHOULDER := 1.86
const EYE := 2.12
const LENS := 57.

var session: Duel
var yaw := YAW
var pitch := PITCH
var distance := 5.15
var hero_visible := true
var hero_occlusion := 0.
var sensitivity := 1.
var auto_pan := true
var swing_view := SwingView.STEADY
var _focus := Vector3.ZERO
var _look := Vector2.ZERO
var _clock := 0.
var _look_time := 0.
var _manual := false
var _overhead := .0
var _speed := 0.
var _bank := 0.
var _intro := 0.
var _strike := .0
var _axial := .0
var _ride := .0
var _swing_zoom := .0
var _backswing := .0
var _turn_weight := .0
var _turn_lead := .0
var _lead_angle := .0
var _fall_room := .0
var _fall_view := preload("res://scripts/fall_view.gd").new()
var _fall_start := Vector3.ZERO
var _fall_axis := Vector3.ZERO
var _fall_back := Vector3.ZERO
var _lens := CameraAttributesPractical.new()
var _reset := false
var _impact := 0.
var _pulse := .0
var _pulse_rate := .0
var _dolly := 1.
var _tracking := .0
var _follow := -1
var _blend := .0
var _script := false
var _priming := false
var _probe_ray := PhysicsRayQueryParameters3D.new()
var _guard := PhysicsShapeQueryParameters3D.new()
var _eye_guard := PhysicsShapeQueryParameters3D.new()
var _on_line := false
var _swing_side := .0
var _air_turn := .0
var _headroom := .0
var _dip := .0
var _clear_hold := .0
var _offset := Vector2.ZERO
var _door := 0.
var _arc := Vector3.ZERO
var _grip_bias := Vector2.ZERO
var _perch_arm := Vector3.ZERO
var _sliding := false


func setup(run: Duel):
	session = run
	session._chase = self
	_script = (OS.get_cmdline_args().has("--script") or not Engine.get_write_movie_path().is_empty()
		or OS.get_cmdline_user_args().has("--profile-arena"))
	process_physics_priority = 12
	near = .074
	far = HORIZON
	var shell := SphereShape3D.new()
	shell.radius = .247
	_guard.shape = shell
	_guard.collision_mask = 1 | Duel.Grove.Forest.Oak.LENS_LAYER
	_eye_guard.shape = SphereShape3D.new()
	_eye_guard.collision_mask = _guard.collision_mask
	_probe_ray.collision_mask = _guard.collision_mask
	refresh_shelters()
	current = true
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_far_distance = 2.84
	_lens.dof_blur_far_transition = 6.
	_lens.dof_blur_amount = .077
	session.restored.connect(_restore)
	session.finished.connect(title)
	session.scored.connect(_knock)
	session.dashed.connect(_dash)
	var hero := session.player as Duel.Climber
	hero.launched.connect(_launch)
	hero.struck.connect(_contact)
	title()
	if DisplayServer.get_name()!="headless":
		_prime()


func refresh_shelters():
	var shelters: Array[RID] = []
	for hut: StaticBody3D in get_tree().get_nodes_in_group("shelter"):
		shelters.append(hut.get_rid())
	for pole in session._grove.outposts.poles:
		shelters.append(pole.get_rid())
	_guard.exclude = shelters
	_eye_guard.exclude = shelters
	_probe_ray.exclude = shelters


func _prime():
	# Warm the wide shot behind the first opaque HUD frame.
	_priming = true
	_portrait()
	reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	_priming = false
	if session.state==Duel.READY:
		_portrait()
		reset_physics_interpolation()


func _knock(who: int, victim: int, _at: Vector3):
	if who==0 or victim==0:
		_impact = 1.
	if victim==0:
		yaw = rotation.y
		pitch = rotation.x
		_offset = Vector2.ZERO
		_fall_start = position
		_fall_view.reset(_guard)
		_fall_back = basis.z.slide(Vector3.UP).normalized()
		_fall_axis = session.player.velocity.limit_length(15.)*Vector3(1.,.33,1.)


func _dash(who: int):
	if who==0:
		_impact = maxf(.21,_impact)
		_pulse_rate = 58.


func _launch(kind: int):
	_pulse_rate = maxf(_pulse_rate,32. if kind==Duel.Climber.Jump.AIR else 19.)


func _contact(_point: Vector3, _normal: Vector3, speed: float):
	_pulse_rate -= 48.*smoothstep(4.,19.,speed)


# A critically damped lens spring. Keep it out of boom placement and aiming.
# The first frame moves less than a degree and the dash peaks at ~1.3°.
func _zoom(dt: float) -> float:
	var slope := clampf(_pulse_rate+16.*_pulse,-60.,60.)
	var decay := exp(-16.*dt)
	_pulse = clampf((_pulse+slope*dt)*decay,-1.5,1.5)
	_pulse_rate = slope*decay-16.*_pulse
	return _pulse


func title():
	_look = Vector2.ZERO
	_look_time = 0.
	hero_visible = true
	hero_occlusion = 0.
	_lens.dof_blur_far_distance = 2.84
	_lens.dof_blur_amount = .077
	attributes = _lens
	_portrait()
	reset_physics_interpolation()


func _portrait():
	if _priming:
		rotation = Vector3(PITCH,YAW,.0)
		position = session.player.chest()+Vector3.UP*1.2+basis.x+5.74*basis.z
		fov = 78.
		return
	var sway := sin(_clock*.24)*.052
	var results := session.state==Duel.WON
	var base := session.actors[session.winner if results else 0].position
	var aspect := get_viewport().get_visible_rect().size.aspect()
	# Preserve each 16:9 portrait's horizontal field on narrow screens.
	# Centre the full figure as more of the platform comes into view.
	if results:
		# Leave room for the champion's fist at the top of the salute.
		var framing := smoothstep(1.,1.45,aspect)
		position = base+Vector3(lerpf(-.49,-.594,framing)+sway,lerpf(1.11,1.627,framing),2.06)
		rotation = Vector3(-.039,.012+sway*.27,0.)
		fov = maxf(37.8,rad_to_deg(2.*atan(.60/aspect)))
	else:
		var height := lerpf(1.15,1.59,smoothstep(.82,1.29,aspect))
		position = base+Vector3(-.55+sway,height,2.217)
		rotation = Vector3(-.055,.012+sway*.27,0.)
		fov = maxf(32.,rad_to_deg(2.*atan(.504/aspect)))


func start(animate := true):
	_look = Vector2.ZERO
	_manual = false
	_overhead = .0
	yaw = .0 if session._grove.practice else YAW
	pitch = .02 if session._grove.practice else PITCH
	_focus = session.player.position
	_look_time = 0.
	_intro = .76 if animate else 0.
	_speed = 0.
	_bank = 0.
	_impact = .0
	_pulse = .0
	_pulse_rate = .0
	_ride = .0
	_swing_zoom = .0
	_backswing = .0
	_turn_weight = .0
	_turn_lead = .0
	_lead_angle = .0
	_fall_room = .0
	_strike = .0
	_axial = .0
	_tracking = .0
	_dolly = 1.
	_follow = -1
	_on_line = false
	_door = .0
	_air_turn = .0
	_clear_detour()
	distance = 5.75
	hero_visible = true
	hero_occlusion = 0.
	if not animate:
		attributes = null
		rotation = Vector3(pitch,yaw,0.)
		position = _focus+Vector3.UP*EYE+basis.x*SHOULDER+basis.z*ARM
		fov = LENS
		reset_physics_interpolation()


func _restore(who: int):
	if who==0:
		if session._grove.practice:
			start(false)
			return
		recenter()
		_dolly = .38


func recenter():
	_pulse = .0
	_pulse_rate = .0
	_manual = false
	_overhead = .0
	_fall_room = .0
	var p := session.player
	var dir := p.position-session.recenter_goal()
	_door = session.doorway()
	var radius := Vector2(dir.x,dir.z).length()
	yaw = atan2(dir.x,dir.z) if radius>1. else p.rotation.y
	pitch = clampf(atan2(-dir.y-1.64,maxf(dir.length()+4.2,3.))-.04,-.63,.6)
	if p.position.y< -1.42 or p.position.y>11. or session.low_grip>.0:
		# A high recovery anchor can sit directly overhead.
		pitch = clampf(atan2(-dir.y-1.74,maxf(radius,.5)),-1.27,1.37)
		if radius>4.:
			yaw += asin(lerpf(.94,DOOR_SHOULDER,_door)/radius)
	elif absf(p.position.z)>18. and (p.grounded or (p.velocity.y>.0 and p.position.y<4.5)):
		# Include a reachable pivot both on a porch and when climbing back up.
		pitch = maxf(pitch,PITCH)
	session.recentering = true
	_focus = p.position
	_bank = 0.
	_turn_weight = .0
	_turn_lead = .0
	_lead_angle = .0
	_intro = 0.
	_look = Vector2.ZERO
	_look_time = .24 if pitch>.61 else 1.22
	_air_turn = .0
	_clear_detour()
	distance = 5.75
	_reset = true


func _clear_detour():
	_sliding = false
	_arc = Vector3.ZERO
	_grip_bias = Vector2.ZERO
	_perch_arm = Vector3.ZERO
	_swing_side = .0
	_dip = .0
	_headroom = .0
	_clear_hold = .0
	_offset = Vector2.ZERO


func _input(event: InputEvent):
	if not session or session.state!=Duel.ACTIVE or session.player.dead:
		return
	if event is InputEventMouseMotion and (not _script or event.device==-7):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _script:
			_look += event.screen_relative


func look_turn(look := _look) -> float:
	return -look.x*.00244*sensitivity if look.length_squared()>.01 else .0


func held_look(dt: float) -> Vector2:
	if session.free_look or not session.controller:
		return Vector2.ZERO
	return session.controller.look_delta(dt)


func control_heading() -> float:
	# Take over where the reticle actually is, even halfway around a branch.
	var detour := _offset!=Vector2.ZERO or _grip_bias!=Vector2.ZERO
	var base := rotation.y-_lead_angle if detour and _look.length_squared()>.01 else yaw
	return base+look_turn()


# Slide the shoulder into the turn before the obstruction sweep. The lens
# sees more of the approach without adding an angle to aim or movement.
func _swing_framing(p: Duel.Climber, turn: float, dt: float):
	var swinging := p.hooked and not p.grounded
	var zoom := smoothstep(7.5,21.,_speed) if swinging else .0
	_swing_zoom = lerpf(_swing_zoom,zoom,1.-exp(-dt*(8. if swinging else 4.6)))
	var lead := .0
	var returning := .0
	if swinging and not session.free_look and session.lock_index<0:
		# A return through the same arc comes toward the lens. Ease back
		# for the line under the boots without reversing the player's aim.
		var toward := p.velocity.dot(Vector3.BACK.rotated(Vector3.UP,yaw))
		returning = smoothstep(.5,9.,toward)*smoothstep(4.,10.,p.rope_length)
		# Include the rest of a fast flick as the swing catches up. Ignore
		# camera tracking, contact impulses and the vertical part of a dive.
		var yaw_rate := -(p.swing_turn if p.swing_turn!=.0 else turn)/dt
		var look := signf(yaw_rate)*smoothstep(.08,3.1,absf(yaw_rate))
		var steer := p._steer.dot(p.basis.x)
		var speed := Vector2(p.velocity.x,p.velocity.z).length()
		lead = lerpf(steer,signf(look),absf(look))*smoothstep(5.,18.,speed)
		lead *= (1.-smoothstep(.32,.98,absf(pitch)))*(1.-_strike)
	_backswing = lerpf(_backswing,returning,1.-exp(-dt*7.))
	# Ease both the intent and the lateral travel so a full reversal
	# accelerates smoothly across the player instead of snapping sides.
	var weight := 1.-exp(-dt*14.)
	_turn_weight = lerpf(_turn_weight,lead,weight)
	_turn_lead = lerpf(_turn_lead,1.18*_turn_weight,weight)
	var ahead := -deg_to_rad(5.5)*_turn_weight if swing_view==SwingView.LOOK_AHEAD else .0
	_lead_angle = lerpf(_lead_angle,ahead,weight)
	var tilt := clampf(-p.velocity.dot(basis.x)*.0038,-.084,.084)
	if p.hooked:
		tilt = -deg_to_rad(4.)*_turn_weight if swing_view==SwingView.BANKED else .0
	_bank = lerpf(_bank,tilt,1.-exp(-dt*(10. if p.hooked else 5.2)))


func _physics_process(dt: float):
	if not session:
		return
	_clock += dt
	if session.state in [Duel.READY,Duel.WON]:
		_portrait()
		return
	var runner := session.player
	# As the winner fades in, pull focus from behind the pair to the portrait.
	var focus_mix := session.finish_blend(.47)
	if focus_mix>.0:
		_lens.dof_blur_far_distance = maxf(6.,distance+1.)
		_lens.dof_blur_amount = .077*focus_mix
		if attributes==null:
			attributes = _lens
	if runner.dead:
		_fall(runner,dt)
		return
	var feet := runner.position
	var speed := runner.velocity.length()
	_speed = lerpf(_speed,speed,1.-exp(-6.4*dt))
	_air_turn = move_toward(_air_turn,0. if runner.grounded else 1.,dt*5.2)
	var striking := (runner as Duel.Climber).strike_eta < .32
	# Hold the side view until the two bodies have separated after contact.
	var hold := _strike>.42 and _impact>.53
	_strike = lerpf(_strike,1. if striking or hold else .0,1.-exp(-dt*(9. if striking else 4.1)))
	_impact = maxf(.0,_impact-3.9*dt)
	_look_time = maxf(.0,_look_time-dt)
	_intro = maxf(.0,_intro-dt)
	var turn_input := -_look*.00244*sensitivity
	var looking := _look.length_squared()>.01
	if runner.hooked and not _on_line and not session.free_look:
		# Preserve a detour through the catch while the player keeps turning.
		_manual = _manual and looking and _arc!=Vector3.ZERO
		# A steep manual cast should give the landing back promptly. Any new
		# mouse or stick motion below keeps full control of the shot.
		if auto_pan and pitch>.38:
			_look_time = minf(_look_time,.16)
	_on_line = runner.hooked
	if looking:
		session.cancel_grip()
		yaw = wrapf(control_heading(),-PI,PI)
		if _offset!=Vector2.ZERO or _grip_bias!=Vector2.ZERO:
			pitch = rotation.x
		elif not _manual and _look.y>0. and pitch>.30:
			# Resume from the chase view after a high cast.
			pitch = minf(pitch,rotation.x)
		if not _manual:
			# Resume from the current shoulder even when the eye is still
			# rounding the branch. The reticle takes the input immediately.
			var displaced := _offset!=Vector2.ZERO
			_clear_detour()
			if displaced:
				_arc = (position-runner.chest()).normalized()
		_manual = true
		_look_time = 2.6
		pitch = clampf(pitch-_look.y*.00244*sensitivity,-1.32,MAX_PITCH)
		if session.started:
			_intro = .0
	_look = Vector2.ZERO
	if session.started or _look_time>0.:
		_dolly = maxf(.0,_dolly-dt*1.18)
	var tight := smoothstep(.0,1.,_dolly)
	_focus = _focus.lerp(feet,1.-exp(-13.4*dt))
	_focus = feet+(_focus-feet).limit_length(.87)
	_focus.y = clampf(_focus.y,feet.y-.44,feet.y+.42)
	_track(dt)
	_swing_framing(runner as Duel.Climber,turn_input.x,dt)
	var motion := smoothstep(3.,24.,_speed)
	var impulse := _impact*_impact
	# Tie recoil to the hit so time spent in menus cannot change aim.
	var recoil := minf(MAX_PITCH-pitch,impulse*.024*sin(2.*TAU*_impact))
	var pose := Basis.from_euler(Vector3(pitch+recoil,yaw,_bank))
	var camera_arm := lerpf(4.99+motion*1.04,ARM,tight)
	# Keep the scarf inside a narrow opening shot. Ease back to the
	# usual shoulder as the player takes off, without turning their aim.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var shoulder := lerpf(1.04-motion*.32,SHOULDER*minf(1.,aspect/1.33),tight)
	# Keep a slow swing close. Give back some of the arm as speed builds.
	var open := smoothstep(3.51,4.34,distance)
	var riding := open*smoothstep(7.5,13.6,_speed)*smoothstep(4.62,8.7,runner.rope_length) if runner.hooked else .0
	_ride = lerpf(_ride,riding,1.-exp(-dt*6.))
	camera_arm -= (1.31-.76*_swing_zoom)*_ride
	shoulder += _turn_lead
	# Separate the silhouettes during a fast strike.
	var align := smoothstep(.84,.974,-pose.z.dot(runner.velocity.normalized()))
	_axial = lerpf(_axial,align*_strike,1.-exp(-dt*12.))
	shoulder += _strike*(1.21+_axial*1.07)
	camera_arm -= _strike*(.62+_axial*1.35)
	camera_arm = maxf(camera_arm,shoulder*1.57)
	var height := lerpf(2.24+motion*.21,EYE,tight)-.23*_ride
	if absf(pitch)>.26:
		var close := smoothstep(.26,1.12,absf(pitch))
		height = lerpf(height,1.45,close)
		shoulder = lerpf(shoulder,.97,close)
	# Leave room below the boots for the path. Turning left or right while
	# descending keeps that framing. Give steep manual shots full control.
	var falling := .0
	if (auto_pan and not runner.hooked and not runner.grounded
			and not session.finding_grip() and session.lock_index<0
			and (runner as Duel.Climber).grip.mode==Duel.Climber.SurfaceGrip.Mode.FREE):
		var down := -runner.velocity.y
		falling = smoothstep(1.,4.,down)*smoothstep(.2,.9,down/maxf(speed,.01))
		if _look_time>.0:
			falling *= 1.-smoothstep(.22,.48,absf(pitch))
	_fall_room = lerpf(_fall_room,falling,1.-exp(-dt*8.))
	height -= 1.78*_fall_room+1.03*_backswing
	camera_arm += .94*_fall_room+1.45*_backswing
	var threshold := session.doorway()
	_door = move_toward(_door,threshold,dt*6.)
	shoulder = lerpf(shoulder,DOOR_SHOULDER,_door)
	height = lerpf(height,1.49,_door)
	camera_arm = lerpf(camera_arm,3.21,_door)
	var pivot := _focus+Vector3.UP*height+pose.x*shoulder
	var dest := pivot+pose.z*camera_arm
	var origin := runner.chest()
	var dropping := not runner.hooked and runner.velocity.y< -3. and not _framing_ledge()
	var returning := _offset!=Vector2.ZERO
	var destination := _clear_arm(origin,dest,runner.velocity,turn_input,dt)
	if _offset!=Vector2.ZERO:
		pose = Basis.from_euler(Vector3(pitch+_offset.y,yaw+_offset.x,_bank))
	# Keep the high grip opposite the runner when a branch displaces the camera.
	if session.finding_grip():
		var side := (destination-origin).normalized()
		var line := (destination-session.grip_goal()).normalized()
		var facing := side.slerp(line,.51)
		var angle := Vector2(atan2(facing.x,facing.z),-asin(clampf(facing.y,-1.,1.)))
		_grip_bias = Vector2(wrapf(angle.x-pose.get_euler().y,-PI,PI),angle.y-pose.get_euler().x)
	elif _grip_bias!=Vector2.ZERO:
		_grip_bias = _grip_bias.move_toward(Vector2.ZERO,dt*1.82)
	if _grip_bias!=Vector2.ZERO:
		pose = Basis.from_euler(Vector3(pitch+_offset.y+_grip_bias.y,yaw+_offset.x+_grip_bias.x,_bank))
	var automatic := not _manual and not _reset and _intro<=.0
	if automatic and (returning or _offset!=Vector2.ZERO or _arc!=Vector3.ZERO):
		var change := quaternion.angle_to(pose.get_rotation_quaternion())
		# Ease around the lip on a drop. Keep up with reeling or a rival
		# turning faster than the usual descent rate once the arm is clear.
		var following := _offset==Vector2.ZERO and tracking_rival()
		var turn := (3.4 if dropping and not following else 5.2)*dt
		if change>turn:
			pose = basis.slerp(pose,turn/change)
			# The boom can clear the edge before the reticle catches up.
			# Carry the remaining angle so manual aim resumes where we see it.
			if returning and _offset==Vector2.ZERO:
				var angles := pose.get_euler()
				_offset = Vector2(angle_difference(yaw,angles.y),angles.x-pitch)
	if not _manual and _perch_arm==Vector3.ZERO:
		pose = _compose(pose,destination-origin)
		# Reframing at the screen edge can outrun the follow turn. Let
		# the shoulder drift a little if both axes still have room.
		if automatic and _arc!=Vector3.ZERO:
			var limit := 5.8*dt
			var change := quaternion.angle_to(pose.get_rotation_quaternion())
			if change>limit:
				var eased := basis.slerp(pose,limit/change)
				var local := eased.transposed()*(destination-origin)
				# A pinned eye has no visible shoulder to reframe yet.
				var lip := _framing_ledge() and _look_time>0. and _frame_limit(local,true)==local
				if not hero_visible or lip or (absf(local.x)<.48*local.z and absf(local.y)<.52*local.z):
					pose = eased
	# A deck can hold the boom horizontal even when the player aims straight up.
	# Move in along the cleared arm, keeping the manual ray independent of framing.
	# Ease back on a catch until the player aims for the next branch.
	var sight := smoothstep(.30,1.19,pitch) if _manual and (session.free_look or session.lock_index<0) else .0
	_overhead = move_toward(_overhead,sight,dt*4.8)
	if _overhead>0.:
		destination = destination.lerp(origin,_overhead)
		pose = pose.slerp(Basis.from_euler(Vector3(pitch,yaw,_bank)),_overhead)
		hero_occlusion = maxf(hero_occlusion,smoothstep(.34,.62,_overhead))
		hero_visible = hero_occlusion<.999
	# Look ahead optically. Feeding this angle back into control_heading()
	# would accelerate the swing each tick and steer without a new input.
	pose = pose.rotated(Vector3.UP,_lead_angle)
	var clear := smoothstep(2.72,4.9,distance)
	var target_fov := lerpf(61.9+motion*8.3-clear*(2.23+motion*2.05),LENS,tight)+impulse*1.9
	target_fov += 5.3*_swing_zoom
	if _manual and _arc!=Vector3.ZERO and _framing_ledge():
		# Keep a steep arm in the lower half of a shallow manual shot.
		target_fov = maxf(target_fov,minf(88.,100.+2.*rad_to_deg(pitch)))
	if session.finding_grip():
		# Widen the shot to show the high bough from below. Ease back after the cast.
		var up := pose.transposed()*(session.grip_goal()-destination)
		var margin := maxf(.1,-up.z)*.69
		target_fov = maxf(target_fov,minf(84.,2.*rad_to_deg(atan2(up.y,margin))))
		if _reset and runner.grounded:
			fov = target_fov
	var previous := position
	if _intro > 0.:
		var mix_in := 1.-smoothstep(.0,.76,_intro)
		_lens.dof_blur_amount = .077*(1.-mix_in)
		_portrait()
		position = position.lerp(destination,mix_in)
		basis = basis.slerp(pose,mix_in)
		fov = lerpf(fov,target_fov,mix_in)+_zoom(dt)
	else:
		if attributes != null and focus_mix==.0:
			attributes = null
		position = destination
		basis = pose
		var base := lerpf(fov-_pulse,target_fov,1.-exp(-7.7*dt))
		fov = base+_zoom(dt)
	# A flick can put a clear view on the far side of a branch.
	# Skip interpolation only if the eye would pass through the wood.
	if _reset or (_manual and previous.distance_squared_to(position)>.25
			and _crosses_timber(previous,position-previous)):
		reset_physics_interpolation()
		_reset = false


# Limit the shoulder slide so a high branch cannot push the climber offscreen.
func _frame_limit(local: Vector3, allow_low := false) -> Vector3:
	var vertical := tan(deg_to_rad((fov-_pulse)*.5))
	var viewport := get_viewport().get_visible_rect().size
	var width := vertical*minf(1.778,viewport.aspect())
	var z := maxf(.1,local.z)
	var lower := .684+.24*smoothstep(.0,.32,_grip_bias.length())
	var limit := Vector3(width*.778*z,vertical*lower*z,z)
	if _manual and _on_line:
		# Leave the upper half for the head and raised hand. The arm can
		# reach well past the chest as the player turns through a catch.
		var side := width*.38*z
		return Vector3(clampf(local.x,-side,side),clampf(local.y,.0,limit.y),z)
	# The chest can dip to the bottom edge when looking over a lip.
	var bottom := vertical*.975*z if allow_low else limit.y
	return Vector3(clampf(local.x,-limit.x,limit.x),clampf(local.y,-limit.y,bottom),z)


func _compose(pose: Basis, arm: Vector3) -> Basis:
	var local := pose.transposed()*arm
	var aimed := _frame_limit(local)
	if local==aimed or arm.length_squared()<.16:
		return pose
	# Rebuild yaw and pitch from the clamped aim. Preserve bank even on overhead casts.
	var ray := aimed.normalized().rotated(Vector3.BACK,_bank)
	var side := Vector2(arm.x,arm.z).length()
	var lateral := clampf(ray.x*arm.length(),-side*.999,side*.999)
	var forward := sqrt(maxf(.0,side*side-lateral*lateral))
	var turn := atan2(arm.x,arm.z)-atan2(lateral,forward)
	var tilt := atan2(ray.y,ray.z)-atan2(arm.y,forward)
	return Basis.from_euler(Vector3(clampf(tilt,-1.46,1.46),turn,_bank))


func _travel(origin: Vector3, arm: Vector3) -> float:
	if arm.length_squared()<.00001:
		return 0.
	var length := arm.length()
	var hit := _sweep(origin,arm)
	# Keep a moving shoulder above a low branch. When changing sides
	# in midair, demand a clear chest path through the transition.
	# A shortening boom on a fast drop must clear the whole arm too.
	# At a catch the lip can block the chest while the head stays clear.
	# Use the same higher path as the manual shoulder slide.
	var edge := _manual and _framing_ledge()
	var rail := 2.84 if session.player.grounded or edge else 1.2
	if hit*length<rail and length>3. and arm.y>.54 and not _manual_drop() and (
			session.player.grounded or basis.z.dot(arm)>.0):
		var rise := Vector3.UP*(1.02 if edge else .775)
		if _sweep(origin,rise)==1. and _sweep(origin+rise,arm-rise)==1.:
			return length
	return maxf(.0,hit*length-(.076 if hit<1. else .0))


# Bound the near plane through a turn without the boom's extra padding.
func _crosses_timber(origin: Vector3, step: Vector3) -> bool:
	var half := get_camera_projection().get_viewport_half_extents()
	_eye_guard.shape.radius = sqrt(near*near+half.length_squared())
	return _sweep(origin,step,_eye_guard)<1.


func _sweep(origin: Vector3, arm: Vector3, guard := _guard) -> float:
	guard.transform = Transform3D(Basis.IDENTITY,origin)
	guard.motion = arm
	return get_world_3d().direct_space_state.cast_motion(guard)[0]


# Rank arms with cheap rays, then sweep the lens along the best one.
func _probe(origin: Vector3,arm: Vector3) -> float:
	var length := arm.length()
	if length<.001:
		return 0.
	var state := get_world_3d().direct_space_state
	var axis := Vector3.RIGHT if absf(arm.y)>length*.999 else Vector3.UP
	var left := arm.cross(axis).normalized()*.235
	var top := left.cross(arm).normalized()*.235
	var result := length
	for delta: Vector3 in [Vector3.ZERO,left,-left,top,-top]:
		_probe_ray.from = origin+delta
		_probe_ray.to = _probe_ray.from+arm
		var hit := state.intersect_ray(_probe_ray)
		if hit:
			var margin := .304 if delta==Vector3.ZERO else .13
			result = minf(result,maxf(.0,_probe_ray.from.distance_to(hit.position)-margin))
			if result<1.5:
				break
	return result


func _aside(arm: Vector3, side: float) -> Vector3:
	# Slide past the trunk and yaw partway back to frame the target over one shoulder.
	var range_xz := Vector2(arm.x,arm.z).length()
	var turn := yaw+.865*side
	return Vector3(sin(turn)*range_xz,maxf(arm.y,range_xz*.32),cos(turn)*range_xz)


func _slip(origin: Vector3, arm: Vector3, future: Vector3, room: float, dt: float) -> Vector3:
	var desired := .0
	if room<2.84 and absf(pitch)<.79:
		var best := room+.68
		for side: float in [-1.,1.]:
			var escape := _aside(arm,side)
			var now := _travel(origin,escape)
			var after := _travel(future,escape) if future!=origin else now
			var turn := side
			# If the first sidestep stays inside the trunk, continue around the same side.
			var hand := side*_swing_side
			var blocked := distance<3.34 or hand>1.
			if _air_turn>.52 and hand>.28 and (minf(now,after)<3.84 or blocked):
				var outside := _aside(arm,side*1.67)
				var extra := _travel(origin,outside)
				var soon := _travel(future,outside) if future!=origin else extra
				if extra>3.62 and (minf(extra,soon)>minf(now,after)+.36 or blocked):
					soon = maxf(soon,extra*.67)
					turn *= 1.67
					now = extra
					after = soon
			if now<2.35:
				continue
			var score := minf(now,after)+1.55*side*_swing_side
			if score>best and after>1.72:
				best = score
				desired = turn
	if desired!=.0:
		_clear_hold = .226
	elif _clear_hold>0.:
		_clear_hold -= dt
		desired = signf(_swing_side)*maxf(1.,absf(_swing_side))
	var speed := 6.62 if absf(desired)>1. else (5.35 if desired!=.0 else 2.74)
	_swing_side = move_toward(_swing_side,desired,speed*dt)
	_offset = Vector2.ZERO
	if _swing_side==.0:
		return arm
	var weight := smoothstep(.0,1.,absf(_swing_side))
	var turn := signf(_swing_side)*maxf(1.,absf(_swing_side))
	var shift := arm.lerp(_aside(arm,turn),weight)
	# A steep look up can fold the blended arm into the player's back.
	if shift.length_squared()<2.75*2.75:
		shift = shift.normalized()*minf(2.75,arm.length())
	# Include the shoulder offset to avoid crossing the reticle mid-turn.
	var correction := wrapf(atan2(shift.x,shift.z)-atan2(arm.x,arm.z),-PI,PI)
	# Preserve the player's walking direction at the foot of a trunk.
	_offset.x = correction*lerpf(.43,.78,_air_turn)
	_offset.y = (-asin(clampf(shift.normalized().y,-1.,1.))-pitch)*weight*.59
	return shift


# Keep yaw fixed under boughs so steering cannot reverse.
func _under(origin: Vector3,arm: Vector3,future: Vector3,room: float,dt: float) -> Vector3:
	var can_dip := arm.y>1.96 and pitch<-.118 and pitch>-1.08
	var lower := Vector3(arm.x,.62,arm.z).normalized()*arm.length()
	if can_dip and room<minf(5.22,arm.length()*.91):
		var now := _travel(origin,lower)
		var soon := _travel(future,lower) if future!=origin else now
		if now>3.8 and maxf(now,soon)>room+.54:
			_headroom = .244
	_headroom = maxf(.0,_headroom-dt)
	var active := _headroom>.0 and can_dip
	_dip = move_toward(_dip,1. if active else .0,dt*(6.4 if active else 3.07))
	if _dip<=.0:
		return arm
	return arm.slerp(lower,.738*smoothstep(.0,1.,_dip))


# Slide along the boards. Stay behind the player even at vertical aim.
func _floor_slide(origin: Vector3,arm: Vector3,room: float) -> Vector3:
	if pitch<.12 or arm.y>.60:
		return arm
	var view := Vector3(sin(yaw),.0,cos(yaw))
	var skid := arm+view*maxf(.0,3.42-view.dot(arm))
	var at := Vector2(origin.x,origin.z)
	var end := at+Vector2(skid.x,skid.z)
	var lift := .0
	var low := false
	for deck in session._grove.spawn_points:
		var height := origin.y-deck.y
		if room<=2.81 and height>.55 and height<1.81:
			low = low or origin.distance_squared_to(deck)<40.
		if height>.44 and height<.72-arm.y:
			var center := Vector2(deck.x,deck.z)
			var edge := Geometry2D.get_closest_point_to_segment(center,at,end)
			var mask := 1.-smoothstep(5.5,8.1,edge.distance_to(center))
			lift = maxf(lift,(.72-height-arm.y)*mask*smoothstep(.44,1.,height))
	if lift<=.0 and not low:
		return arm
	skid.y = arm.y+lift
	skid = arm.lerp(skid,smoothstep(.0,.46,lift))
	# Ease off the lip as the lens gains room. A fixed switch to the low
	# angle can drop the camera straight through the edge of the porch.
	var room_above := _travel(origin,skid)
	if lift<=.0 or room_above<4.55:
		var higher := Vector3(skid.x,.49,skid.z)
		if _travel(origin,higher)>2.81:
			return higher.lerp(skid,smoothstep(2.81,4.55,room_above))
	return skid


# A branch can hide the face above a clear chest ray.
func _masks_head(origin: Vector3, arm: Vector3) -> bool:
	_probe_ray.from = origin+arm
	_probe_ray.to = origin+Vector3.UP*.81
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe_ray)
	return hit and hit.collider.has_meta(&"bark")


# A narrow deck can fall between the two predicted poses as we reel upward.
func _cuts_deck(origin: Vector3, ahead: Vector3, ray: Vector3) -> bool:
	var lift := ahead-origin
	if lift.y<1.4:
		return false
	return _sweep(origin+ray*2.12,lift)<1. or _sweep(origin+ray*4.15,lift)<1.


# A fast reel can cross a fork in 0.3 s. Probe near and far,
# favouring this side of the trunk and avoiding the knot on short ropes.
func _find_arc(origin: Vector3,desired: Vector3,prev: Vector3,soon: Vector3,ahead: Vector3) -> Vector3:
	var want := desired.normalized()
	var best := -INF
	var choice := want
	var direction := atan2(prev.x,prev.z)
	var hook := Vector3.ZERO
	if session.player.hooked:
		hook = session.player.anchor-origin
		hook.y *= .4
		hook = hook.normalized()*(1.-smoothstep(4.65,7.45,session.player.rope_length))*1.6
	for j: int in [0,-1,1,-2,2,-3,3,-4,4,5]:
		var look := direction+TAU*.1*j
		var side := Vector3(sin(look),.0,cos(look))
		for h: float in [.12,-.48]:
			var ray := (side+Vector3.UP*h).normalized()
			var arm := ray*4.82
			var aim := 1.05*ray.dot(prev)+.77*ray.dot(want)-ray.dot(hook)
			# Skip any angle that would lose even with a clear view.
			if aim+3.84+2.91*3.61<=best:
				continue
			var space := _probe(origin,arm)
			if space<1.32:
				continue
			var next := _probe(ahead,arm) if ahead!=origin else space
			var mid := _probe(soon,arm) if soon!=ahead else next
			var score := minf(3.84,space)+1.46*minf(3.61,next)+1.45*minf(3.61,mid)
			score += aim
			if score>best and _cuts_deck(origin,ahead,ray):
				score -= 3.7
			if score>best and h>0. and _masks_head(origin,ray*minf(4.7,space)):
				score -= 1.12
			if score>best:
				best = score
				choice = ray
	var returning := hook.length_squared()<.36 and (prev.dot(want)>.68 or prev.dot(want)<-.5)
	if (returning and _probe(origin,desired)>3.9 and not _masks_head(origin,desired) and
			_probe(ahead,desired)>3.6 and _probe(soon,desired)>3.6 and not _cuts_deck(origin,ahead,want)):
		# Slerping between opposite headings can flip the camera. Steer back in yaw.
		var delta := wrapf(atan2(want.x,want.z)-direction,-PI,PI)
		var follow := direction+clampf(delta,-.59,.59)
		var toward := Vector3(sin(follow),.0,cos(follow))
		toward.y = clampf(want.y,-.6,.57)
		if absf(delta)<1.:
			toward = want
		if _probe(origin,toward.normalized()*4.)>3.32:
			choice = toward.normalized()
	return choice


func _follow_arc(origin: Vector3,prev: Vector3,choice: Vector3,want: Vector3,
		soon: Vector3,dt: float) -> Vector3:
	var eye := clampf(distance,3.22,4.63)
	var jump := prev.angle_to(choice)
	# Lead a quick climb before reaching the lip. Return to the shoulder
	# more gently so the view keeps pace as the camera eases around.
	var rising := session.player.velocity.y>5. and choice.dot(want)<prev.dot(want)
	var turn := (7.7 if rising else 4.83)*dt
	# A wide detour can send a spherical interpolation over the pole.
	# Continue around the same shoulder while clear, slowing yaw on steep shots.
	if rising and not _manual and _sweep(origin,prev*eye)>=1.:
		var across := absf(_offset.x)
		if jump>1.4 and across>.25 and across<1.8:
			var lateral := prev.rotated(Vector3.UP,signf(_offset.x)*4.83*dt)
			if _sweep(origin,lateral*eye)>=1.:
				return lateral
		if _sweep(soon,prev*eye)>=1.:
			turn = 4.83*dt*maxf(.33,Vector2(prev.x,prev.z).length())
	var adjusted := choice
	if jump>turn and prev.length_squared()>.99 and not _reset:
		adjusted = prev.slerp(choice,turn/jump)
		for scale_up: float in [1.75,2.55]:
			var clearance := _probe(origin,adjusted*eye)
			if clearance>2.58:
				break
			# A probe can start against the underside of a deck. Keep the
			# gentle turn if the actual lens can clear the full arm.
			if clearance<.25 and _sweep(origin,adjusted*eye)>=1.:
				return adjusted
			adjusted = prev.slerp(choice,minf(1.,turn*scale_up/jump))
	# Two clear angles can straddle a trunk. Wait for a clear path between them.
	if not _reset and _probe(origin,adjusted*eye)<minf(3.13,eye):
		var rank := -INF
		var tilt := prev.cross(Vector3.UP).normalized()
		if tilt==Vector3.ZERO:
			tilt = Vector3.RIGHT
		for candidate: Vector3 in [
			prev,prev.rotated(Vector3.UP,turn*1.84),prev.rotated(Vector3.UP,-turn*1.84),
			prev.rotated(tilt,-turn*1.97),prev.rotated(tilt,turn*1.97),adjusted
		]:
			var room := _probe(origin,candidate*4.29)
			var close :=  _probe(soon,candidate*4.29) if soon!=origin else room
			var score := minf(4.,room)+minf(3.38,close)*.58+candidate.dot(want)+2.4*candidate.dot(prev)
			if score>rank:
				adjusted = candidate
				rank = score
	return adjusted


# A beam can fit between rays. Sweep to find the nearest clear angle.
func _clear_arc(origin: Vector3,prev: Vector3,choice: Vector3,adjusted: Vector3) -> float:
	_arc = adjusted
	var room := _travel(origin,adjusted*4.81)
	# Slip around a nearby edge before an abrupt cut to a shorter boom.
	var target := minf(distance,4.71)
	if target-room>.50 and prev.dot(adjusted)>.98:
		var half := prev.slerp(adjusted,.5)
		if _sweep(origin,half*target)>=1.:
			_arc = half
			return target
	if target-room>.65:
		var tilt := prev.cross(Vector3.UP).normalized()
		if tilt==Vector3.ZERO:
			tilt = Vector3.RIGHT
		for axis: Vector3 in [Vector3.UP,tilt]:
			for angle: float in [.075,-.075,.127,-.127,.17,-.17]:
				var nearby := prev.rotated(axis,angle)
				var reach := _travel(origin,nearby*4.81)
				if reach>=maxf(3.26,target-.42):
					_arc = nearby
					return reach
	if room>=3.26:
		return room
	# A short pull on descent can keep the shoulder view without a wide orbit.
	# Keep that option as the next line catches and starts to lift the player.
	var dropping := not _on_line and session.player.velocity.y< -3.
	var caught := _on_line and (session.player as Duel.Climber).hang_time<Duel.Climber.CAST_INTERVAL
	if ((dropping or caught) and room>=MIN_AUTO_ARM and target-room<.65
			and not session.free_look and not tracking_rival()):
		return room
	var value := -INF
	var base := atan2(prev.x,prev.z)
	for turn:float in [.0,.16,-.16,.35,-.35,.73,-.73,1.15,-1.15,1.77,-1.77,2.51,-2.51,3.14]:
		var yawed := Vector3(sin(base+turn),.0,cos(base+turn))
		for slope:float in [adjusted.y,-.48,.0,.46]:
			var side := (yawed+Vector3.UP*slope).normalized()
			var weight := 2.8*prev.dot(side)+choice.dot(side)
			if weight+3.75<=value:
				continue
			var reach := _probe(origin,side*4.16)
			if reach<clampf(room,2.34,3.21) or weight+minf(3.75,reach)<=value:
				continue
			var full := _travel(origin,side*4.81)
			if full<clampf(room,2.34,3.16):
				continue
			var score := weight+minf(3.75,full)
			if score>value:
				value = score
				_arc = side
				room = full
	return room


func _manual_drop() -> bool:
	if not _manual or _on_line or _arc!=Vector3.ZERO or _overhead>=.01:
		return false
	var runner := session.player as Duel.Climber
	# Keep the low shoulder on release, unless the feet are about to land.
	return runner.velocity.y< -8. or (runner.velocity.y<.0 and (runner.air_braking or _fall_room>.9)
			and not runner._over_floor(runner.position))


# As a climber drops past an edge, the long boom can cross the same lip
# a few ticks later. Withdraw at the manual rate while the eye is still clear.
func _dropping_past_edge(reach := distance) -> bool:
	if _on_line or session.player.velocity.y>= -8.:
		return false
	var deck := session._grove.spawn_points[session.nearest_pad]
	var chest := session.player.chest()
	return chest.y<deck.y and chest.distance_squared_to(deck)<reach*reach


# Manual aim fixes the viewing direction. Move the boom within the same
# screen margins the automatic shot uses when turning toward the player.
func _manual_return(origin: Vector3, desired: Vector3, future: Vector3, steer: Vector3, dt: float) -> Vector3:
	var view := Basis.from_euler(Vector3(pitch,yaw,_bank))
	steer = view*_frame_limit(view.transposed()*steer).normalized()
	var turn := _arc.angle_to(steer)
	if turn>5.2*dt:
		steer = _arc.slerp(steer,5.2*dt/turn)
	var reach := maxf(distance-30.*dt,minf(4.71,desired.length()))
	var arm := steer*reach
	var room := _travel(origin,arm)
	var forecast := _travel(future,arm) if future!=origin else room
	# Hold a clearer angle for a moment while pulling in for the blocked
	# one. A vertical shot has already moved the eye toward the player.
	if room<distance-.65 and _overhead<.01:
		var previous := (position-origin).normalized()*reach
		var clear := _travel(origin,previous)
		# Try the smaller rise first to limit the shift past a thin branch.
		if clear<=room+.3:
			for lift: float in [.22,.52]:
				previous = arm+Vector3.UP*lift
				# After release, a rising camera can push the falling
				# climber below the frame. Keep the glide margins.
				if not _on_line:
					var local := view.transposed()*previous
					if _frame_limit(local)!=local:
						break
				clear = _travel(origin,previous)
				if clear>room+.3:
					break
		if clear>room+.3:
			arm = previous
			steer = arm.normalized()
			room = clear
			forecast = minf(forecast,_travel(future,arm))
	_arc = steer
	if steer.dot(desired.normalized())>.999 and minf(forecast,room)>3.45:
		# A slow glide skips the long sweep. Keep rounding the branch
		# if it would catch the shoulder just after the turn.
		var glide := future==origin and not _on_line and session.player.velocity.y< -3.
		if not glide or _travel(origin+session.player.velocity*.167,desired)>3.45:
			_arc = Vector3.ZERO
	return _place_arm(origin,arm,room,forecast,dt)


func _low_shot(origin: Vector3, desired: Vector3, future: Vector3, dt: float,tilt: float) -> Vector3:
	var want := desired.normalized()
	var prev := _arc
	if prev==Vector3.ZERO:
		# The eye-height fallback points almost straight up, regardless of aim.
		prev = want if _reset or not hero_visible else (position-origin).normalized()
	var move := (session.player.velocity*.36).limit_length(6.65)
	var ahead := origin
	if future!=origin:
		ahead += move.normalized()*_probe(origin,move)
	var shift := session.player.velocity.length()*.119
	var soon := origin.lerp(ahead,minf(1.,shift/maxf(.01,origin.distance_to(ahead))))
	var choice := _find_arc(origin,desired,prev,soon,ahead)
	var steer := _follow_arc(origin,prev,choice,want,soon,dt)
	if _manual:
		return _manual_return(origin,desired,future,steer,dt)
	var room := _clear_arc(origin,prev,choice,steer)
	# The chosen escape can be farther around a fork than we need
	# this tick. Try a shorter step, especially near the frame edge.
	var step := prev.angle_to(_arc)
	var edge := _framing_ledge()
	var limit := (5.2 if absf(basis.x.dot(prev))>.35 else 10.)*dt
	# Leave room for the view to turn toward the wall at the same time.
	if edge:
		limit = 3.4*dt
	if step>limit and not _reset:
		var closer := prev.slerp(_arc,limit/step)
		# Use the same clearance over the lip as the incoming boom.
		# Keep easing through a catch even while the eye is pinned.
		var arm := closer*4.81
		var clear := _travel(origin,arm)
		if clear>=arm.length() or (_on_line and distance<1.45) or (edge and clear>=distance):
			_arc = closer
			room = clear
	var adjusted := _arc
	if adjusted.dot(want)>.998 and room>3.45:
		_arc = Vector3.ZERO
	var eased := lerpf(distance,minf(4.71,desired.length()),1.-exp(-8.3*dt))
	if distance>4.71 and _dropping_past_edge():
		eased = minf(eased,move_toward(distance,4.71,30.*dt))
	# Stay on the longer chase boom when there is still room to ease in.
	if room>=4.8 and eased>room:
		var extended := _travel(origin,adjusted*eased)
		# A graze can register only on the longer sweep. Hold the last
		# angle if the entire boom still fits there.
		if extended<MIN_AUTO_ARM and _sweep(origin,prev*eased)>=1.:
			_arc = prev
			adjusted = prev
			room = eased
		else:
			# The shorter sweep already cleared the lip. Keep that reach
			# when extending it would put the camera behind the branch.
			room = maxf(room,extended) if edge else extended
	var angle := atan2(adjusted.x,adjusted.z)
	# Carry the shoulder offset around the turn, limiting it on vertical climbs.
	var lateral := clampf(wrapf(atan2(desired.x,desired.z)-yaw,-PI,PI),-.42,.42)
	var vertical := clampf(pitch+tilt+asin(clampf(want.y,-1.,1.)),-.17,.26)
	var align := wrapf(angle-lateral-yaw,-PI,PI)
	_offset = Vector2(align,vertical-pitch-asin(clampf(adjusted.y,-1.,1.)))
	distance = minf(room,eased)
	hero_occlusion = 1.-smoothstep(1.14,2.36,distance)
	hero_visible = hero_occlusion<.999
	return origin+adjusted*distance


# On recenter, find a view of the reachable grip. Hold until movement, aim or cast.
func _perch_view(origin: Vector3, target: Vector3, fallback: Vector3) -> Vector3:
	var line := origin-target
	var space := get_world_3d().direct_space_state
	var forward := line.normalized()
	var rear := atan2(line.x,line.z)
	var preferred := fallback.normalized()
	var margin := session.grip_radius()+.08
	var best := -INF
	var arm := Vector3.ZERO
	for step: int in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6,-6,7,-7]:
		var angle := rear+step*.397
		var dir := Vector3(sin(angle),.0,cos(angle))
		for slope: float in [-.38,.02,-.86,-.21,.25,-1.75]:
			var axis := (dir+Vector3.UP*slope).normalized()
			var aim := axis.dot(preferred)+axis.dot(forward)
			if aim+2.4<best:
				continue
			_probe_ray.from = origin
			_probe_ray.to = origin+axis*4.88
			var hit := space.intersect_ray(_probe_ray)
			var room := origin.distance_to(hit.position)-.32 if hit else 4.88
			if room<1.75:
				continue
			for reach: float in [room,minf(room*.72,3.12),2.05]:
				if reach<1.75 or reach>room:
					continue
				var candidate := axis*reach
				var ray := (line+candidate).normalized()
				var value := aim+_spacing(axis,ray,reach)
				if value<=best:
					continue
				var eye := session._view_ray(origin+candidate,target)
				if eye and eye.position.distance_to(target)>margin:
					continue
				# Cast back to reject camera positions inside hollow boughs.
				if _probe(origin+candidate,-candidate)<reach-.01 or _sweep(origin,candidate)<1.:
					continue
				best = value
				arm = candidate
				if best>3.62:
					return arm
				break
	return arm


# Separate head and marker in screen space. Prefer a longer boom when both fit.
func _spacing(axis: Vector3, ray: Vector3, reach: float) -> float:
	var middle := axis+ray
	var plane := Vector2(middle.x,middle.z).length()
	if plane<.04 or axis.dot(ray)<-.39:
		return -INF
	var horizon := Vector3(-middle.z,.0,middle.x)/plane
	var direction := middle.normalized()
	var up := horizon.cross(direction)
	var width := absf(horizon.dot(axis))
	var height := up.dot(axis)
	var ratio := maxf(width*1.25,absf(height)*2.14)/maxf(.01,axis.dot(direction))
	var value := minf(2.4,reach*.55)-absf(ratio-.68)-6.*maxf(.0,ratio-1.)
	var gap := maxf(width*1.52,height)
	value -= 2.94*(1.-smoothstep(.17,.68,gap*reach))
	value -= 1.24*(1.-smoothstep(-.13,.16,height))
	return value


# Tilt the arm independently of the reticle. Sweep to the actual eye
# and keep the face above the lip as the hands settle onto the branch.
func _above_lip(origin: Vector3, dt: float) -> Vector3:
	var rise := Vector3.UP*1.72
	if _sweep(origin,rise)<1.:
		return Vector3.ZERO
	var view := Basis.from_euler(Vector3(pitch,yaw,_bank))
	var reach := move_toward(distance,MIN_AUTO_ARM,dt*30.)
	# Ease sideways from the last clear shoulder instead of changing sides in one tick.
	var side := move_toward(view.x.dot(position-origin),.0,dt*16.)/reach
	for i in range(4,27):
		var arm := view*Vector3(side,.04*i,1.).normalized()*reach
		if _sweep(origin+rise,arm-rise)==1. and not session._view_ray(origin+arm,origin+Vector3.UP*.40):
			distance = reach
			hero_occlusion = 1.-smoothstep(1.14,2.36,distance)
			hero_visible = hero_occlusion<.999
			return arm
	return Vector3.ZERO


func _can_frame_ledge() -> bool:
	return auto_pan and not session.free_look and session.lock_index<0 and (not _manual or pitch<.0)


func _framing_ledge() -> bool:
	if not _can_frame_ledge():
		return false
	return (session.player as Duel.Climber).grip.mode in [
		Duel.Climber.SurfaceGrip.Mode.LEDGE,Duel.Climber.SurfaceGrip.Mode.MANTLE]


func _clear_arm(origin: Vector3, dest: Vector3, velocity: Vector3, turn: Vector2, dt: float) -> Vector3:
	# Sweep past corners that rays miss. Hold yaw when crossing the anchor.
	var arm := dest-origin
	if not _manual or _arc!=Vector3.ZERO:
		_sliding = false
	if session.finding_grip() and session.player.grounded and velocity.length_squared()<.32:
		if _reset:
			_perch_arm = _perch_view(origin,session.grip_goal(),arm)
		if _perch_arm!=Vector3.ZERO and _sweep(origin,_perch_arm)>=1.:
			_arc = _perch_arm.normalized()
			var direction := atan2(_arc.x,_arc.z)
			_offset = Vector2(wrapf(direction-yaw,-PI,PI),-asin(clampf(_arc.y,-1.,1.))-pitch)
			distance = _perch_arm.length()
			hero_occlusion = 1.-smoothstep(1.14,2.36,distance)
			hero_visible = hero_occlusion<.999
			return origin+_perch_arm
	_perch_arm = Vector3.ZERO
	var remaining := _travel(origin,arm)
	var future := origin
	var forecast := arm.length()
	var beyond := Vector3.ZERO
	var dropping := _manual_drop()
	if velocity.length_squared()>28. or dropping:
		# A braked descent can carry the eye through a deck even at low speed.
		var motion := velocity*(.202 if velocity.y>5. else .167)
		var ahead := motion.limit_length(3.32)
		if motion!=ahead:
			beyond = motion
		future = origin+ahead
		forecast = _travel(future,arm)
		if session.player.grounded and ahead.dot(arm)<.0 and forecast<remaining:
			# When running at a wall, forecast up to the face. A camera
			# sweep from inside it can send the lens around an empty corner.
			var wall := _sweep(origin,ahead)
			if wall<1.:
				future = origin+ahead*wall
				forecast = _travel(future,arm)
		elif ahead.y<-.4 and forecast<remaining:
			# The feet will catch the landing before the chest can cross it.
			# Looking ahead from below the surface would snap the lens under it.
			var step := _sweep(origin-Vector3.UP*.73,ahead)
			if step<1.:
				future = origin+ahead*step
				forecast = _travel(future,arm)
	# A thin bough can graze the boom for several ticks on a fast reel.
	# Slip over or under it while easing in to the shorter safe distance.
	if future!=origin and remaining+.65<minf(distance,forecast):
		for nearby: Vector3 in [arm+Vector3.UP*.10,arm-Vector3.UP*.18,
				arm.rotated(Vector3.UP,.05),arm.rotated(Vector3.UP,-.05)]:
			if _sweep(origin,nearby)>=1.:
				forecast = _travel(future,nearby)
				# After lifting over a bough follow the new forecast. Below
				# or beside it the eye may still need to pull in on the next tick.
				if nearby.y<=arm.y:
					forecast = minf(forecast,remaining)
				arm = nearby
				remaining = arm.length()
				break
	# When looking down at a catch, let the boom round the lip without
	# steering. Active look input raises just the boom, preserving aim.
	var edge := _framing_ledge()
	if _manual:
		# A shallow boom can meet the bough just before the hands do.
		# Stay above it for the catch, even if the player has stopped turning.
		var low := arm.y<1.02 and distance<=MIN_AUTO_ARM
		var reach := MIN_AUTO_ARM + (30.*dt if _arc!=Vector3.ZERO else .0)
		var blocked := edge and ((turn!=Vector2.ZERO and distance<=reach) or (low and _arc==Vector3.ZERO))
		if dropping and (remaining<1.45 or (low and forecast<1.45)) and _can_frame_ledge():
			blocked = not _dropping_past_edge(arm.length()) and _sweep(origin+Vector3.UP*1.02,arm)==1.
		if blocked:
			var lifted := _above_lip(origin,dt)
			if lifted!=Vector3.ZERO:
				if edge:
					_arc = lifted.normalized()
				return origin+lifted
	if _manual and edge and minf(remaining,forecast)<MIN_AUTO_ARM:
		# Avoid changing sides while the view is pinned against the wood.
		if turn==Vector2.ZERO and (_arc==Vector3.ZERO or hero_visible):
			_manual = false
		elif _arc==Vector3.ZERO:
			# Start from this frame's aim. Subsequent turns move the arm below.
			_arc = arm.normalized()
			return _low_shot(origin,arm,future,dt,.0)
	# During a manual turn keep the viewing ray under the player's control.
	# A shorter boom can pass a trunk without orbiting back against the mouse.
	if _manual:
		if _arc!=Vector3.ZERO:
			_arc = _arc.rotated(Vector3.UP,turn.x)
			_arc = _arc.rotated(Vector3.RIGHT.rotated(Vector3.UP,yaw),turn.y)
			return _low_shot(origin,arm,future,dt,.0)
		# The long swing forecast can miss a narrow branch in between.
		if _on_line and future!=origin and forecast>MIN_AUTO_ARM:
			forecast = minf(forecast,maxf(MIN_AUTO_ARM,_travel(origin.lerp(future,.34),arm)))
		# The forecast can pass below the boards while the eye is still
		# above them. Keep the shortest clear arm until the lip passes.
		if dropping and future.y<origin.y-1. and remaining>1.45 and forecast>1.45:
			var room := minf(_travel(origin.lerp(future,.34),arm),_travel(origin.lerp(future,.67),arm))
			if room<forecast and _sweep(origin-Vector3.UP*.73,future-origin)>=1.:
				forecast = room
		# Ease in before a continued turn would drive the eye into the wood.
		# A flick should only anticipate the immediate surroundings.
		if turn!=Vector2.ZERO:
			var lead := (turn*(.13/dt)).limit_length(.45)
			var right := Vector3.RIGHT.rotated(Vector3.UP,yaw)
			for t: float in [.25,.5,.75,1.]:
				var next := arm.rotated(right,lead.y*t).rotated(Vector3.UP,lead.x*t)
				forecast = minf(forecast,_travel(origin,next)+t*.5)
		return _place_arm(origin,arm,remaining,forecast,dt,dropping)
	# Combine deck and branch tilts before sweeping again on a quick turn.
	var high := arm
	var room := minf(remaining,forecast)
	# On a rescue ascent, start steering around the lip while the lens is
	# still free to turn beneath it. An upward slide would push it into the deck.
	var rising := velocity.y>5. and not session.player.grounded
	var level := arm if rising else _floor_slide(origin,arm,room)
	arm = _under(origin,level,future,room,dt)
	var tilt := .0
	if arm!=high:
		var mid := asin(clampf(level.normalized().y,-1.,1.))
		tilt = .729*(asin(clampf(high.normalized().y,-1.,1.))-mid)
		tilt = minf(tilt,.312-pitch-mid)
		tilt += .84*(mid-asin(clampf(arm.normalized().y,-1.,1.)))
		remaining = _travel(origin,arm)
		forecast = _travel(future,arm) if future!=origin else arm.length()
		room = minf(remaining,forecast)
	# Try dipping below the timber before orbiting around it. Keep that lower
	# sightline during the entire detour, including the return to chase.
	var height := session._grove.spawn_points[session.nearest_pad].y
	var high_line := origin.y>height+1.81 and (velocity.y>2. or session.player.hooked)
	var near_fork := edge or rising or (not session.player.grounded and (origin.y<height-.24 or high_line))
	if _arc!=Vector3.ZERO or (near_fork and room<3.65) or (_on_line and arm.y>-.7 and
			not session.player.grounded and _masks_head(origin,arm)):
		_swing_side = .0
		_clear_hold = .0
		return _low_shot(origin,arm,future,dt,tilt)
	var low := arm
	arm = _slip(origin,arm,future,room,dt)
	var length := maxf(.01,arm.length())
	if low!=arm:
		remaining = _travel(origin,arm)
		forecast = _travel(future,arm) if future!=origin else length
	if future!=origin and velocity.y< -4.:
		# The long forecast can be clear on the far side of a narrow bough.
		forecast = minf(forecast,_travel(origin.lerp(future,.34),arm))
		# A fast drop can carry the boom into the lip just beyond the short probe.
		# Check the whole descent too, unless the feet will land first.
		if beyond!=Vector3.ZERO and _dropping_past_edge(length):
			var far_room := _travel(origin+beyond,arm)
			if far_room<forecast and _sweep(origin-Vector3.UP*.73,beyond)>=1.:
				forecast = far_room
	_offset.y += tilt*(1.-.56*absf(_swing_side))
	# Preserve viewing distance while only the predicted path hits the trunk.
	if remaining<2.18:
		_swing_side = .0
		_clear_hold = .0
		return _low_shot(origin,low,future,dt,tilt)
	return _place_arm(origin,arm,remaining,forecast,dt)


# Keep the reticle fixed while the boom skims a branch or the lip of a deck.
func _manual_slide(origin: Vector3, arm: Vector3, reach: float, remaining: float, dt: float) -> Vector3:
	var turn := angle_difference(rotation.y,yaw)
	# On a quick turn on foot, take the new sightline immediately if
	# the runner still fits. Carrying the old shoulder can expose a new rival.
	if not _sliding and session.player.grounded and session.lock_index<0 and remaining>1.45 and absf(turn)>8.*dt:
		return Vector3.ZERO
	var view := Basis.from_euler(Vector3(pitch,yaw,_bank))
	var blocked := remaining<reach
	if blocked:
		# Leave room to see over the boards while hanging. Withdraw if
		# the climber drops through instead, before the boom crosses them.
		if _dropping_past_edge(arm.length()) or _overhead>.01:
			reach = move_toward(distance,1.5,dt*30.)
		elif (session.player as Duel.Climber).grip.mode==Duel.Climber.SurfaceGrip.Mode.LEDGE:
			reach = move_toward(distance,4.31,dt*14.)
		else:
			reach = move_toward(distance,3.2 if session.player.grounded else 3.8,dt*22.)
	var prior := (position-origin).rotated(Vector3.UP,turn).normalized()*reach
	var next := prior
	if not blocked:
		var target := arm.normalized()*reach
		next = prior.move_toward(target,dt*22.)
		if next==target:
			return Vector3.ZERO
	elif not _on_line and session._view_ray(origin+prior,origin+Vector3.UP*.25):
		next.y += dt*16.
	var rise := Vector3.UP*1.02
	for nearby: Vector3 in [next,prior,prior+Vector3.UP*.24,prior+view.x*.32,
			prior-view.x*.32,prior-Vector3.UP*.32,prior+Vector3.UP*.52,prior+view.x*.64,prior-view.x*.64]:
		var local := _frame_limit(view.transposed()*nearby,true)
		var shift := view*local.normalized()*reach
		# Keep the lock's line of sight. Losing it changes dash steering.
		if session.lock_index>0:
			var rival := session.actors[session.lock_index]
			if session._view_ray(origin+shift,rival.chest()) and session._view_ray(
					origin+shift,rival.position+Vector3.UP*1.74):
				continue
		if _travel(origin,shift)>=shift.length():
			return shift
		# Hanging below the lip can leave just the head exposed. Guard
		# the path above the boards and check that we can see the head.
		if shift.y>.0 and _sweep(origin,rise)==1. and _sweep(origin+rise,shift-rise)==1. and not session._view_ray(
				origin+shift,origin+Vector3.UP*.65):
			return shift
	return Vector3.ZERO


func _place_arm(origin: Vector3,arm: Vector3,remaining: float,forecast: float,dt: float,
		dropping := _manual_drop()) -> Vector3:
	var length := maxf(.01,arm.length())
	var target := maxf(1.5 if _manual and not _framing_ledge() else MIN_AUTO_ARM,forecast)
	# Judge the lip against the full arm so pulling in cannot slow the retreat.
	var speed := 30. if _manual or _dropping_past_edge(length) else 21.
	if dropping and forecast<1.45:
		speed = 42.
	var eased := (move_toward(distance,target,dt*speed) if target<distance
			else lerpf(distance,target,1.-exp(-8.3*dt)))
	if _manual and _arc==Vector3.ZERO and not _reset and distance>2.36 and (
			_sliding or (_overhead<.01 and distance-remaining>.8)):
		var slide := _manual_slide(origin,arm,eased,remaining,dt)
		_sliding = slide!=Vector3.ZERO
		if _sliding:
			arm = slide
			length = slide.length()
			remaining = length
			eased = length
	else:
		_sliding = false
	# Turning to track a rival can clip the final, tilted arm even at rest.
	if eased-remaining>.42 and not _manual and not _reset:
		for nearby: Vector3 in [arm+Vector3.UP*.37,arm.rotated(Vector3.UP,.05),arm.rotated(Vector3.UP,-.05)]:
			if _sweep(origin,nearby.normalized()*eased)>=1.:
				arm = nearby.normalized()*length
				remaining = eased
				break
	# Let the eye drop clear of the far corner before extending again.
	if dropping and eased>distance:
		if (session.player as Duel.Climber).air_braking:
			# The braces hang slightly below the deck collider.
			eased = minf(eased,maxf(distance,_travel(origin+Vector3.UP*.15,arm)))
		if distance<1.45 and _sweep(position,origin+arm*(eased/length)-position)<1.:
			eased = distance
	distance = minf(remaining,eased)
	var destination := origin+arm*(distance/length)
	hero_occlusion = 1.-smoothstep(1.14,2.36,distance)
	hero_visible = hero_occlusion<.999
	if distance<1.45 and not dropping:
		# When pinned, raise the lens to eye height without losing aim or crossing a beam.
		var offset := Vector3.UP*.79
		var eye := origin+Vector3.UP*_travel(origin,offset)
		var lateral := arm*(minf(distance,.19)/length)
		var close := eye+arm.normalized()*_travel(eye,lateral)
		destination = close.lerp(destination,smoothstep(.55,1.45,distance))
	return destination


# Follow a knockout toward the camera without tilting the horizon.
func _fall(runner: Duel.Actor,dt: float):
	var t := runner.DEATH_TIME-runner.death_left
	var drift := (1.-exp(-4.8*t))*.194
	var dest := _fall_start+_fall_axis*drift+Vector3.UP*smoothstep(.1,1.11,t)*1.88
	var gap := (dest-runner.chest()).slide(Vector3.UP)
	var sideways := gap.slide(_fall_back)
	dest -= (sideways-sideways.limit_length(4.51))*smoothstep(.31,.91,t)
	var approach := gap.dot(_fall_back)
	dest += _fall_back*maxf(.0,4.96-approach)*smoothstep(.0,.24,t)
	position = _fall_view.follow(get_world_3d().direct_space_state,position,dest,
			runner.chest(),runner.velocity,dt)
	var behind := position-runner.chest()
	var flat := maxf(.1,Vector2(behind.x,behind.z).length())
	var weight := smoothstep(.0,.134,t)*dt
	var swivel := wrapf(atan2(behind.x,behind.z)-yaw,-PI,PI)
	yaw += clampf(swivel*9.12,-3.53,3.53)*weight
	var tilt := clampf(atan2(-behind.y,flat),-1.28,.97)
	pitch = lerpf(pitch,tilt,minf(1.,8.47*weight))
	_bank = move_toward(_bank,.0,dt*.38)
	rotation = Vector3(pitch+.017*cos(t*52.)*exp(-t*8.),yaw,_bank)
	fov = lerpf(fov,66.,1.-exp(-3.4*dt))
	hero_occlusion = 1.-smoothstep(1.26,2.37,behind.length())
	hero_visible = hero_occlusion<.999
	_look = Vector2.ZERO
	_ride = .0
	_strike = .0
	_axial = .0
	_impact = .0


func tracking_rival() -> bool:
	return not session.free_look and (session.lock_index>0 or _tracking>.0)


func follows_swing(look := Vector2.ZERO) -> bool:
	# Sustained pitch alone also keeps the orbit timer from expiring.
	return auto_pan and session.started and not session.free_look and not tracking_rival() and look.length_squared()<=.01


# A held direction turns with the orbit. The path reuses this calculation.
func follow_turn(heading: float, v: Vector3, dt: float) -> float:
	if Vector2(v.x,v.z).length()>8.:
		var lead := atan2(-v.x,-v.z)
		var turn := wrapf(lead-heading,-PI,PI)
		if absf(turn)<2.3:
			return clampf(turn*1.38,-1.27,1.27)*dt
	return .0


func _track(dt: float):
	if session.free_look:
		_tracking = .0
		return
	var forced := session.lock_index>0 and not session.player.dead
	if forced:
		_follow = session.lock_index
		_tracking = move_toward(_tracking,1.,dt*6.)
	else:
		_tracking = move_toward(_tracking,.0,dt*8.)
	if _tracking>0. and _follow>0:
		var target := session.actors[_follow]
		var p := target.chest()+target.velocity*.048
		var line := p-_focus-Vector3.UP*1.84
		var flat := Vector2(line.x,line.z).length()
		var kick := clampf(.9/maxf(flat,3.),.0,.23)
		var to := atan2(-line.x,-line.z)+kick
		var rate := _tracking*(1.-exp(-7.68*dt))
		yaw += clampf(wrapf(to-yaw,-PI,PI)*rate,-4.38*dt,4.38*dt)
		var slope := atan2(line.y,flat+4.6)
		# Avoid scraping the deck when looking up at airborne opponents.
		if session.player.grounded:
			slope = minf(slope,.294)
		pitch = lerpf(pitch,slope,rate)
	elif auto_pan and _look_time==0. and session.started and not session.player.dead:
		# Orbit with the player around a trunk so left and right remain readable.
		var grip := (session.player as Duel.Climber).grip
		if grip.mode!=Duel.Climber.SurfaceGrip.Mode.FREE:
			var face := atan2(grip.normal.x,grip.normal.z)
			yaw += clampf(angle_difference(yaw,face)*5.,-3.8,3.8)*dt
			var rise := .0
			if grip.mode==Duel.Climber.SurfaceGrip.Mode.WALL:
				rise = smoothstep(1.2,6.,session.player.velocity.y)
			pitch = lerpf(pitch,lerpf(-.16,.39,rise),1.-exp(-4.*dt))
			return
		# Follow committed swings. Leave manual aim and strafing alone.
		var v := session.player.velocity
		if session.player.hooked:
			yaw += follow_turn(yaw,v,dt)
		var drop := clampf(v.y*.016-.09,-.36,.16)
		if session.player.position.y<-.86:
			drop = maxf(drop,.16)
		# Keep the landing low in frame on high arcs. Recover it after a rescue.
		var high := smoothstep(10.,31.,session.player.position.y)
		if session._grove.practice:
			# The launch ledge and the upper crossings are well above the floor.
			# Only pitch toward it once the ranger actually starts dropping.
			high *= smoothstep(5.,24.,-v.y)
		if (session.player as Duel.Climber).diving:
			high = maxf(high,smoothstep(6.,24.,-v.y))
		drop = lerpf(drop,-1.08,high)
		var catch_up := 4.85 if pitch>.33 and session.player.hooked else 2.3
		pitch = lerpf(pitch,drop,1.-exp(-catch_up*dt))
