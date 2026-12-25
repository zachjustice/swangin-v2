extends SceneTree

## Run after import with a display attached.
## godot --path game --script ../tests/arena_review.gd --no-focus --resolution 1280x720

const OUTPUT := "res://../build/review/arena"
const MODELS := [
	# file, vertical framing in meters, center height
	["launch", 19.0, -2.35],
	["anchor", 10.0, 0.0],
	["balloon", 11.5, -0.4],
]
const ANGLES := [
	Vector3(0, .22, 1),
	Vector3(0, .30, -1),
	Vector3(1, -.62, 0),
	Vector3(.5, 1, .77),
]
const CAMERAS := [
	[Vector3(0, 3.2, 23), Vector3(0, 5, 0)],
	[Vector3(12, 23, 32), Vector3(0, 3, 0)],
	[Vector3(10, 16, 1), Vector3.ZERO],
	[Vector3(0, 5, 8), Vector3(0, 5, 0)],
	[Vector3(0, -8, 10), Vector3(0, 5, 0)],
	[Vector3(-18, 2, 4), Vector3(0, 5, 0)],
]

var _failed := false


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Arena review needs a rendering display")
		quit(1)
		return
	var folder := ProjectSettings.globalize_path(OUTPUT)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Cannot create " + folder)
		quit(1)
		return
	root.msaa_3d = Viewport.MSAA_4X
	await _models()
	await _course()
	quit(1 if _failed else 0)


func _models() -> void:
	var rig := Node3D.new()
	root.add_child(rig)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9dd4ea")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0e1ff")
	env.ambient_light_energy = .65
	var cam := Camera3D.new()
	rig.add_child(cam)
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var key := DirectionalLight3D.new()
	rig.add_child(key)
	key.rotation_degrees = Vector3(-41, -34, 0)
	key.light_energy = 1.05
	key.shadow_enabled = true
	var back := DirectionalLight3D.new()
	rig.add_child(back)
	back.rotation_degrees = Vector3(-25, 155, 0)
	back.light_color = Color("ffd5a9")
	back.light_energy = .38
	for spec in MODELS:
		var prop := load("res://assets/models/%s.glb" % spec[0]).instantiate() as Node3D
		rig.add_child(prop)
		var sheet := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
		var center := Vector3.UP * float(spec[2])
		cam.size = spec[1]
		for i in ANGLES.size():
			cam.position = center + ANGLES[i] * 30.0
			cam.look_at(center)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			var size := shot.get_size()
			var side := mini(size.x, size.y)
			var crop := shot.get_region(
				Rect2i((size - Vector2i.ONE * side) / 2, Vector2i.ONE * side)
			)
			crop.convert(Image.FORMAT_RGBA8)
			crop.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(crop, Rect2i(0, 0, 512, 512), Vector2i(i % 2, i >> 1) * 512)
		_save(sheet, spec[0])
		prop.free()
	rig.free()


func _course() -> void:
	var rig := preload("res://scripts/arena.gd").new()
	root.add_child(rig)
	var cam := Camera3D.new()
	rig.add_child(cam)
	cam.fov = 70
	for i in CAMERAS.size() + rig.PALETTES.size() - 1:
		var view: Array = CAMERAS[i if i < CAMERAS.size() else 0]
		cam.position = view[0]
		cam.look_at(view[1])
		if i >= CAMERAS.size():
			rig.cycle_sky()
			await rig._transition.finished
		await process_frame
		await RenderingServer.frame_post_draw
		_save(root.get_texture().get_image(), "scene%d" % i)
	rig.free()


func _save(shot: Image, filename: String) -> void:
	var path := ProjectSettings.globalize_path(OUTPUT.path_join(filename + ".png"))
	if shot.save_png(path) != OK:
		push_error("Failed to save " + path)
		_failed = true
