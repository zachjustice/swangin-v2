extends Node3D

const Arena = preload("res://scripts/arena.gd")
const Match = preload("res://scripts/match.gd")
const Runner = preload("res://assets/models/runner.glb")
const Puppet = preload("res://scripts/puppet.gd")
const Effects = preload("res://scripts/effects.gd")
const Hud = preload("res://scripts/hud.gd")
const Sound = preload("res://scripts/audio.gd")

var arena := Arena.new()
var session := Match.new()
var camera := Camera3D.new()
var hud := Hud.new()
var sounds: Sound
var yaw := 0.0
var pitch := -0.094
var follow := Vector3.ZERO
var distance := 4.75
var rigs := []
var last_dead := false
var quitting := false
var headless := DisplayServer.get_name() == "headless"


func _ready():
	get_window().title = "Swangin V2"
	process_physics_priority = 10
	arena.name = "Arena"
	add_child(arena)
	camera.name = "Chase"
	camera.near = 0.06
	camera.far = 420
	camera.fov = 65
	add_child(camera)
	camera.make_current()
	session.name = "Match"
	add_child(session)
	session.setup(arena, camera)
	session.player.rotation.y = PI - 0.24
	for actor in session.actors:
		var rig := Puppet.new()
		actor.add_child(rig)
		rig.setup(actor, Runner)
		rig.greeting = actor == session.player
		rigs.append(rig)
		var fx := Effects.new()
		add_child(fx)
		fx.setup(actor, rig, camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.session = session
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	if not headless:
		get_tree().auto_accept_quit = false
		hud.exit_requested.connect(shutdown)
		hud.canopy_requested.connect(_open_canopy)
		sounds = Sound.new()
		add_child(sounds)
		sounds.actor = session.player
	session.burst.connect(_burst)
	session.notice.connect(_notice)
	follow = session.player.global_position
	_update_view(0.0)
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _burst(at: Vector3, color: Color):
	Effects.confetti(self, at, color)
	var gap: float = at.distance_to(session.player.chest())
	if gap < 2.0:
		hud.impact = 1.0
	if not headless and gap < 26:
		sounds.play("pop", -6.0 - gap * 0.8)


func _notice(words: String):
	if words != "Respawning":
		hud.show_notice(words)
	if not headless and (words.ends_with("KO!") or words == "Sky shift!"):
		sounds.play("bell")


func _input(event):
	if event is InputEventMouseMotion and not get_tree().paused:
		yaw -= event.screen_relative.x * 0.0026
		pitch = clampf(pitch - event.screen_relative.y * 0.0026, -1.36, 1.37)


func _open_canopy():
	if quitting:
		return
	quitting = true
	if sounds:
		get_tree().paused = true
		sounds.stop_all()
		await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _physics_process(dt):
	_update_view(dt)


func _update_view(dt):
	var player = session.player
	var feet: Vector3 = player.global_position
	var speed: float = player.velocity.length()
	var just_spawned: bool = last_dead and not player.dead
	if just_spawned:
		yaw = player.rotation.y
		pitch = -0.094
		follow = feet
		distance = 4.75
	last_dead = player.dead
	follow = follow.lerp(feet, 1.0 - exp(-18.0 * dt))
	follow = feet + (follow - feet).limit_length(0.57)
	follow.y = clampf(follow.y, feet.y - 0.12, feet.y + 0.38)
	camera.rotation = Vector3(pitch, yaw, 0)
	var shoulder := smoothstep(0.0, 0.5, absf(pitch))
	var center := (
		follow
		+ Vector3.UP * (2.23 - 0.5 * shoulder)
		+ camera.global_basis.x * (0.54 + 0.36 * shoulder)
		+ camera.global_basis.y * (0.42 * shoulder)
	)
	var wanted := 4.75 + smoothstep(7, 30, speed) * 1.32
	var back := camera.global_basis.z
	var origin: Vector3 = player.chest()
	var query := PhysicsRayQueryParameters3D.create(origin, center + back * wanted, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		var fraction := clampf(
			(origin.distance_to(hit.position) - 0.22) / origin.distance_to(query.to), 0.0, 1.0
		)
		wanted *= fraction
		center = origin.lerp(center, fraction)
	distance = minf(wanted, lerpf(distance, wanted, 1.0 - exp(-8.0 * dt)))
	camera.global_position = center + back * distance
	camera.fov = lerpf(camera.fov, 65.0 + smoothstep(7, 30, speed) * 11, 1.0 - exp(-6.0 * dt))
	rigs[0].visible = distance > 1.18
	if just_spawned:
		camera.reset_physics_interpolation()


func shutdown(code := 0):
	if quitting:
		return
	quitting = true
	if sounds:
		# Stop the loop so the mixer can release its buffers, even when paused.
		get_tree().paused = true
		sounds.stop_all()
		await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().quit(code)


func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		shutdown()
		return
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_OUT
		and is_node_ready()
		and not headless
		and Engine.get_write_movie_path().is_empty()
		and not OS.get_cmdline_args().has("--script")
	):
		hud.set_paused(true)
