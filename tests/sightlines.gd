extends SceneTree
## Fly from under the fork to each low catch. Run at 60 Hz. --timing varies
## the correction, --sweep varies the approach, --combined varies both.
## Add --bots to keep rivals active.
## With a renderer, --mask measures actual screen coverage through the foliage.

const Canopy := preload("res://scripts/canopy.gd")
const Playback := preload("res://scripts/playback.gd")
const CaptureInput := preload("./capture_input.gd")
const BLUE := 5
const YELLOW := 4
enum Goal { LAND, MISS, GRAZE, SAMPLE }
var world: Canopy
var lens: Canopy.Chase
var hero: Canopy.Duel.Climber
var pad: Playback
var leaves: Array[TriangleMesh] = []
var origins: Array[Vector3] = []
var args := OS.get_cmdline_user_args()
var failed := false
var panel: MeshInstance3D


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	if not ok:
		push_error("Low approach failed: "+label)
		failed = true


# A collision ray alone passes through the leaves. Test the uncut leaf cards
# too, conservatively ignoring gaps in their alpha masks and motion in wind.
func clear(point: Vector3) -> bool:
	if not lens.is_position_in_frustum(point) or world.session._view_ray(lens.position,point):
		return false
	for i in leaves.size():
		if leaves[i].intersect_segment(lens.position-origins[i],point-origins[i]):
			return false
	return true


func opening(center: Vector3, across: Vector3) -> bool:
	var visible := 0
	for x: float in [-.95,.0,.95]:
		for y: float in [.30,.85,1.4]:
			visible += int(clear(center+across*x+Vector3.UP*y))
	return visible>=6


# A test-only depth-tested panel occupies the opening over the moss. Count
# samples in the rendered frame, including any occlusion by the player or HUD.
func make_panel():
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.4,1.7)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.disable_fog = true
	ink.albedo_color = Color.MAGENTA
	panel = MeshInstance3D.new()
	panel.mesh = mesh
	panel.material_override = ink
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(panel)


func exposed() -> float:
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var hits := 0
	var bounds := Rect2i(Vector2i.ZERO,image.get_size())
	for i in 30:
		for j in 20:
			var target := panel.to_global(Vector3((i-14.5)*.08,(j-9.5)*.085,.0))
			var pixel := Vector2i(root.get_final_transform()*lens.unproject_position(target))
			if not bounds.has_point(pixel):
				continue
			var color := image.get_pixelv(pixel)
			hits += int(color.r>.7 and color.g<.2 and color.b>.7)
	return hits/600.


func approach(site: int, delay: int, goal := Goal.LAND, speed := 18., degrees := 0) -> PackedVector3Array:
	world.session.bot_random.seed = 16
	world.start(false)
	if "--bots" not in args:
		for brain in world.session._brains:
			brain.wait = 100.
	for tick in 40:
		await physics_frame

	# Seed an outward drift. After the first tap the runner coasts wide
	# unless the player steers back in time. Preserve the same time of flight.
	var center: Vector3 = Canopy.Grove.STATIONS[site]
	var yaw := deg_to_rad(degrees)+(.0 if site==BLUE else PI)
	var forward := Basis(Vector3.UP,yaw)
	var side := -1. if site==BLUE else 1.
	hero.spawn(center+forward*Vector3(side,.15,speed*.75))
	hero.velocity = forward*Vector3(-side*5.2,7.75,-speed)
	hero._coyote_time = .0
	hero.protection = .0
	lens.start(false)
	lens.yaw = yaw
	lens.pitch = -.21
	lens._look_time = 2.
	lens._dolly = .0
	lens._speed = speed
	lens._focus = hero.position
	lens.rotation = Vector3(lens.pitch,yaw,.0)
	lens.position = hero.position+Vector3.UP*2.45+lens.basis.x*.8+lens.basis.z*5.8
	lens.reset_physics_interpolation()

	var exposure := .0
	if panel:
		panel.position = center+Vector3.UP*.95
		panel.rotation.y = yaw
		panel.force_update_transform()
	var path := PackedVector3Array()
	var first := -1
	var streak := 0
	var obscured := 0
	var step := .0
	var turn := .0
	var contact := -1
	var stable := true
	for tick in 88:
		if tick==0 or tick==delay:
			pad.key(KEY_W,true)
		if (tick==1 and delay!=1) or tick==43:
			pad.key(KEY_W,false)
		var previous := lens.transform
		await physics_frame
		path.append(hero.position)
		if tick<delay:
			if panel:
				exposure += exposed()
			if opening(center,forward.x):
				streak += 1
				if streak==6 and first<0:
					first = tick+2-streak # Frames are numbered from one.
			else:
				streak = 0
				obscured += 1
		if tick>0:
			step = maxf(step,previous.origin.distance_to(lens.position))
			var angle := previous.basis.get_rotation_quaternion().angle_to(lens.quaternion)
			turn = maxf(turn,rad_to_deg(angle))
		if hero.grounded and contact<0:
			contact = tick
		if contact>=0 and tick<=contact+30:
			stable = stable and hero.grounded and hero.position.distance_to(center)<=2.
	stable = stable and contact>=0 and contact+30<path.size()
	var lead := roundi((delay-first)*1000./60.) if first>=0 else -1
	var label := "%d %s path %s %d° %.0f m/s W@%d"%[
			site,lens.VIEW_NAMES[lens.swing_view],"on" if hero.tuning.current_path else "off",degrees,speed,delay]
	if panel:
		print(label,"  exposed %.1f%%"%(100.*exposure/delay))
	print("%s  first %d  lead %d ms  obscured %d/%d  step %.2f m %.2f°  land %d stable %s"%[
			label,first,lead,obscured,delay,step,turn,contact,stable])
	if goal!=Goal.SAMPLE:
		if panel and degrees==0:
			expect(exposure/delay>.25,label+" rendered opening")
		expect(lead>=200 and obscured<=delay/2,label+" opening before correction")
		expect(step<1. and turn<6.,label+" continuous camera")
		if goal==Goal.MISS:
			expect(contact<0,label+" late input can miss")
		elif goal==Goal.GRAZE:
			expect(contact>=0 and not stable,label+" catch the far edge outside the target")
		else:
			expect(stable,label+" on the limb for half a second")
	return path


# The high bough above the yellow porch pins a manually aimed camera to
# eye height. The shoulder opening used to leave a leaf across the reticle.
func close_aim():
	world.start(false)
	for brain in world.session._brains:
		brain.wait = 100.
	for tick in 40:
		await physics_frame
	hero.spawn(Vector3(-8.819,19.70,25.324))
	lens.start(false)
	lens.yaw = -.338
	lens.pitch = .08
	lens._dolly = .0
	pad.move(Vector2.LEFT)
	for tick in 40:
		await physics_frame
	expect(hero.grounded and lens.hero_occlusion>.9,"eye-level view on high branch")
	panel.global_transform = lens.global_transform.translated_local(Vector3.FORWARD*10.)
	panel.force_update_transform()
	await physics_frame
	var open := exposed()
	print("High branch reticle exposed %.1f%%"%(100.*open))
	expect(open>.90,"foliage across the reticle after the camera moved in")


func play():
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(1280,720)
	seed(47)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	root.add_child(CaptureInput.new())
	if world.sounds:
		world.sounds.stop_all()
	pad = Playback.new(root,world)
	lens = world.camera
	hero = world.session.player
	if "--mask" in args:
		if DisplayServer.get_name()=="headless":
			push_error("--mask requires a renderer")
			world.shutdown(1)
			return
		make_panel()
		RenderingServer.force_draw(false)
	for tree in world.arena.forest.get_children():
		for label in ["Leaves","Crowns"]:
			leaves.append(tree.get_node(label).mesh.generate_triangle_mesh())
			origins.append(tree.global_position)
	for site in [BLUE,YELLOW]:
		if "--timing" in args:
			for delay in range(1,44):
				await approach(site,delay,Goal.SAMPLE)
		elif "--combined" in args:
			for speed in [12.,18.,25.]:
				for angle in [-20,-10,-5,5,10,20]:
					for delay in [10,19,22,28,31,40]:
						await approach(site,delay,Goal.SAMPLE,speed,angle)
		elif "--sweep" in args:
			for speed in [12.,18.,25.]:
				for angle in [-20,-10,-5,0,5,10,20,75]:
					await approach(site,25,Goal.SAMPLE,speed,angle)
		else:
			var reference := PackedVector3Array()
			for view in 3:
				world._select_view(view)
				for show_path in [true,false]:
					hero.tuning.current_path = show_path
					var path := await approach(site,25)
					if reference.is_empty():
						reference = path
					var error := .0
					for tick in path.size():
						error = maxf(error,path[tick].distance_to(reference[tick]))
					expect(error<.01,"same route in every view, max error %.3f m"%error)
			world._select_view(Canopy.Chase.SwingView.STEADY)
			hero.tuning.current_path = true
			if site==YELLOW:
				await approach(site,30) # A late turn used to move the eye 4 m in a tick.
				await approach(site,39,Goal.MISS)
				# Late diagonal corrections can overshoot an otherwise visible landing.
				await approach(site,31,Goal.LAND,12.,10)
				for angle in [5,10,20]:
					await approach(site,31,Goal.LAND,18.,angle)
				await approach(site,31,Goal.LAND,25.,-10)
				# One tick earlier, the boom skims the underside of the porch.
				for angle in [-6,-5]:
					await approach(site,39,Goal.MISS,25.,angle)
				await approach(site,40,Goal.MISS,25.,-5)
			else:
				await approach(site,25,Goal.LAND,18.,75) # Clear side approach to the same limb.
				await approach(site,31,Goal.LAND,25.,10)
				# A glancing slide and a clean miss pass the same inside sprig.
				await approach(site,39,Goal.GRAZE,25.,18)
				await approach(site,40,Goal.MISS,25.,20)
	if panel:
		await close_aim()
	if "--timing" in args or "--sweep" in args or "--combined" in args:
		print("Low approach sample complete")
	elif not failed:
		print("Low approaches passed")
	world.shutdown(int(failed))
