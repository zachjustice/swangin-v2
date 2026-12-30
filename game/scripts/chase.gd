extends "res://scripts/chase_clearance.gd"

const Arm := preload("res://scripts/chase_arm.gd")

enum SwingView { STEADY, BANKED, LOOK_AHEAD }
const VIEW_NAMES := ["Steady","Banked","Look ahead"]
const MAX_PITCH := deg_to_rad(89.5)
const HORIZON := 1200.
const ARM := 5.14
const DOOR_SHOULDER := .187
const SHOULDER := 1.86
const EYE := 2.12
const LENS := 57.
var sensitivity := 1.
var swing_view := SwingView.STEADY
var _focus := Vector3.ZERO
var _look := Vector2.ZERO
var _lift := .0
var _shoulder := .0
var _clock := 0.
var _look_time := 0.
var _pan := Vector2.ZERO
var _pan_span := .0
var _pan_left := .0
var _speed := 0.
var _intro := 0.
var _strike := .0
var _axial := .0
var _ride := .0
var _swing_zoom := .0
var _backswing := .0
var _turn_weight := .0
var _turn_lead := .0
var _lead_angle := .0
var _fall_view := preload("res://scripts/fall_view.gd").new()
var _fall_start := Vector3.ZERO
var _fall_axis := Vector3.ZERO
var _fall_back := Vector3.ZERO
var _lens := CameraAttributesPractical.new()
var _impact := 0.
var _pulse_rate := .0
var _dolly := 1.
var _blend := .0
var _script := false
var _priming := false
var _door := 0.
var _unscaled_eye := Vector3.INF
var _unscaled_fov := LENS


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


func _prime():
	_priming = true
	_portrait()
	reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	_priming = false
	if session.state==Duel.READY:
		_portrait()
		reset_physics_interpolation()


func _knock(_who: int, victim: int, _at: Vector3):
	if victim==0:
		_impact = 1.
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


func _zoom(dt: float) -> float:
	var slope := clampf(_pulse_rate+16.*_pulse,-60.,60.)
	var decay := exp(-16.*dt)
	_pulse = clampf((_pulse+slope*dt)*decay,-1.5,1.5)
	_pulse_rate = slope*decay-16.*_pulse
	return _pulse


func title():
	_restore_eye()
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
		rotation = Vector3(-.72,YAW,.0)
		position = session.player.chest()+Vector3.UP*1.2+basis.x+5.74*basis.z
		fov = 121.
		return
	var sway := sin(_clock*.24)*.052
	var results := session.state==Duel.WON
	var base := session.actors[session.winner if results else 0].position
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if results:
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
	_restore_eye()
	_pan_left = .0
	_overhang = .0
	_shoulder = .0
	_look = Vector2.ZERO
	_manual = false
	_overhead = .0
	_lift = .0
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
	_dolly = 1.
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
		_fit_ranger(session.player)
		reset_physics_interpolation()


func _restore(who: int):
	if who==0:
		if session._grove.practice:
			start(false)
			return
		recenter()
		_dolly = .38


func recenter():
	_pan_left = .0
	_pulse = .0
	_pulse_rate = .0
	_manual = false
	_overhead = .0
	_lift = .0
	_fall_room = .0
	var p := session.player
	var dir := p.position-session.recenter_goal()
	_door = session.doorway()
	var radius := Vector2(dir.x,dir.z).length()
	yaw = atan2(dir.x,dir.z) if radius>1. else p.rotation.y
	pitch = clampf(atan2(-dir.y-1.64,maxf(dir.length()+4.2,3.))-.04,-.63,.6)
	if p.position.y< -1.42 or p.position.y>11. or session.low_grip>.0:
		pitch = clampf(atan2(-dir.y-1.74,maxf(radius,.5)),-1.27,1.37)
		if radius>4.:
			yaw += asin(lerpf(.94,DOOR_SHOULDER,_door)/radius)
	elif absf(p.position.z)>18. and (p.grounded or (p.velocity.y>.0 and p.position.y<4.5)):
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
	if session._grove.solo and not session.finding_grip():
		_pan = Vector2(angle_difference(rotation.y,yaw),pitch-rotation.x)
		_pan_span = .14+.119*_pan.length()
		_pan_left = _pan_span
		_look_time = maxf(_look_time,_pan_span+.24)
		yaw = rotation.y
		pitch = rotation.x
	else:
		distance = 5.75
		_reset = true


func _input(event: InputEvent):
	if not session or session.state!=Duel.ACTIVE or session.player.dead:
		return
	if event is InputEventMouseMotion and (not _script or event.device==-7):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _script:
			_look += event.screen_relative


func look_turn(look := _look) -> float:
	return -look.x*.00244*sensitivity if look.length_squared()>.01 else .0


func held_look(dt: float) -> Vector2:
	if session.free_look or session._aim_on_rope or not session.controller:
		return Vector2.ZERO
	return session.controller.look_delta(dt)


func control_heading() -> float:
	var detour := _offset!=Vector2.ZERO or _grip_bias!=Vector2.ZERO
	var base := rotation.y-_lead_angle if detour and not _deflected and _look.length_squared()>.01 else yaw
	return base+look_turn()


func _swing_framing(p: Duel.Climber, turn: float, dt: float):
	var swinging := p.hooked and not p.grounded
	var zoom := smoothstep(7.5,21.,_speed) if swinging else .0
	_swing_zoom = lerpf(_swing_zoom,zoom,1.-exp(-dt*(8. if swinging else 4.6)))
	var lead := .0
	var returning := .0
	if swinging and not session.free_look and not weapon_aim():
		var toward := p.velocity.dot(Vector3.BACK.rotated(Vector3.UP,yaw))
		returning = smoothstep(.5,9.,toward)*smoothstep(4.,10.,p.rope_length)
		var yaw_rate := -(p.swing_turn if p.swing_turn!=.0 else turn)/dt
		var look := signf(yaw_rate)*smoothstep(.08,3.1,absf(yaw_rate))
		var steer := p._steer.dot(p.basis.x)
		var speed := Vector2(p.velocity.x,p.velocity.z).length()
		lead = lerpf(steer,signf(look),absf(look))*smoothstep(5.,18.,speed)
		lead *= (1.-smoothstep(.32,.98,absf(pitch)))*(1.-_strike)
	_backswing = lerpf(_backswing,returning,1.-exp(-dt*7.))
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
	var previous := position
	_restore_eye()
	_clock += dt
	if session.state in [Duel.READY,Duel.WON]:
		_portrait()
		return
	var runner := session.player
	var focus_mix := session.finish_blend(.47)
	if focus_mix>.0:
		_lens.dof_blur_far_distance = maxf(6.,distance+1.)
		_lens.dof_blur_amount = .077*focus_mix
		if attributes==null:
			attributes = _lens
	if runner.dead:
		return
	var kit := (runner as Duel.Climber).kit
	var aim := kit.enabled and kit.aiming and kit.weapon!=Duel.Arsenal.Weapon.SWORD
	_shoulder = move_toward(_shoulder,float(aim),dt*5.8)
	var zoom := smoothstep(.0,1.,_shoulder)
	var feet := runner.position
	var speed := runner.velocity.length()
	_speed = lerpf(_speed,speed,1.-exp(-6.4*dt))
	_air_turn = move_toward(_air_turn,0. if runner.grounded else 1.,dt*5.2)
	var striking := (runner as Duel.Climber).strike_eta < .32
	var hold := _strike>.42 and _impact>.53
	_strike = lerpf(_strike,1. if striking or hold else .0,1.-exp(-dt*(9. if striking else 4.1)))
	_impact = maxf(.0,_impact-3.9*dt)
	_look_time = maxf(.0,_look_time-dt)
	_intro = maxf(.0,_intro-dt)
	var turn_input := -_look*.00244*sensitivity
	var looking := _look.length_squared()>.01
	if runner.hooked and not _on_line and not session.free_look:
		_manual = _manual and looking and _arc!=Vector3.ZERO
		if auto_pan and pitch>.38:
			_look_time = minf(_look_time,.16)
	_on_line = runner.hooked
	if not _on_line or session.free_look or (_arc==Vector3.ZERO and _offset==Vector2.ZERO):
		_deflected = false
	if looking:
		_pan_left = .0
		session.cancel_grip()
		yaw = wrapf(control_heading(),-PI,PI)
		if not _deflected:
			if _offset!=Vector2.ZERO or _grip_bias!=Vector2.ZERO:
				pitch = rotation.x
			elif not _manual and _look.y>0. and pitch>.30:
				pitch = minf(pitch,rotation.x)
			if not _manual:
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
	var grip := (runner as Duel.Climber).grip
	var overhang := session._grove.solo and grip.blocked and grip.mode==Duel.Climber.SurfaceGrip.Mode.WALL
	var assisted := overhang and auto_pan and _look_time==.0 and not session.free_look
	_overhang = move_toward(_overhang,float(assisted),dt*3.6)
	_track(dt)
	_swing_framing(runner as Duel.Climber,turn_input.x,dt)
	var motion := smoothstep(3.,24.,_speed)
	var impulse := _impact*_impact
	var recoil := minf(MAX_PITCH-pitch,impulse*.024*sin(2.*TAU*_impact))
	var pose := Basis.from_euler(Vector3(pitch+recoil,yaw,_bank))
	var camera_arm := lerpf(4.99+motion*1.04,ARM,tight)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var shoulder := lerpf(1.04-motion*.32,SHOULDER*minf(1.,aspect/1.33),tight)
	var open := smoothstep(3.51,4.34,distance)
	var riding := open*smoothstep(7.5,13.6,_speed)*smoothstep(4.62,8.7,runner.rope_length) if runner.hooked else .0
	_ride = lerpf(_ride,riding,1.-exp(-dt*6.))
	camera_arm -= (1.31-.76*_swing_zoom)*_ride
	shoulder += _turn_lead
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
	var falling := .0
	if (auto_pan and not runner.hooked and not runner.grounded
			and not session.finding_grip() and not weapon_aim()
			and (runner as Duel.Climber).grip.mode==Duel.Climber.SurfaceGrip.Mode.FREE):
		var down := -runner.velocity.y
		falling = smoothstep(1.,4.,down)*smoothstep(.2,.9,down/maxf(speed,.01))
		if _look_time>.0:
			falling *= 1.-smoothstep(.22,.48,absf(pitch))
	_fall_room = lerpf(_fall_room,falling,1.-exp(-dt*8.))
	height -= 1.78*_fall_room+1.03*_backswing+.70*_overhang
	camera_arm += .94*_fall_room+1.45*_backswing
	var threshold := session.doorway()
	_door = move_toward(_door,threshold,dt*6.)
	shoulder = lerpf(shoulder,DOOR_SHOULDER,_door)
	height = lerpf(height,1.49,_door)
	camera_arm = lerpf(camera_arm,3.21,_door)
	camera_arm = lerpf(camera_arm,2.24+.55*smoothstep(.28,1.32,pitch),zoom)
	shoulder = lerpf(shoulder,.69,zoom)
	height = lerpf(height,1.69,zoom)
	var pivot := _focus.lerp(feet,zoom*.86)+Vector3.UP*height+pose.x*shoulder
	var dest := pivot+pose.z*camera_arm
	var origin := runner.chest()
	_lift = move_toward(_lift,float(_aiming_up()),dt*5.2)
	if _lift>.0 and dest.y<origin.y:
		var low := origin.y-.3*tanh((origin.y-dest.y)/.3)
		dest.y = lerpf(dest.y,low,smoothstep(.0,1.,_lift))
	var dropping := not runner.hooked and runner.velocity.y< -3. and not _framing_ledge()
	var returning := _offset!=Vector2.ZERO
	var destination := Arm.resolve(self,origin,dest,runner.velocity,turn_input,dt)
	if zoom>.0:
		hero_occlusion = 1.-smoothstep(1.14,lerpf(2.36,1.8,zoom),distance)
		hero_visible = hero_occlusion<.999
	if _offset!=Vector2.ZERO:
		pose = Basis.from_euler(Vector3(pitch+_offset.y,yaw+_offset.x,_bank))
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
		var following := _offset==Vector2.ZERO and weapon_aim()
		var turn := (3.4 if dropping and not following else 5.2)*dt
		if change>turn:
			pose = basis.slerp(pose,turn/change)
			if returning and _offset==Vector2.ZERO:
				var angles := pose.get_euler()
				_offset = Vector2(angle_difference(yaw,angles.y),angles.x-pitch)
	if not _manual and _lift==.0 and _perch_arm==Vector3.ZERO:
		pose = _compose(pose,destination-origin)
		if automatic and _arc!=Vector3.ZERO:
			var limit := 5.8*dt
			var change := quaternion.angle_to(pose.get_rotation_quaternion())
			if change>limit:
				var eased := basis.slerp(pose,limit/change)
				var local := eased.transposed()*(destination-origin)
				var lip := _framing_ledge() and _look_time>0. and _frame_limit(local,true)==local
				if not hero_visible or lip or (absf(local.x)<.48*local.z and absf(local.y)<.52*local.z):
					pose = eased
	var high := .85 if session._grove.solo else .30
	if _aiming_up():
		high = .12
	var sight := smoothstep(high,1.19,pitch)*(1.-zoom) if _manual else .0
	_overhead = move_toward(_overhead,sight,dt*4.8)
	if _overhead>0.:
		destination = destination.lerp(origin,_overhead)
		pose = pose.slerp(Basis.from_euler(Vector3(pitch,yaw,_bank)),_overhead)
		hero_occlusion = maxf(hero_occlusion,smoothstep(.34,.62,_overhead))
		hero_visible = hero_occlusion<.999
	pose = pose.rotated(Vector3.UP,_lead_angle)
	var clear := smoothstep(2.72,4.9,distance)
	var target_fov := lerpf(61.9+motion*8.3-clear*(2.23+motion*2.05),LENS,tight)+impulse*1.9
	target_fov += 5.3*_swing_zoom
	if session._grove.solo and _on_line and not session.free_look:
		var local := pose.transposed()*(destination-origin)
		var below := atan2(local.y,maxf(.1,local.z))
		var legs := asin(minf(.9,1.26/maxf(1.,distance)))
		target_fov = maxf(target_fov,minf(69.,2.*rad_to_deg(below+legs)/.92))
	if _manual and _arc!=Vector3.ZERO and _framing_ledge():
		target_fov = maxf(target_fov,minf(88.,100.+2.*rad_to_deg(pitch)))
	if session.finding_grip():
		var up := pose.transposed()*(session.grip_goal()-destination)
		var margin := maxf(.1,-up.z)*.69
		target_fov = maxf(target_fov,minf(84.,2.*rad_to_deg(atan2(up.y,margin))))
		if _reset and runner.grounded:
			fov = target_fov
	target_fov = lerpf(target_fov,46.,zoom)
	pose *= Basis.from_euler(Vector3(kit.recoil.y,kit.recoil.x,.0))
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
	kit.aim_dir = -basis.z
	if kit.weapon==Duel.Arsenal.Weapon.SWORD:
		var reach := Duel.Arsenal.REACH*.73
		var across := (position-runner.chest()).slide(kit.aim_dir).limit_length(reach*.75)
		kit.aim_dir = (across+kit.aim_dir*sqrt(reach*reach-across.length_squared())).normalized()
	_fit_ranger(runner)
	var guard_motion := _manual or runner.body_scale<1.
	if _reset or (guard_motion and previous.distance_squared_to(position)>.25
			and _crosses_timber(previous,position-previous)):
		reset_physics_interpolation()
		_reset = false


func _restore_eye():
	if _unscaled_eye.is_finite():
		position = _unscaled_eye
		fov = _unscaled_fov
		_unscaled_eye = Vector3.INF


func _fit_ranger(runner: Duel.Actor):
	var size := runner.body_scale
	if size==1. or not hero_visible:
		return
	_unscaled_eye = position
	_unscaled_fov = fov
	var step := (runner.chest()-position)*(1.-size)
	var safe := _sweep(position,step) if step.length_squared()>.00001 else 0.
	position += step*safe
	if safe<1.:
		var fraction := 1.-safe*(1.-size)
		var lens := tan(deg_to_rad(fov*.5))
		var local := to_local(runner.chest())
		var aspect := get_viewport().get_visible_rect().size.aspect()
		var margin := maxf(absf(local.x)/aspect,absf(local.y))/maxf(.1,-local.z*.65)
		fov = rad_to_deg(2.*atan(maxf(lens*size/fraction,minf(lens,margin))))


func _fall(runner: Duel.Actor,dt: float):
	_restore_eye()
	var t := Duel.Arsenal.RESPAWN-runner.death_left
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
	_fit_ranger(runner)
	_look = Vector2.ZERO
	_ride = .0
	_strike = .0
	_axial = .0
	_impact = .0


func follows_swing(look := Vector2.ZERO) -> bool:
	return auto_pan and session.started and not session.free_look and not weapon_aim() and look.length_squared()<=.01


func follow_turn(heading: float, v: Vector3, dt: float) -> float:
	if Vector2(v.x,v.z).length()>8.:
		var lead := atan2(-v.x,-v.z)
		var turn := wrapf(lead-heading,-PI,PI)
		if absf(turn)<2.3:
			return clampf(turn*1.38,-1.27,1.27)*dt
	return .0


func _track(dt: float):
	var kit := session._kit(0)
	if session.free_look or kit.aiming or kit.wants_fire():
		return
	if _pan_left>.0:
		var t := smoothstep(.0,_pan_span,_pan_left)
		_pan_left = maxf(.0,_pan_left-dt)
		var change := _pan*(t-smoothstep(.0,_pan_span,_pan_left))
		yaw = wrapf(yaw+change.x,-PI,PI)
		pitch += change.y
		return
	if auto_pan and _look_time==0. and session.started and not session.player.dead:
		var grip := (session.player as Duel.Climber).grip
		if grip.mode!=Duel.Climber.SurfaceGrip.Mode.FREE:
			var face := atan2(grip.normal.x,grip.normal.z)-.84*_overhang
			yaw += clampf(angle_difference(yaw,face)*5.,-3.8,3.8)*dt
			var rise := .0
			if grip.mode==Duel.Climber.SurfaceGrip.Mode.WALL:
				rise = smoothstep(1.2,6.,session.player.velocity.y)
				rise = lerpf(rise,.52,_overhang)
			pitch = lerpf(pitch,lerpf(-.16,.39,rise),1.-exp(-4.*dt))
			return
		var v := session.player.velocity
		if session.player.hooked:
			yaw += follow_turn(yaw,v,dt)
		var drop := clampf(v.y*.016-.09,-.36,.16)
		if session.player.position.y<-.86:
			drop = maxf(drop,.16)
		var high := smoothstep(10.,31.,session.player.position.y)
		if session._grove.practice:
			high *= smoothstep(5.,24.,-v.y)
		if (session.player as Duel.Climber).diving:
			high = maxf(high,smoothstep(6.,24.,-v.y))
		drop = lerpf(drop,-1.08,high)
		var catch_up := 4.85 if pitch>.33 and session.player.hooked else 2.3
		pitch = lerpf(pitch,drop,1.-exp(-catch_up*dt))
