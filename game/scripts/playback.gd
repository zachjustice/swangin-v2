extends RefCounted

const SHOWCASE_SEED := 16
const SHOWCASE_FRAMES := 10800
const PAUSE_FRAME := 1267
const RESUME_FRAME := PAUSE_FRAME+70
const RECOVERY_FRAMES := RESUME_FRAME+35
const Kit := preload("res://scripts/arsenal.gd")
var _shoot := false
var _sights := false
var _quarry := -1

var root: Window
var world


func _init(window: Window, game: Node):
	root = window
	world = game


func key(code: Key, down: bool, location := KEY_LOCATION_UNSPECIFIED):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.location = location
	event.pressed = down
	event.device = -7
	root.push_input(event)


func press(code: Key):
	key(code,true)
	key(code,false)


func mouse(button: MouseButton, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.device = -7
	root.push_input(event)


func aim(yaw: float,pitch: float):
	var angle: Vector3 = world.camera.rotation
	var delta := Vector2(wrapf(angle.y-yaw,-PI,PI),angle.x-pitch)
	move(delta.limit_length(.047)/.00244)


func move(pixels: Vector2):
	var event := InputEventMouseMotion.new()
	event.relative = pixels
	event.screen_relative = pixels
	event.device = -7
	root.push_input(event)


func _cross(f: int):
	match f:
		83: press(KEY_ENTER)
		163:
			key(KEY_W,true)
			key(KEY_ALT,true)
		243: key(KEY_W,false)
		245: key(KEY_W,true)
		310: key(KEY_W,false)
		311: key(KEY_ALT,false)
		313: press(KEY_SHIFT)
		338: key(KEY_S,true)
		352: key(KEY_S,false)
	line_burst(1,f,246,308,313,-.017,.13)
	if f>=352 and f<=428:
		aim(3.12,0.065)


func run(f: int):
	_cross(f)
	match f:
		417: mouse(MOUSE_BUTTON_XBUTTON1,true)
		519: key(KEY_Z,true)
		552: key(KEY_Z,false)
		576: mouse(MOUSE_BUTTON_XBUTTON1,false)
		625: press(KEY_SHIFT)
		698: press(KEY_BACKSPACE)
		904: press(KEY_C)
		938:
			key(KEY_ALT,true)
			press(KEY_F)
		980: press(KEY_W)
		1048: key(KEY_ALT,false)
		1055: press(KEY_SHIFT)
		1104:
			key(KEY_ALT,true)
			press(KEY_F)
		1142: mouse(MOUSE_BUTTON_RIGHT,true)
		1192: key(KEY_ALT,false)
		1222: mouse(MOUSE_BUTTON_RIGHT,false)
		PAUSE_FRAME,RESUME_FRAME: press(KEY_ESCAPE)
	if f>=573 and f<=622:
		aim(-1.20,-0.12)
	if f>=643 and f<=688:
		aim(0.07,0.24)


func opening(f: int):
	if f==0:
		world.book.goal = world.Duel.ROUND_TARGETS.find(5)
	_cross(f)
	match f:
		417:
			key(KEY_W,true)
			key(KEY_ALT,true)
		449: mouse(MOUSE_BUTTON_RIGHT,true)
		470: key(KEY_W,false)
		473: key(KEY_ALT,false)
		476: press(KEY_SHIFT)
		503: mouse(MOUSE_BUTTON_RIGHT,false)
		549:
			key(KEY_ALT,true)
			press(KEY_F)
		594: key(KEY_CTRL,true)
		622:
			key(KEY_CTRL,false)
			key(KEY_W,true)
		691: key(KEY_W,false)
		694: key(KEY_CTRL,true)
		704:
			key(KEY_CTRL,false)
			key(KEY_W,true)
		751: key(KEY_CTRL,true)
		768: key(KEY_W,false)
		831:
			key(KEY_CTRL,false)
			key(KEY_W,true)
		869: key(KEY_W,false)
		882: mouse(MOUSE_BUTTON_RIGHT,true)
		901: press(KEY_SHIFT)
		955: mouse(MOUSE_BUTTON_RIGHT,false)
		990: key(KEY_ALT,false)
	if f>=594 and f<=636:
		aim(2.96,0.05)
	if f>=694 and f<=720:
		aim(-2.90,0.06)
	if f>=751 and f<=791:
		aim(-1.21,-0.05)
	if f>=792 and f<=839:
		aim(0.70,-0.10)

func engage(aim_weapon := true, step := .11, subject := -1):
	var run = world.session
	var player = run.player
	var kit: Kit = player.kit
	if player.dead or run.state!=run.ACTIVE:
		_shoot = false
		_sights = false
		return
	var pick := -1
	var cost := INF
	var camera: Camera3D = world.camera
	var goal := Vector3.ZERO
	for i in range(1,4):
		var foe = run.actors[i]
		if foe.dead or foe.protection>.0 or (subject>0 and subject!=i):
			continue
		var rig = world.rigs[i]
		var head: Vector3 = rig.to_global(rig._frames[rig._bones.Head]*Vector3(0,.12,-.016))
		var span := head-camera.global_position
		var weight := span.length()*.38+8.*camera.global_basis.z.dot(span.normalized())
		if i==_quarry:
			weight -= 6.
		if weight>=cost or run.cover(camera.global_position,head) or run.cover(player.chest(),head):
			continue
		cost = weight
		pick = i
		goal = head+foe.velocity/60.
	_quarry = pick
	var aiming := aim_weapon and pick>0
	var fire := false
	if aiming:
		var direction := camera.global_position.direction_to(goal)
		var desired := Vector2(atan2(-direction.x,-direction.z),asin(clampf(direction.y,-1.,1.)))
		var shift := Vector2(angle_difference(desired.x,camera.rotation.y),camera.rotation.x-desired.y)
		move(shift.limit_length(step)/(.00244*camera.sensitivity))
		fire = shift.length()<step and kit.switch_left<=.0 and kit.reload_left<=.0
	if kit.weapon==Kit.Weapon.RIFLE and kit.loaded==0:
		fire = false
		if kit.charge>.3 and not kit.locked:
			press(KEY_2)
		elif kit.reload_left<=.0 and player.grounded:
			press(KEY_R)
	elif kit.weapon==Kit.Weapon.LASER and kit.locked:
		fire = false
		press(KEY_1)
	if _shoot!=fire:
		_shoot = fire
		mouse(MOUSE_BUTTON_LEFT,fire)
	if (subject>0 or player.hooked) and aim_weapon:
		aiming = true
	if _sights!=aiming:
		_sights = aiming
		mouse(MOUSE_BUTTON_RIGHT,aiming)


func line_burst(index: int, f: int, start: int, release: int, finish: int, yaw: float, pitch: float):
	if f<start or f>finish:
		return
	if f<release:
		engage(true,.101,index)
		return
	if f==release and _shoot:
		mouse(MOUSE_BUTTON_LEFT,false)
		_shoot = false
	if f==finish:
		engage(false)
		return
	var camera: Camera3D = world.camera
	var offset := Vector2(angle_difference(yaw,camera.rotation.y),camera.rotation.x-pitch)
	move(offset.limit_length(.102)/(.00244*camera.sensitivity))


func demo(f: int):
	if f<417:
		opening(f)
		if f==365:
			press(KEY_2)
		return
	if world.session.state!=world.Duel.ACTIVE:
		return
	match f:
		417:
			key(KEY_ALT,true)
			press(KEY_W)
		505: press(KEY_W)
		615: key(KEY_ALT,false)
	if f>=1080 and world.session.scores[0]>=4 and world.session.player.grounded:
		engage(true,.077)
		return
	if f>=727:
		var tick := (f-727)%369
		var home := int((f-727)/369)%2==0
		if tick<59:
			engage(false)
			aim(.0 if home else PI,.12)
			return
		match tick:
			59:
				key(KEY_ALT,true)
				press(KEY_W)
			146: press(KEY_W)
			250: press(KEY_SPACE)
			257: key(KEY_ALT,false)
			268: key(KEY_V,true)
			290: key(KEY_V,false)
	engage(true,.077)
