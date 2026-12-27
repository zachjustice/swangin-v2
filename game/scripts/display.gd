extends Node
## Scale and filter the 3D scene before Godot draws the full-resolution HUD.

enum Profile { AUTOMATIC, PERFORMANCE, NATIVE }
const MotionBlur := preload("res://scripts/motion_blur.gd")
const LABELS := ["Auto", "Performance", "Native"]
const AUTO_PIXELS := 1728. * 972. # 90% on each axis at 1080p.
const FAST_PIXELS := 1090000.
var profile := Profile.AUTOMATIC
var _resize := .0
var _window: Window
var environment: Environment
var _blur: MotionBlur


func setup(interactive: bool, fullscreen: bool, camera: Camera3D):
	if DisplayServer.get_name()=="headless" or "--raw-render" in OS.get_cmdline_user_args():
		return
	_window = get_window()
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		_blur = MotionBlur.new()
		camera.compositor = Compositor.new()
		camera.compositor.compositor_effects = [_blur]
		_window.msaa_3d = Viewport.MSAA_DISABLED
		_window.use_taa = true
		_window.use_debanding = true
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
	# Debounce window drags to avoid reallocating history on every step.
	_resize = .135
	set_process(true)


func _process(dt: float):
	_resize -= dt
	if _resize<=.0:
		apply(profile)


func camera_cut():
	if _blur:
		_blur.reset()


static func scene_scale(pixels: int, mode: Profile) -> float:
	if mode == Profile.NATIVE:
		return 1.
	var budget := FAST_PIXELS if mode == Profile.PERFORMANCE else AUTO_PIXELS
	return clampf(sqrt(budget/maxi(1,pixels)),.25,1.)


func apply(mode: Profile):
	profile = mode
	if not _window:
		return
	set_process(false)
	var scale := scene_scale(_window.size.x*_window.size.y,profile)
	var upscaler := Viewport.SCALING_3D_MODE_FSR if scale<.999 else Viewport.SCALING_3D_MODE_BILINEAR
	_window.fsr_sharpness = 1.55
	_window.scaling_3d_mode = upscaler
	_window.scaling_3d_scale = scale
	# Keep the filtered sky reflection and sun contacts in Performance.
	var full := mode!=Profile.PERFORMANCE and RenderingServer.get_current_rendering_method()=="forward_plus"
	environment.ssr_enabled = full
	environment.ssao_enabled = full
	if _blur and _blur.enabled!=full:
		_blur.reset()
		_blur.enabled = full
