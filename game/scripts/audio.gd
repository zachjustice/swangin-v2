extends Node
## Short procedural sounds, cached once at launch. No external samples.
const RATE := 24000
var bank := {}
var actor
var hooked := false
var dead := false
var dash := 0.0
var last_y := 0.0
var wind := AudioStreamPlayer.new()


func _ready():
	var rng := RandomNumberGenerator.new()
	rng.seed = 465
	for spec in [
		["hook", 0.14, 440, 1220, 0.12],
		["snap", 0.09, 730, 235, 0.04],
		["dash", 0.27, 235, 76, 0.75],
		["pop", 0.25, 142, 43, 0.6],
		["jump", 0.19, 267, 560, 0.0],
		["land", 0.12, 121, 40, 0.26],
		["spawn", 0.31, 392, 784, 0.0],
		["bell", 0.54, 988, 1319, 0.0],
		["wind", 2.0, 0, 0, 1.0]
	]:
		var data := PackedByteArray()
		var count := int(RATE * spec[1])
		data.resize(count * 2)
		var phase := 0.0
		var noise := 0.0
		var loop: bool = spec[0] == "wind"
		for i in count:
			var t := float(i) / count
			phase += TAU * lerpf(spec[2], spec[3], smoothstep(0, 0.72, t)) / RATE
			noise = lerpf(noise, rng.randf_range(-1, 1), 0.05 if loop else 0.31)
			var env := minf(t * 38, 1) * pow(1 - t, 1.7)
			if loop:
				env = smoothstep(0, 0.025, minf(t, 1 - t))
			var sample := lerpf(sin(phase) * 0.72 + sin(phase * 2) * 0.18, noise, spec[4])
			data.encode_s16(i * 2, int(sample * env * 26500))
		var sound := AudioStreamWAV.new()
		sound.format = AudioStreamWAV.FORMAT_16_BITS
		sound.mix_rate = RATE
		sound.data = data
		if loop:
			sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
			sound.loop_end = count
		bank[spec[0]] = sound
	add_child(wind)
	wind.stream = bank.wind
	wind.volume_db = -80


func play(key: String, level := -13.0):
	var voice := AudioStreamPlayer.new()
	voice.stream = bank[key]
	voice.volume_db = level
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _physics_process(_dt):
	if not actor:
		return
	if actor.hooked != hooked:
		play("hook" if actor.hooked else "snap")
	if dead and not actor.dead:
		play("spawn")
	if actor.dash_cooldown > dash:
		play("dash", -8)
	elif actor.grounded and last_y < -4:
		play("land")
	elif actor.velocity.y > 9 and last_y <= 0 and not actor.dead:
		play("jump")
	if actor.velocity.length() > 6.0 and not wind.playing:
		wind.play()
	elif actor.velocity.length() < 5.0 and wind.playing:
		wind.stop()
	wind.volume_db = linear_to_db(maxf(0.0001, smoothstep(6, 32, actor.velocity.length()) * 0.46))
	hooked = actor.hooked
	dead = actor.dead
	dash = actor.dash_cooldown
	last_y = actor.velocity.y


func stop_all():
	for voice in get_children():
		voice.stop()
		voice.stream = null
