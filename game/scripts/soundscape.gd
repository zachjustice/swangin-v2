extends Node

const Duel := preload("res://scripts/duel.gd")
const Climber := preload("res://scripts/climber.gd")
const Explorer := preload("res://scripts/explorer.gd")
const Tether := preload("res://scripts/tether.gd")
const Jump := Climber.Jump
const Mode := Climber.SurfaceGrip.Mode

const BOOTS := [
	preload("res://assets/sound/boot1.wav"), preload("res://assets/sound/boot2.wav"),
	preload("res://assets/sound/boot3.wav"), preload("res://assets/sound/boot4.wav")
]
const LAND := preload("res://assets/sound/land.wav")
const KICK := preload("res://assets/sound/kick.wav")
const BREATH := preload("res://assets/sound/breath.wav")
const CAST := preload("res://assets/sound/cast.wav")
const BARK := preload("res://assets/sound/bark.wav")
const STRAIN := preload("res://assets/sound/strain.wav")
const RELEASE := preload("res://assets/sound/release.wav")
const DRAW := preload("res://assets/sound/draw.wav")
const FLYBY := preload("res://assets/sound/flyby.wav")
const RUSH := preload("res://assets/sound/rush.wav")
const BUMP := preload("res://assets/sound/bump.wav")
const BLOW := preload("res://assets/sound/blow.ogg")
const PLANTED := preload("res://assets/sound/planted.ogg")
const SWEEP := preload("res://assets/sound/sweep.ogg")
const SHOULDER := preload("res://assets/sound/shoulder.ogg")
const COUNTER := preload("res://assets/sound/counter.ogg")
const BADGE := preload("res://assets/sound/badge.ogg")
const RESOLVE := preload("res://assets/sound/resolve.ogg")
const FALL := preload("res://assets/sound/fall.ogg")
const ARRIVE := preload("res://assets/sound/arrive.ogg")
const TRANSIT := preload("res://assets/sound/transit.ogg")
const LEATHER := preload("res://assets/sound/leather.wav")
const CLASP := preload("res://assets/sound/clasp.wav")
const THRUSH := preload("res://assets/sound/thrush.ogg")
const FINCH := preload("res://assets/sound/finch.ogg")
const OWL := preload("res://assets/sound/owl.ogg")
const VICTORY := preload("res://assets/sound/summit.ogg")
const DEFEAT := preload("res://assets/sound/return.ogg")

var _round: Duel
var _runner: Climber
var _rig: Explorer
var _camera: Camera3D
var _rng := RandomNumberGenerator.new()
var _near: Array[AudioStreamPlayer] = []
var _field: Array[AudioStreamPlayer3D] = []
var _next_near := 0
var _next_field := 0
var _ridge: AudioStreamPlayer
var _hunt: AudioStreamPlayer
var _coda: AudioStreamPlayer
var _cadence: AudioStreamPlayer
var _valley: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _insects: AudioStreamPlayer
var _spool: AudioStreamPlayer
var _music := true
var _stopped := false
var _last_state := -1
var _elapsed := 0.
var _stage_age := 0.
var _phase := 0
var _next_song := 2.3
var _hover := 0.
var _dip := 0.
var _was_hooked := false
var _was_down := false
var _last_length := 0.
var _vertical := 0.
var _last_leg := 0
var _last_grip := Mode.FREE
var _last_hand := 0
var _contact_speed := .0
var _contact_floor := false
var _last_boot := -1
var _foot_wait := 0.
var _strain_wait := 0.
var _reeling := 0.
var _effort_wait := 0.
var _impact_wait := 0.
var _last_hit: AudioStream


func setup(session: Duel, camera: Camera3D) -> void:
	_round = session
	_camera = camera
	_runner = session.player as Climber
	for part in _runner.get_children():
		if part is Explorer:
			_rig = part
			break
	process_mode = PROCESS_MODE_ALWAYS
	process_physics_priority = 22
	_rng.seed = 136024
	_ridge = _bed(preload("res://assets/sound/ridge.ogg"))
	_hunt = _bed(preload("res://assets/sound/hunt.ogg"))
	_valley = _bed(preload("res://assets/sound/valley.ogg"))
	_wind = _bed(preload("res://assets/sound/slipstream.ogg"))
	_insects = _bed(preload("res://assets/sound/insects.ogg"))
	_spool = _bed(preload("res://assets/sound/winch.ogg"))
	_coda = AudioStreamPlayer.new()
	add_child(_coda)
	_cadence = AudioStreamPlayer.new()
	_cadence.stream = RESOLVE
	add_child(_cadence)
	for i in 10:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_near.append(voice)
		var spatial := AudioStreamPlayer3D.new()
		spatial.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		spatial.panning_strength = .77
		add_child(spatial)
		_field.append(spatial)
	session.grappled.connect(_cast)
	session.dashed.connect(_dash)
	session.scored.connect(_score)
	session.restored.connect(_spawn)
	session.shifted.connect(_shift)
	session.warning.connect(_warn)
	session.approaching.connect(_approach)
	session.bounced.connect(_bump)
	session.finished.connect(_finish)
	session.coin_collected.connect(_local.bind(BADGE,-14.,1.65))
	_runner.launched.connect(_launch)
	_runner.struck.connect(_contact)


func _bed(stream: AudioStreamOggVorbis) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	stream.loop = true
	voice.stream = stream
	voice.volume_db = -80.
	add_child(voice)
	return voice


func set_music(enabled: bool) -> void:
	_music = enabled


func rollover() -> void:
	if _hover <= 0.:
		_local(LEATHER, -19., _rng.randf_range(.85, 1.04))
		_hover = .062


func confirmed() -> void:
	_local(CLASP, -18., _rng.randf_range(.95, 1.03))


func stop_all() -> void:
	_stopped = true
	set_physics_process(false)
	for voice in get_children():
		voice.stop()
		voice.stream = null


func _local(sample: AudioStream, db: float, pitch := 1.) -> void:
	if _stopped:
		return
	var voice := _near[_next_near]
	_next_near = (_next_near + 1) % _near.size()
	voice.stream = sample
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()


func _world(sample: AudioStream, at: Vector3, db: float, pitch := 1.) -> void:
	if _stopped:
		return
	var voice := _field[_next_field]
	_next_field = (_next_field + 1) % _field.size()
	voice.global_position = at
	voice.reset_physics_interpolation()
	voice.stream = sample
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()


func _distant(sample: AudioStream, at: Vector3, db: float) -> void:
	var gap := _runner.chest().distance_to(at)
	if gap < 29.:
		_world(sample, at, db - 18.*smoothstep(4., 29., gap), _rng.randf_range(.89, 1.08))


func _cast(_at: Vector3) -> void:
	_local(CAST, -10.5, _rng.randf_range(.93, 1.055))
	_last_length = _runner.rope_length
	_strain_wait = .27


func _shift() -> void:
	_phase = (_phase + 1) % 4
	_local(TRANSIT, -9.5)
	_dip = .75


func _dash(index: int) -> void:
	if index == 0:
		_local(KICK if _runner.grounded else LEATHER, -14., _rng.randf_range(.73, .82))
		_local(RUSH, -9.5, _rng.randf_range(.91, 1.043))
		_dip = .29
	else:
		_distant(RUSH, _round.actors[index].chest(), -12.5)


func _warn(index: int) -> void:
	_world(DRAW, _round.actors[index].chest(), -9.5, _rng.randf_range(.94, 1.05))
	_dip = .37


func _approach(index: int) -> void:
	var rival := _round.actors[index]
	var bearing := (rival.chest()-_runner.chest()).normalized()
	var closing := (_runner.velocity-rival.velocity).dot(bearing)
	var pitch := lerpf(.92,1.1,smoothstep(5.,28.,closing))
	_world(FLYBY, _camera.global_position+bearing*12., -14., pitch)
	_dip = maxf(_dip,.31)


func _bump(at: Vector3) -> void:
	_distant(BUMP, at, -10.)


func _point(victim: int, overlap: float) -> void:
	var finish := _round.target > 0 and _round.scores[0] >= _round.target
	var hit := PLANTED if _round.actors[victim].grounded else SHOULDER
	if _runner.hooked:
		hit = SWEEP
	if hit == _last_hit:
		hit = COUNTER
	if finish:
		hit = BLOW
	_last_hit = hit
	_local(hit, (-7. if finish else -8.) + overlap, _rng.randf_range(.91, 1.06))
	var streak := _round.chains[0]
	if finish and _music:
		_cadence.volume_db = -13. + overlap
		_cadence.play()
	elif finish:
		_local(BADGE, -15. + overlap)
	elif streak == 1 or streak % 3 == 0:
		_local(BADGE, -17. + overlap, .75 if streak == 1 else 1.125)


func _score(winner: int, victim: int, at: Vector3) -> void:
	if _stopped:
		return
	var overlap := -8. if _impact_wait > 0. else 0.
	if victim == 0:
		if winner != -1:
			_local(BLOW, -8. + overlap, .88)
		_local(FALL, -9. if winner == -1 else -13.)
		_impact_wait = .2
		_dip = 1.
	elif winner == 0:
		_point(victim, overlap)
		_impact_wait = .2
		_dip = .56
	elif winner != -1:
		_distant(BLOW, at, -13. + overlap)


func _spawn(index: int) -> void:
	if index == 0:
		_local(ARRIVE, -11.)
		_foot_wait = .22
	else:
		_distant(ARRIVE, _round.actors[index].position, -19.)


func _finish() -> void:
	if _stopped or not _music:
		return
	_coda.stream = VICTORY if _round.winner == 0 else DEFEAT
	_coda.volume_db = -11.
	_coda.play()


func _step(index: int, speed: float) -> void:
	var boot := 2*_rng.randi_range(0, 1) + index
	if boot == _last_boot:
		boot = (boot+2) % 4
	_last_boot = boot
	var weight := smoothstep(.8, 11., speed)
	_local(BOOTS[boot], -22. + 6.*weight + 2.*index, _rng.randf_range(.92, 1.074))
	_foot_wait = .125


func _launch(kind: int):
	if kind == Jump.AIR:
		_local(CLASP, -17., _rng.randf_range(1.22, 1.31))
		_local(RUSH, -15., _rng.randf_range(1.52, 1.66))
	elif _round.dash_direction == Vector3.ZERO or not _runner.grounded:
		_local(KICK, -18. if kind == Jump.ROPE else -14., _rng.randf_range(.86, 1.04))
	if _effort_wait <= 0.:
		_local(BREATH, -19., _rng.randf_range(1.02, 1.14))
		_effort_wait = 2.1


func _contact(_at: Vector3, normal: Vector3, speed: float):
	_contact_floor = normal.y >= cos(_runner.floor_max_angle)
	_contact_speed = speed


func _thump(speed: float, floor_hit: bool):
	var weight := smoothstep(3., 21., speed)
	var db := -14. + 7.*weight - (6. if _impact_wait > 0. else 0.)
	if floor_hit:
		_local(LAND, db, _rng.randf_range(.94, 1.04) - .09*weight)
	else:
		_local(BARK, db - 1., _rng.randf_range(.74, .85) - .13*weight)
		if weight > .18:
			_local(BUMP, db - 4., _rng.randf_range(.82, .94))
	if weight > .47 and _effort_wait <= 0.:
		_local(BREATH, -17., _rng.randf_range(.92, 1.08))
		_effort_wait = 2.6
	_foot_wait = .146


func _climb(mode: int, speed: float):
	if mode == Mode.MANTLE:
		if _last_grip != mode:
			_local(KICK, -19., _rng.randf_range(.89, 1.02))
		return
	var hand := int(2.*_rig.climb_phase()) if _rig else 0
	if _last_grip == Mode.FREE and _contact_speed == .0:
		_local(LEATHER, -15., .82)
	elif _last_hand != hand and speed > .6 and _foot_wait <= .0:
		var level := -26. + 5.*smoothstep(.6, 6., speed)
		_local(LEATHER, level, _rng.randf_range(.79, .98) + .11*hand)
		if mode == Mode.WALL and hand == 0:
			_local(BOOTS[_rng.randi_range(0, 3)], level - 2., _rng.randf_range(.89, 1.07))
		_foot_wait = .105
	_last_hand = hand


func _boots(dt: float) -> void:
	_foot_wait -= dt
	_effort_wait = maxf(0., _effort_wait - dt)
	var leg := int(_rig.foot_phase() * 2.) if _rig else 0
	var speed := _runner.velocity.length()
	var mode := _runner.grip.mode
	if _contact_speed > .0:
		_thump(_contact_speed, _contact_floor)
	elif _runner.grounded:
		if not _was_down and _vertical < -3.:
			_thump(-_vertical, true)
		elif leg != _last_leg and speed > 1.5 and _foot_wait <= 0.:
			_step(leg, speed)
	elif _was_down and _runner.hooked and _runner.velocity.y > 7.:
		_local(KICK, -20., _rng.randf_range(.86, 1.04))
	if mode != Mode.FREE:
		_climb(mode, speed)
	_last_grip = mode
	_was_down = _runner.grounded
	_vertical = _runner.velocity.y
	_last_leg = leg


func _cable(dt: float) -> void:
	_strain_wait -= dt
	if _runner.hooked:
		var travel := _runner.hang_time
		if travel >= Tether.SHOT and travel - dt < Tether.SHOT:
			_world(BARK, _runner.swing_pivot, -9., _rng.randf_range(.91, 1.08))
		var rate := absf(_last_length - _runner.rope_length) / dt
		if rate > .4:
			_reeling = clampf(rate / 12., .24, 1.)
		var line := _runner.swing_pivot - _runner.chest()
		var taut := line.length() >= _runner.rope_length - .092
		if taut and _strain_wait <= 0. and _runner.velocity.length_squared() > 115.:
			var axis := line.normalized()
			var load := _runner.velocity.slide(axis).length_squared() / maxf(1., line.length())
			load = smoothstep(16., 46., load + Climber.GRAVITY*axis.y)
			if load > .15:
				_local(STRAIN, -22. + 6.*load, _rng.randf_range(.74, .84) + .25*load)
				_strain_wait = _rng.randf_range(.91, 1.19)
		_last_length = _runner.rope_length
	elif _was_hooked:
		_local(RELEASE, -12. if _runner.good_release else -14., _rng.randf_range(.9, 1.06))
		_reeling = 0.
	_was_hooked = _runner.hooked


func _birds(dt: float) -> void:
	_next_song -= dt
	if _next_song > 0.:
		return
	_next_song = _rng.randf_range(7., 17.)
	var night := _phase == 2
	var sample := OWL if night else (THRUSH if _rng.randf() < .55 else FINCH)
	var side := -1. if _rng.randf() < .5 else 1.
	var tree := _camera.global_position + _camera.global_basis * Vector3(13.*side, 8., -16.)
	_world(sample, tree, -24. if night else -27., _rng.randf_range(.88, 1.06))


func _stage() -> void:
	_last_state = _round.state
	_stage_age = 0.
	_was_hooked = false
	_was_down = false
	_last_grip = Mode.FREE
	_vertical = 0.
	_reeling = 0.
	_effort_wait = 0.
	_foot_wait = .21
	if _last_state in [Duel.READY, Duel.ACTIVE]:
		_phase = 0
		_dip = 0.
		_last_hit = null
		_impact_wait = 0.
		if _last_state == Duel.ACTIVE:
			_local(ARRIVE, -14., .96)


func _fade(voice: AudioStreamPlayer, goal: float, rate: float, dt: float) -> void:
	if not voice.playing:
		if goal <= 0.:
			return
		voice.volume_db = -80.
		voice.play()
	var level := lerpf(db_to_linear(voice.volume_db), goal, 1. - exp(-rate*dt))
	voice.volume_db = linear_to_db(maxf(.0001, level))
	if level < .0004 and goal <= 0.:
		voice.stop()


func _physics_process(dt: float) -> void:
	if not _round or _stopped:
		return
	var paused := get_tree().paused
	var active := _round.state == Duel.ACTIVE
	var title := _round.state == Duel.READY
	var result := _round.state == Duel.WON
	_hover -= dt
	if _last_state != _round.state or _elapsed > _round.elapsed:
		_stage()
	_elapsed = _round.elapsed
	if not paused:
		_stage_age += dt
		_dip = maxf(0., _dip - dt)
		_impact_wait -= dt
		_reeling = maxf(0., _reeling - dt*8.)
		if active and not _runner.dead:
			_boots(dt)
			_cable(dt)
		else:
			_was_hooked = false
			_was_down = false
			_last_grip = Mode.FREE
			_vertical = 0.
			_reeling = 0.
		_contact_speed = .0
		_birds(dt)

	var moving := active and not paused and not _runner.dead
	var speed := _runner.velocity.length() if moving else 0.
	var air := smoothstep(4., 31., speed)
	_wind.pitch_scale = .78 + .38*air
	_spool.pitch_scale = .76 + .36*_reeling
	_fade(_wind, .245*air, 11., dt)
	_fade(_spool, .050*_reeling if moving else 0., 22., dt)
	_fade(_valley, .074 if paused else (.169 if title else .119), 2.6, dt)
	_fade(_insects, .035 if _phase == 2 and not paused else 0., 1.8, dt)

	var reprise := result and _stage_age > 6.
	var arena := active and _music
	var dip := 1. - .33*smoothstep(0., .27, _dip)
	var action := (.066 if paused else .211*dip) if arena else 0.
	var theme := (.26 if title else .19) if _music and (title or reprise) else 0.
	_fade(_hunt, action, 7. if _music else 35., dt)
	_fade(_ridge, theme, 3.7 if theme > 0. else (8. if _music else 35.), dt)
	if _coda.playing and (not result or not _music):
		_fade(_coda, 0., 29., dt)
	if _cadence.playing and (active or title or not _music):
		_fade(_cadence, 0., 29., dt)
