extends Node
## Scale only the 3D buffer so the HUD stays sharp.

enum Profile { AUTOMATIC, PERFORMANCE, NATIVE }
const LABELS := ["Auto", "Performance", "Native"]
const FULL_HD := 1920 * 1080
const RETINA_PIXELS := 1560000.
const FAST_PIXELS := 1090000.
var profile := Profile.AUTOMATIC
var _resize := .0
var _window: Window


func setup(interactive: bool, fullscreen: bool):
	if DisplayServer.get_name()=="headless" or "--raw-render" in OS.get_cmdline_user_args():
		return
	_window = get_window()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The default 720p window occupies only a quarter of a Retina panel.
	var args := OS.get_cmdline_args()
	if interactive and not fullscreen and not args.has("--resolution") and not args.has("--fullscreen"):
		var usable := DisplayServer.screen_get_usable_rect(_window.current_screen)
		if usable.size.x>=2260 and usable.size.y>=1280:
			_window.size = Vector2i(1920,1080)
			_window.position = usable.position+(usable.size-_window.size)/2
	_window.min_size = Vector2i(800,450)
	_window.size_changed.connect(_on_resize)
	set_process(false)


func _on_resize():
	# Debounce window drags to avoid reallocating multisampled buffers on every step.
	_resize = .135
	set_process(true)


func _process(dt: float):
	_resize -= dt
	if _resize<=.0:
		apply(profile)


static func buffer(pixels: int, mode: Profile) -> Vector2:
	var scale := 1.
	var aa := Viewport.MSAA_4X
	if mode == Profile.PERFORMANCE:
		scale = sqrt(FAST_PIXELS/maxi(1,pixels))
		aa = Viewport.MSAA_2X
	elif mode == Profile.AUTOMATIC:
		if pixels>FULL_HD:
			scale = sqrt(RETINA_PIXELS/pixels)
		if pixels>1180000:
			aa = Viewport.MSAA_2X
	return Vector2(clampf(scale,.25,1.),aa)


func apply(mode: Profile):
	profile = mode
	if not _window:
		return
	set_process(false)
	var result := buffer(_window.size.x*_window.size.y,profile)
	var upscaler := Viewport.SCALING_3D_MODE_FSR if result.x<.999 else Viewport.SCALING_3D_MODE_BILINEAR
	_window.fsr_sharpness = 1.55
	_window.msaa_3d = int(result.y)
	_window.scaling_3d_mode = upscaler
	_window.scaling_3d_scale = result.x
