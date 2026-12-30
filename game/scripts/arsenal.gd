extends RefCounted

enum Weapon { RIFLE, LASER, SWORD }
enum Phase { IDLE, READY, WINDUP, ACTIVE, RECOVERY }
const CAPACITY := 30
const SWITCH_TIME := .4
const INTERVAL := .1
const RELOAD_TIMES := [.32,.82,1.34,1.83]
const RELOAD_CUES := ["magazine_out","retrieve","seat","bolt"]
const EPS := .000001
const RESPAWN := 3.
const SHIELD := 2.
const REACH := 2.5
const HIT_TIME := .28
const LIFT_TIME := .35
const WINDUP_TIME := .12
const EDGE: Array[Vector3] = [Vector3(0,-.026,-.1),Vector3(0,-.048,-.285),
		Vector3(0,-.062,-.896),Vector3(0,-.047,-1.22),Vector3(0,-.019,-1.32),
		Vector3(0,.026,-1.41),Vector3(0,.079,-1.47),Vector3(0,.17,-1.53)]
var enabled := false
var hp := 100.
var weapon := Weapon.RIFLE
var previous := Weapon.LASER
var pending := Weapon.RIFLE
var switch_left := .0
var loaded := CAPACITY
var reserve := 90
var reload_left := .0
var reload_duration := .0
var reloads := 0
var charge := 1.
var locked := false
var aiming := false
var firing := false
var beam := false
var beam_time := .0
var active_from := .0
var last_eye := Vector3.INF
var last_ray := Vector3.INF
var last_muzzle := Vector3.INF
var recoil := Vector2.ZERO
var shot_age := 10.
var aim_dir := Vector3.FORWARD
var contact := false
var barrel_blocked := false
var ejection := Vector3.ZERO
var muzzle := Vector3.INF
var impact := Vector3.INF
var obstructed := false
var guarding := false
var guard_from := .0
var sword_phase := Phase.IDLE
var phase_time := .0
var heavy := false
var cut_sign := 1.
var check_left := .0
var blade := PackedVector3Array()
var struck := {}
var stopped := false
var hit_left := .0
var hit_zone := ""
var hit_kind := ""
var hit_dir := Vector3.ZERO
var hit_at := Vector3.INF
var hit_side := 1.
var hit_power := .0
var confirmed_left := .0
var headshot := false
var cues: Array[String] = []
var fired := false
var attacking := false
var sweep_start := INF
var sweep_end := .0
var rounds := 0
var _held := false
var _press := false
var _load := false
var _idle := 1.
var _cooldown := .0
var _new_trigger := false
var _next_cut := 1.
var _dry := false


func trigger(down: bool):
	if down and not _held:
		_press = true
		if not locked:
			_new_trigger = false
		cancel_reload()
	_held = down
	if not down:
		_dry = false


func aim(down: bool):
	aiming = down
	if not down:
		guarding = false


func wants_fire() -> bool:
	return _held or _press


func faces_cut(incoming: Vector3) -> bool:
	return guarding and aim_dir.slide(Vector3.UP).normalized().dot(-incoming.slide(Vector3.UP).normalized())>=.5


func reload():
	if weapon==Weapon.RIFLE and switch_left<=.0 and not wants_fire():
		_load = true


func cancel_reload():
	_load = false
	reload_left = .0


func select(index: int):
	if index<0 or index>Weapon.SWORD or index==pending:
		return
	_cancel()
	pending = index
	switch_left = SWITCH_TIME
	recoil = Vector2.ZERO


func cycle(direction: int):
	select(posmod(pending+direction,3))


func release_inputs():
	aim(false)
	trigger(false)
	_press = false
	_load = false


func _stop_beam():
	if beam:
		cues.append("laser_stop")
	beam = false
	firing = false


func _cancel():
	cancel_reload()
	_stop_beam()
	fired = false
	attacking = false
	beam_time = .0
	contact = false
	barrel_blocked = false
	impact = Vector3.INF
	_press = false
	guarding = false
	sword_phase = Phase.IDLE
	phase_time = .0
	check_left = .0
	obstructed = false
	sweep_start = INF
	stopped = false
	struck.clear()


func stop():
	release_inputs()
	_cancel()
	switch_left = .0
	pending = weapon
	recoil = Vector2.ZERO


func reload_contact(sound: String):
	if sound!="":
		cues.append(sound)
		return
	reload_left = .0
	reloads += 1
	var transfer := mini(CAPACITY-loaded,reserve)
	loaded += transfer
	reserve -= transfer


func _schedule_reload(queue: Callable, at: float, sound: String):
	if queue.is_valid():
		queue.call(active_from+at,sound)
	else:
		reload_contact(sound)


func _feed(dt: float, supported: bool, queue: Callable):
	if not supported or wants_fire():
		cancel_reload()
	if _load and reload_left<=.0 and loaded<CAPACITY and reserve>0:
		reload_duration = 1.8 if loaded>0 else 2.3
		reload_left = reload_duration
	_load = false
	if reload_left<=.0:
		return
	var age := reload_duration-reload_left
	for i in (4 if loaded==0 else 3):
		var moment: float = RELOAD_TIMES[i]
		if age+EPS<moment and age+dt+EPS>=moment:
			_schedule_reload(queue,moment-age,RELOAD_CUES[i])
	if reload_left<=dt+EPS:
		_schedule_reload(queue,reload_left,"")
		return
	reload_left -= dt


func _rifle():
	if not wants_fire():
		return
	if loaded==0:
		if not _dry:
			cues.append("empty")
			_dry = true
		return
	firing = true
	if _cooldown>EPS:
		return
	_cooldown += INTERVAL
	loaded -= 1
	rounds += 1
	shot_age = .0
	fired = true
	attacking = true
	cues.append("rifle")
	var scale := .72 if aiming else 1.
	recoil.x = (.0022 if rounds%2 else -.0018)*scale
	recoil.y = minf(.097,recoil.y+.0053*scale)


func spread() -> Vector2:
	var radius := (.0018 if aiming else .0065)*sqrt(fmod(rounds*.618034,1.))
	return Vector2.from_angle(rounds*2.39996)*radius


func _cell(dt: float):
	if dt>EPS and weapon==Weapon.LASER and switch_left<=.0 and wants_fire() and not locked and not _new_trigger:
		if not beam:
			cues.append("laser_start")
			attacking = true
		beam = true
		firing = true
		beam_time = minf(dt,4.*charge)
		var old := charge
		charge -= beam_time*.25
		_idle = dt-beam_time
		if old>.2+EPS and charge<=.2+EPS:
			cues.append("laser_low")
		if charge<=EPS:
			charge = .0
			locked = true
			_new_trigger = true
			_stop_beam()
		return
	_stop_beam()
	var recovery := clampf(_idle+dt-1.,.0,dt)
	_idle = minf(1.,_idle+dt)
	if charge>=1.:
		return
	charge += recovery*.25
	if charge>=1.-EPS:
		charge = 1.
		locked = false
		cues.append("laser_ready")


func swing_time() -> float:
	return .2 if heavy else .14


func recovery_time() -> float:
	return .45 if heavy else .24


func _blade(dt: float):
	if sword_phase==Phase.IDLE and _press:
		sword_phase = Phase.READY
		phase_time = .0
		heavy = false
		attacking = true
		cut_sign = _next_cut
		struck.clear()
		stopped = false
	if sword_phase==Phase.READY and not _held:
		sword_phase = Phase.WINDUP
		phase_time = .0
		_next_cut *= -1.
	var left := dt
	while left>EPS and sword_phase!=Phase.IDLE:
		var duration: float = [.0,LIFT_TIME,WINDUP_TIME,swing_time(),recovery_time()][sword_phase]
		var advance := minf(duration-phase_time,left)
		if sword_phase==Phase.ACTIVE:
			sweep_start = (dt-left)/dt
			sweep_end = (dt-left+advance)/dt
		phase_time += advance
		left -= advance
		if phase_time+EPS<duration:
			break
		phase_time = .0
		match sword_phase:
			Phase.READY,Phase.WINDUP:
				heavy = sword_phase==Phase.READY
				sword_phase = Phase.ACTIVE
				cues.append("heavy" if heavy else "light")
			Phase.ACTIVE:
				sword_phase = Phase.RECOVERY
			Phase.RECOVERY:
				sword_phase = Phase.IDLE
	guarding = sword_phase==Phase.IDLE and aiming
	if guarding:
		guard_from = active_from+dt-left


func advance(dt: float, supported: bool, queue_reload := Callable()):
	fired = false
	firing = false
	attacking = false
	sweep_start = INF
	beam_time = .0
	shot_age += dt
	_cooldown = _cooldown-dt if _cooldown>EPS else .0
	hit_left = maxf(.0,hit_left-dt)
	check_left = maxf(.0,check_left-dt)
	confirmed_left = maxf(.0,confirmed_left-dt)
	if not wants_fire() or loaded==0:
		recoil = recoil.lerp(Vector2.ZERO,1.-exp(-dt*12.))
		if recoil.length_squared()<.00000001:
			recoil = Vector2.ZERO
	active_from = minf(switch_left,dt)
	if switch_left>.0:
		_cell(active_from)
		switch_left -= dt
		if switch_left<=EPS:
			switch_left = .0
			if pending!=weapon:
				previous = weapon
				weapon = pending
	var available := dt-active_from
	if available>EPS:
		_cell(available)
	if switch_left==.0 and available>EPS:
		if weapon==Weapon.RIFLE:
			_feed(available,supported,queue_reload)
			_rifle()
		elif weapon==Weapon.SWORD:
			_blade(available)
			if sweep_start<INF and active_from>.0:
				sweep_start = (active_from+available*sweep_start)/dt
				sweep_end = (active_from+available*sweep_end)/dt
	_press = false
