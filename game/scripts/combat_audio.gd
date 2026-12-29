extends Node

const Duel := preload("res://scripts/duel.gd")
const BEAM := preload("res://assets/sound/beam.wav")
const REPORTS := [
	preload("res://assets/sound/rifle1.wav"),
	preload("res://assets/sound/rifle2.wav"),
	preload("res://assets/sound/rifle3.wav")
]
const SAMPLES := {
	"empty": [preload("res://assets/sound/empty.wav"), -13.],
	"magazine_out": [preload("res://assets/sound/magazine_out.wav"), -14.],
	"retrieve": [preload("res://assets/sound/retrieve.wav"), -18.],
	"seat": [preload("res://assets/sound/seat.wav"), -12.],
	"bolt": [preload("res://assets/sound/bolt.wav"), -12.],
	"laser_start": [preload("res://assets/sound/laser_start.wav"), -14.],
	"laser_stop": [preload("res://assets/sound/laser_stop.wav"), -15.],
	"laser_low": [preload("res://assets/sound/laser_low.wav"), -16.],
	"laser_ready": [preload("res://assets/sound/laser_ready.wav"), -17.],
	"light": [preload("res://assets/sound/light.wav"), -13.],
	"heavy": [preload("res://assets/sound/heavy.wav"), -11.],
	"guard": [preload("res://assets/sound/guard.wav"), -10.],
	"flesh": [preload("res://assets/sound/flesh.wav"), -13.],
	"head": [preload("res://assets/sound/head.wav"), -11.],
	"wood": [preload("res://assets/sound/splinter.wav"), -16.],
	"metal": [preload("res://assets/sound/spark.wav"), -14.],
	"scorch": [preload("res://assets/sound/scorch.wav"), -21.]
}
const VOICES := 28
var _round: Duel
var _oneshots: Array[AudioStreamPlayer3D] = []
var _loops: Array[AudioStreamPlayer3D] = []
var _next := 0
var _last_report := -1
var _duck := .0
var _random := RandomNumberGenerator.new()


func _voice() -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	source.panning_strength = .78
	add_child(source)
	return source


func setup(session: Duel):
	_round = session
	_random.seed = 37829
	for i in VOICES:
		_oneshots.append(_voice())
	var sound := BEAM.duplicate() as AudioStreamWAV
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_begin = 0
	sound.loop_end = roundi(sound.mix_rate*sound.get_length())
	for i in session.actors.size():
		var voice := _voice()
		voice.stream = sound
		_loops.append(voice)
	session.grappled.connect(_grapple)


func _grapple(_at: Vector3):
	_duck = .38
	for voice in _oneshots:
		if voice.playing:
			voice.volume_db = maxf(-80.,voice.volume_db-6.)


func _gain(at: Vector3) -> float:
	var gap := at.distance_to(_round.player.chest())
	return -23.*smoothstep(3.,40.,gap)-7.*smoothstep(.0,.16,_duck)


func play(kind: String, at: Vector3):
	var gain := _gain(at)
	var sample: AudioStream
	if kind=="rifle":
		_last_report = (_last_report+_random.randi_range(1,2))%REPORTS.size()
		sample = REPORTS[_last_report]
		gain -= 17.
	elif SAMPLES.has(kind):
		sample = SAMPLES[kind][0]
		gain += SAMPLES[kind][1]
	else:
		return
	var voice := _oneshots[_next]
	_next = (_next+1)%VOICES
	voice.global_position = at
	voice.reset_physics_interpolation()
	voice.stream = sample
	voice.volume_db = gain
	voice.pitch_scale = _random.randf_range(.94,1.055)
	voice.play()


func update(dt: float):
	_duck = maxf(.0,_duck-dt)
	for i in _loops.size():
		var p := _round.actors[i] as Duel.Climber
		var voice := _loops[i]
		if not p.kit.beam or p.dead or _round.state!=Duel.ACTIVE or not p.kit.muzzle.is_finite():
			if voice.playing:
				voice.stop()
			continue
		voice.global_position = p.kit.muzzle
		voice.volume_db = -18.5+_gain(voice.global_position)
		voice.pitch_scale = 1.+.055*(1.-p.kit.charge)
		if not voice.playing:
			voice.reset_physics_interpolation()
			voice.play()


func reset():
	_duck = .0
	for voice in _oneshots:
		voice.stop()
	for voice in _loops:
		voice.stop()


func stop_all():
	reset()
	for voice in get_children():
		voice.stream = null
