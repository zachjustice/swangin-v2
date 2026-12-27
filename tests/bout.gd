extends SceneTree
## First to five via the main menu. Defaults to Novice. Use --target=100
## to exercise a full-length round and the default score limit.
## godot --headless --path game --fixed-fps 60 --script ../tests/bout.gd -- --regular --seed=16
## --trace logs position and aim every 0.5 s.
## Exit codes are 0 win, 1 loss or timeout, 2 setup or UI failure.
## --check-brake requires a completed bout and an actual counterdash brake.
## Any of the four explorers can win that test.

enum Phase { SETUP, SWING, APPROACH, GUARD, BACK, RESCUE }

const Controls := preload("res://scripts/playback.gd")
const Main := preload("res://scripts/canopy.gd")
const Duel := preload("res://scripts/duel.gd")
const Interface := preload("res://scripts/field_ui.gd")
const PLANAR := Vector3(1,0,1)
const TEAMS := Interface.TEAM
const DIRECTIONS := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_Q]
var scene: Main
var duel: Duel
var controls: Controls
var player: Duel.Climber
var mode := 0
var random_seed := 16
var goal := 5
var seconds := 0
var trace := false
var check_brake := false
var phase := Phase.SETUP
var keys := {}
var grapple := false
var lock := false
var home := Vector3.ZERO
var forward_cast := false
var transition := .0
var age := .0
var last_contact := .0
var swings := 0
var dashes := 0
var tracks := 0
var reels := 0
var returns := 0
var misses := 0
var hits := 0
var opponent := -1
var last_lock := -1.
var rescue_cast := false
var rescues := 0
var from_branch := false
var grip_mark := Vector3.INF
var grip_since := .0
var last_hit := -1.
var brake_checks := 0
var brake_ticks := 0
var brake_fault := false
var sampled_velocity := Vector3.ZERO
var sampled_position := Vector3.ZERO
var sampled_time := .0


func _initialize():
	_play.call_deferred()


func _options() -> bool:
	for arg in OS.get_cmdline_user_args():
		match arg:
			"--novice": mode = 0
			"--regular": mode = 1
			"--veteran": mode = 2
			"--trace": trace = true
			"--check-brake": check_brake = true
			"--no-save": continue
			_:
				var value := arg.get_slice("=",1)
				if not value.is_valid_int():
					return false
				if arg.begins_with("--seed="):
					random_seed = value.to_int()
				elif arg.begins_with("--target="):
					goal = value.to_int()
					if goal<=0 or goal not in Duel.ROUND_TARGETS:
						return false
				elif arg.begins_with("--seconds="):
					seconds = value.to_int()
					if seconds<=0:
						return false
				else:
					return false
	if seconds==0:
		seconds = maxi(165,goal*18)
	return true


func _menu():
	await process_frame
	# Pick the requested round through Settings, leaving the default intact
	# for long tests that should exercise a normal first launch.
	for step in scene.hud._items.find("options"):
		controls.press(KEY_DOWN)
		await process_frame
	controls.press(KEY_ENTER)
	await process_frame
	for step in posmod(Duel.ROUND_TARGETS.find(goal)-scene.book.goal,Duel.ROUND_TARGETS.size()):
		controls.press(KEY_ENTER)
		await process_frame
	controls.press(KEY_DOWN)
	await process_frame
	for step in posmod(mode-1,3):
		controls.press(KEY_ENTER)
		await process_frame
	controls.press(KEY_ESCAPE)
	await process_frame
	controls.press(KEY_ENTER)
	for tick in 70:
		await process_frame


func _play():
	# Match the game viewport. The default square headless view changes the pilot’s aim.
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(1280,720)
	if not _options():
		push_error("Expected --novice, --regular or --veteran, --target=N, --seed=N, --seconds=N, --trace or --check-brake")
		quit(2)
		return
	seed(47)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	duel = scene.session
	player = duel.player
	# Only the seed changes. Observe state and send real input through the root viewport.
	duel.bot_random.seed = random_seed
	controls = Controls.new(root,scene)
	duel.scored.connect(_score)
	duel.restored.connect(_restore)
	duel.grappled.connect(_grappled)
	duel.dashed.connect(_dash)
	if scene.hud.page!=Interface.Page.TITLE or duel.state!=Duel.READY:
		push_error("Expected the opening menu")
		scene.shutdown(2)
		return
	await _menu()
	if (duel.state!=Duel.ACTIVE or duel.difficulty!=mode or duel.target!=goal
			or not duel.aim_help or scene.rigs.size()!=4 or scene.hud.page!=Interface.Page.PLAY):
		push_error("Menu failed to enter the requested assisted %d-KO round with four explorers"%goal)
		scene.shutdown(2)
		return
	var label: String = Interface.DIFFICULTY[mode]
	print("BOUT ",label," seed=",random_seed," order=",TEAMS,
			" controls=Alt+W, Alt+F, LMB swing, mouse aim, RMB track, WASD, Space jump, Shift dash, Q reel")
	home = scene.arena.spawn_points[2]
	# Choose an input at 20 Hz while the production physics runs at 60 Hz.
	for tick in seconds*60:
		if duel.state!=Duel.ACTIVE:
			break
		if not player.dead:
			_check_brake()
			if tick%3==0:
				_decide()
			if trace and tick%30==0:
				_status()
			_sample_brake()
		await process_frame
	# Let a late winning knockout settle and reach the real results page.
	for tick in 120:
		if duel.state!=Duel.SETTLE:
			break
		await process_frame
	_result(label)


func _result(label: String):
	var who: String = TEAMS[duel.winner] if duel.winner>=0 else "timeout"
	print("RESULT ",label," seed=",random_seed," winner=",who," elapsed=%.2f"%duel.elapsed,
			" scores=",duel.scores," falls=",duel.falls," own drops=",misses," taken=",hits,
			" grapples=",swings," dashes=",dashes," tracks=",tracks,
			" reels=",reels," returns=",returns," emergency grips=",rescues,
			" brake frames=",brake_ticks,"/",brake_checks)
	if brake_fault:
		scene.shutdown(2)
		return
	if duel.winner<0:
		scene.shutdown(1)
		return
	if (duel.state!=Duel.WON or scene.hud.page!=Interface.Page.FINISH
			or duel.scores[duel.winner]!=goal or scene.book.matches!=1
			or scene.book.knockouts!=duel.scores[0] or scene.book.wins!=int(duel.winner==0)
			or duel.falls[0]!=hits+misses):
		push_error("Final score, logbook or results page disagreed with the bout")
		scene.shutdown(2)
		return
	if check_brake:
		if brake_ticks==0:
			push_error("The bout never exercised the counterdash brake")
			scene.shutdown(2)
			return
		print("Counterdash brake verified on %d of %d airborne frames"%[brake_ticks,brake_checks])
	scene.shutdown(0 if check_brake or duel.winner==0 else 1)


func _status():
	var others := []
	for i in range(1,4):
		var other := duel.actors[i]
		if _visible(i):
			others.append("%s %s"%[TEAMS[i],other.position.snapped(Vector3.ONE)])
	print("%6.2f %s "%[duel.elapsed,Phase.keys()[phase]],player.position.snapped(Vector3.ONE*.1),
			" v",player.velocity.snapped(Vector3.ONE*.1)," g",player.grounded," h",player.hooked,
			" lock",duel.lock_index," cam",snappedf(scene.camera.rotation.y,.1)," ",others)


func _score(w: int,v: int,at: Vector3):
	if w==0:
		last_hit = duel.elapsed
		sampled_velocity = Vector3.ZERO
	if w==0 or v==0:
		last_contact = duel.elapsed
	if v==0:
		_release_cast()
		misses += int(w<0)
		hits += int(w>0)
		_buttons(false,false)
		_move(Vector3.ZERO)
	if w>=0 or v==0 or trace:
		print("%6.2fs  "%duel.elapsed,TEAMS[w]+" KO " if w>=0 else "drop ",TEAMS[v],
				" ",at.snapped(Vector3.ONE)," ",duel.scores)


func _grappled(_at: Vector3):
	swings += 1
	if phase==Phase.RESCUE:
		rescues += 1


func _dash(index: int):
	if index==0:
		sampled_velocity = Vector3.ZERO
		dashes += 1


func _restore(index: int):
	if index==0:
		sampled_velocity = Vector3.ZERO
		returns += 1
		_enter(Phase.GUARD)


func _sample_brake():
	# Keep sampling past the KO recovery window to catch lingering brakes.
	sampled_velocity = Vector3.ZERO
	if duel.elapsed-last_hit>.47 or player.grounded or player.hooked or grapple:
		return
	sampled_velocity = player.velocity
	sampled_position = player.global_position
	sampled_time = duel.elapsed


func _check_brake():
	if sampled_velocity==Vector3.ZERO or player.grounded or player.hooked:
		return
	var dt := duel.elapsed-sampled_time
	var change := player.velocity-sampled_velocity
	# Discard impacts, jumps and other non-ballistic samples.
	if (player.get_slide_collision_count()>0 or dt<=0.
			or absf(change.y+Duel.Actor.GRAVITY*dt)>.005):
		return
	brake_checks += 1
	# The rendered camera can trail a mouse turn by one step. Compare against
	# ordinary flight with the steering the capsule actually received.
	# Test floor reach at the start of the step, before crossing a lip.
	var wish := player._steer
	var flight := player.flight_velocity(sampled_velocity,wish,dt,false,player.air_braking,
			.0,Vector3.ZERO,.0,sampled_position)
	var extra := (player.velocity-flight)*PLANAR
	if extra.length()>.005:
		brake_ticks += 1
		var direction := (sampled_velocity*PLANAR).normalized()
		if sampled_time-last_hit>.26 or wish.dot(direction)>-.45 or extra.dot(direction)>-.001:
			if not brake_fault:
				push_error("Unexpected counterdash braking at %.2fs"%duel.elapsed)
			brake_fault = true


func _buttons(swing: bool,tracking: bool):
	if grapple!=swing:
		controls.mouse(MOUSE_BUTTON_LEFT,swing)
		grapple = swing
	if lock!=tracking:
		controls.mouse(MOUSE_BUTTON_RIGHT,tracking)
		lock = tracking
		tracks += int(lock)
		last_lock = duel.elapsed


func _move(wish: Vector3,wind := false):
	# Quantize into eight directions in the moving camera frame.
	var direction := Basis(Vector3.UP,-scene.camera.rotation.y)*(wish*PLANAR).normalized()
	var active := [direction.z<-.382,direction.z>.382,direction.x<-.382,direction.x>.382,wind]
	for i in DIRECTIONS.size():
		var key: Key = DIRECTIONS[i]
		if active[i]!=keys.get(key,false):
			controls.key(key,active[i])
			if key==KEY_Q and active[i]:
				reels += 1
			keys[key] = active[i]


func _face(toward: Vector3,pitch: float):
	var yaw := atan2(-toward.x,-toward.z)
	var angle := scene.camera.rotation
	var look := Vector2(wrapf(angle.y-yaw,-PI,PI),angle.x-pitch)
	controls.move(look.limit_length(.29)/.00244)


func _enter(next: Phase):
	phase = next
	transition = duel.elapsed
	age = .0
	if phase==Phase.GUARD:
		home = scene.arena.spawn_points[duel.nearest_pad]
		last_contact = duel.elapsed


func _high_landing() -> Vector3:
	# A low foothold leads up to its own porch. Steering back to the
	# nearest spawn here would bring the pilot down to the same branch.
	var point := scene.arena.spawn_points[duel.nearest_pad]
	if point.y<.0:
		return scene.arena.spawn_points[0 if point.z>.0 else 1]
	return point


func _quick(key: Key):
	_move(Vector3.ZERO)
	_buttons(false,false)
	controls.key(KEY_ALT,true)
	controls.press(key)
	forward_cast = key==KEY_W
	rescue_cast = key==KEY_F


func _release_cast():
	if forward_cast or rescue_cast:
		controls.key(KEY_ALT,false)
	forward_cast = false
	rescue_cast = false


# Steering back to the arena becomes a shimmy or climb on contact.
# Give that move room to work. Jump clear of a blocked or stalled hold.
func _leave_grip() -> bool:
	var grip := player.grip
	if grip.mode!=grip.Mode.LEDGE and grip.mode!=grip.Mode.WALL:
		grip_mark = Vector3.INF
		return false
	if player.position.distance_to(grip_mark)>.4:
		grip_mark = player.position
		grip_since = duel.elapsed
	if not grip.blocked and duel.elapsed-grip_since<.6:
		return false
	_release_cast()
	_buttons(false,false)
	_move(Vector3.ZERO)
	home = _high_landing()
	if trace: print(" --> LEAVE GRIP ",player.position.snapped(Vector3.ONE*.1)," toward ",home)
	controls.press(KEY_SPACE)
	_enter(Phase.APPROACH)
	grip_mark = Vector3.INF
	return true


func _decide():
	age = duel.elapsed-transition
	if _leave_grip():
		return
	if phase==Phase.RESCUE:
		_rescue()
	elif phase==Phase.BACK:
		_setup()
	elif phase==Phase.SETUP:
		_quick(KEY_W)
		_enter(Phase.SWING)
	elif phase==Phase.SWING:
		# Release toward the selected branch on the rise. A counterdash
		# can turn the first passing rival's speed against them.
		if duel.incoming>0 and player.hooked and player.dash_cooldown<=0:
			controls.press(KEY_SHIFT)
			return
		if _intercept():
			return
		if player.hooked and age<2.15:
			var flat := (home-player.position)*PLANAR
			var rising := player.velocity.y>1. and player.position.y>home.y-.32
			if not (age>.76 and rising and flat.length()<8.):
				return
		_release_cast()
		_buttons(false,false)
		_enter(Phase.APPROACH)
	elif phase==Phase.APPROACH:
		var gap := (home-player.position)*PLANAR
		if age>.60 or player.grounded:
			_move(-player.velocity)
			_enter(Phase.GUARD)
			return
		if player.dash_cooldown<=0 and not _intercept():
			_face(gap,-.10)
			# A dash into an empty landing carries the runner off its far side.
			# Ease off as the remaining flight carries us across the lip.
			_move(gap-(player.velocity*PLANAR)*.36)
			if gap.length()>6. and player.velocity.y<-.8 and player.position.y<home.y+1.:
				controls.press(KEY_SHIFT)
		elif gap.length()<2.:
			_move(-player.velocity)
	else:
		_guard()


func _intercept() -> bool:
	if player.dash_cooldown>0. or player.grounded:
		return false
	var target := _target()
	if target<1:
		_buttons(false,false)
		return false
	var rival := duel.actors[target]
	var gap := rival.position-player.position
	var ahead := -scene.camera.basis.z.dot(gap.normalized())
	if ahead<.80 or gap.length()>15. or absf(gap.y)>3.4:
		_buttons(false,false)
		return false
	_buttons(false,true)
	if duel.lock_index!=target or gap.length()>9.8:
		return false
	if absf(gap.y)>.9 and not rival.grounded and (rival.velocity.y-player.velocity.y)*gap.y>0.:
		return false
	_move(Vector3.ZERO)
	_release_cast()
	controls.press(KEY_SHIFT)
	_enter(Phase.APPROACH)
	return true


func _visible(index: int) -> bool:
	# Line of sight alone can include somebody behind the player.
	if not duel.clear_view[index]:
		return false
	var rival := duel.actors[index]
	return scene.camera.is_position_in_frustum(rival.chest())


func _target() -> int:
	var picked := -1
	var best := 21.
	for i in range(1,4):
		if not _visible(i):
			continue
		var other := duel.actors[i]
		var gap := other.position-player.position
		if other.dead or other.protection>.34 or gap.y< -4. or gap.y>7.:
			continue
		var cost := gap.length()-2.45*float(i==opponent)
		if cost<best:
			best = cost
			picked = i
	return picked


func _guard():
	from_branch = false
	if player.grounded:
		home = scene.arena.spawn_points[duel.nearest_pad]
		if duel.low_grip>0. and duel.aim_help:
			from_branch = true
			home = _high_landing()
			_buttons(false,false)
			_move(Vector3.ZERO)
			_enter(Phase.RESCUE)
			return
	# The runner spawns just above the boards. Wait for contact before
	# choosing a route, then use the shielded moment to leave the porch.
	if returns>0 and player.protection>1.:
		if not player.grounded:
			return
		if home.y==.0:
			_enter(Phase.BACK)
			return
	# Counter in the direction of the attack warning, even before a lock.
	var incoming := duel.incoming
	if incoming>0 and duel.threat(incoming)>.0 and player.grounded and player.dash_cooldown<=0.:
		_buttons(false,duel.lock_index==incoming)
		_move(duel.actors[incoming].position-player.position)
		controls.press(KEY_SHIFT)
		return
	var back := (home-player.position)*PLANAR
	var speed := player.velocity*PLANAR
	opponent = _target()
	var heading := -home
	# Being close in plan view is no help after dropping below a branch.
	var missed := back.length()>5.25 or player.position.y<home.y-1.45
	if not player.grounded and missed and player.velocity.y< -1.5:
		# The HUD shows a fresh air jump after a catch. Recover close
		# misses with that jump and keep the grapple for larger gaps.
		var landing := _high_landing()
		var to_lip := landing-player.position
		if (not player.hooked and player.grip.mode==Duel.Climber.SurfaceGrip.Mode.FREE
				and player._air_jump and absf(to_lip.y)<2. and (to_lip*PLANAR).length()<player.run_speed*.6):
			home = landing
			_move(to_lip-speed*.37)
			controls.press(KEY_SPACE)
			if trace: print(" --> AIR JUMP ",to_lip.snapped(Vector3.ONE*.1))
			return
		_begin_rescue()
		return
	if player.grounded and duel.elapsed-last_contact>1.5 and opponent<1:
		_buttons(false,false)
		_enter(Phase.BACK)
		return
	if opponent>0:
		heading = duel.actors[opponent].position-home
	# Leave braking room on a porch. On a narrower bough keep to its crest.
	var room := 2.79 if home.y==.0 else .92
	var target := back-(heading*PLANAR).normalized()*room
	var movement := target-speed*.137 if target.length()>.71 else Vector3.ZERO
	if not player.grounded:
		movement = back-speed*.37
	if opponent<1:
		_buttons(false,false)
		_face(-player.position,.08)
		_move(movement)
		return
	var other := duel.actors[opponent]
	var line := other.position-player.position
	var flat := (line*PLANAR).normalized()
	var facing := -scene.camera.basis.z.dot(flat)
	_face(line,clampf(atan2(line.y,line.length()),-.22,.42))
	var want_lock := (duel.lock_index<1 or duel.lock_index==opponent) and facing>.70
	want_lock = want_lock and line.length()<16 and (lock or duel.elapsed>last_lock+.33)
	_buttons(false,want_lock)
	# Coast into the locked target. Pulling back toward the branch
	# before contact can turn a winning dash into a knockout against us.
	if (duel.lock_index==opponent and player.dash_cooldown>.0 and not player.grounded
			and speed.length()>player.run_speed and speed.dot(line)>.0):
		_move(Vector3.ZERO)
		return
	# Time the rival’s descent. Tap Shift without steering so RMB lock leads the strike.
	var eta := clampf(line.length()/maxf(10.,24.-other.velocity.dot(flat)),0.,.57)
	var height := line.y if other.grounded else line.y+eta*(other.velocity.y-10.5*eta)
	if (duel.lock_index==opponent and player.dash_cooldown<=0 and line.length()<10.2
			and facing>.72 and height> -1.0 and height<2.20 and other.protection<eta
			and line.y<3.6 and (line*PLANAR).length()>1.0 and player.grounded):
		_move(Vector3.ZERO)
		controls.press(KEY_SHIFT)
		if trace:
			print(" --> DASH ",TEAMS[opponent]," line ",line.snapped(Vector3.ONE*.1))
		return
	_move(movement)


func _setup():
	# Return to the fork, or cross toward a rival from the fork.
	var dest := scene.arena.spawn_points[2]
	if dest.distance_to(home)<7.:
		dest = scene.arena.spawn_points[1 if player.position.z>0. else 0]
	_face(dest-player.position,.19)
	if not player.grounded or age>2.3:
		_enter(Phase.GUARD)
		return
	if -scene.camera.basis.z.dot(player.position.direction_to(dest))>.84:
		home = dest
		_quick(KEY_W)
		_enter(Phase.SWING)


func _begin_rescue():
	_buttons(false,false)
	home = _high_landing()
	_enter(Phase.RESCUE)
	_rescue()


func _rescue():
	if from_branch:
		_climb_home()
		return
	if player.grounded or age>2.8:
		_release_cast()
		_buttons(false,false)
		_enter(Phase.GUARD)
		return
	var delta := home-player.position
	if player.hooked:
		_face(delta,.05)
		if player.position.y>home.y+1.17 and player.velocity.y>1.:
			_release_cast()
			_enter(Phase.GUARD)
		return
	if not rescue_cast or duel.quick_miss<=0.:
		_quick(KEY_F)


func _climb_home():
	# Below the boards, use the high reticle. Rise clear of the rim before steering in.
	if age>2.8 or (player.grounded and duel.low_grip<=.0):
		_buttons(false,false)
		_move(Vector3.ZERO)
		_enter(Phase.GUARD)
		return
	if player.grounded:
		if age>=.18 and age<.23:
			controls.press(KEY_C)
		elif age>.38 and duel.grip_ready():
			_buttons(true,false)
			_move(Vector3.ZERO,true)
		elif age>.87:
			# Reposition naturally if no target is clear from both viewpoints.
			controls.press(KEY_SPACE)
			_enter(Phase.GUARD)
		return
	if player.hooked:
		if player.position.y>home.y+.74:
			_buttons(false,false)
			_move(Vector3.ZERO)
			controls.press(KEY_C)
		return
	var flat := (home-player.position)*PLANAR
	var want := flat-(player.velocity*PLANAR)*.31
	_move(want if want.length()>.69 else Vector3.ZERO)
	if (player.velocity.y<-.4 and player.position.y<home.y+.75 and
			flat.length()>5.2 and player.dash_cooldown<=.0):
		_move(flat)
		controls.press(KEY_SHIFT)
