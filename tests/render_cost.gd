extends SceneTree
## Freeze play, vary one setting, warm pipelines, time Metal and restore the baseline.

const Game := preload("res://scripts/canopy.gd")
const FRAMES := 68
const TRIALS := [
	"Reference", "No ridge", "No basin", "No mist", "No particles",
	"No rigs", "No foliage", "No cast shadows", "No AO", "No shafts",
	"No glow", "No SSR", "No contacts", "No motion blur", "2 shadows", "Shadow edges", "2x MSAA", "No TAA",
	"90% internal", "82% internal", "2x and 90%", "Reference"
]
const RETINA := ["Native", "Bilinear", "FSR", "MetalFX", "MetalFX time", "FSR2", "MetalFX 2x", "FSR 2x", "MetalFX high", "MetalFX low", "FSR high", "MetalFX time low"]
const COST := ["Reference", "No decks", "No trees", "No brush","Short range", "No rigs", "No rig shadows", "Medium AO", "Coarse AO", "Medium AO 2x", "2x MSAA","Reference"]
var world: Game
var view: RID
var nodes: Dictionary
var base_scale: float
var base_aa: int
var base_taa: bool
var base_shadow: int
var blend_splits: bool
var args := OS.get_cmdline_user_args()
var shade: Array[MeshInstance3D] = []
var settings: Array = TRIALS


func _initialize():
	main.call_deferred()


func choose(tag: String):
	var arena := world.arena
	var light := arena.valley
	var e := light.environment
	for key in nodes:
		for elt in nodes[key]:
			elt.visible = tag!=key
	light.sun.shadow_enabled = tag!="No cast shadows"
	light.sun.shadow_contact_shadows_allow = tag!="No contacts"
	light.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if tag=="2 shadows" else base_shadow
	light.sun.directional_shadow_blend_splits = blend_splits and tag!="Shadow edges"
	e.ssao_enabled = tag!="No AO"
	e.ssr_enabled = tag!="No SSR"
	e.glow_enabled = tag!="No glow"
	light.sun.directional_shadow_max_distance = 40. if tag=="Short range" else 66.
	if settings==COST:
		for mesh in shade:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tag=="No rig shadows" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var quality := 2 if tag.begins_with("Medium AO") else (0 if tag=="Coarse AO" else 1)
		RenderingServer.environment_set_ssao_quality(quality,true,.5,1 if quality<2 else 2,24.,55.)
	root.scaling_3d_scale = base_scale
	if tag=="90% internal" or tag=="2x and 90%":
		root.scaling_3d_scale = .9
	elif tag=="82% internal":
		root.scaling_3d_scale = .82
	var samples := base_aa
	if tag in ["2x MSAA","2x and 90%","Medium AO 2x"]:
		samples = Viewport.MSAA_2X
	if settings==RETINA and tag!="Native":
		var count := 1740000. if tag.ends_with("high") else (1020000. if tag.ends_with("low") else 1350000.)
		var mode := Viewport.SCALING_3D_MODE_BILINEAR
		if tag.begins_with("MetalFX"):
			mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if tag.contains("time") else Viewport.SCALING_3D_MODE_METALFX_SPATIAL
		if tag.begins_with("FSR"):
			mode = Viewport.SCALING_3D_MODE_FSR2 if tag=="FSR2" else Viewport.SCALING_3D_MODE_FSR
		samples = Viewport.MSAA_2X if tag.ends_with("2x") else Viewport.MSAA_DISABLED
		root.scaling_3d_mode = mode
		root.scaling_3d_scale = clampf(sqrt(count/(root.size.x*root.size.y)),.5,1.)
	root.msaa_3d = samples
	root.use_taa = base_taa and samples==Viewport.MSAA_DISABLED and tag!="No TAA" and settings!=RETINA
	if world.camera.compositor:
		var blur := world.camera.compositor.compositor_effects[0]
		blur.enabled = samples==Viewport.MSAA_DISABLED and tag!="No motion blur"


func trial(tag: String):
	choose(tag)
	var times: Array[float] = []
	for i in 23+FRAMES:
		await process_frame
		if i>=23:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	times.sort()
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("%17s  %6.2f    %6.2f   %5d    %7d" % [tag,times[FRAMES/2],times[floori(FRAMES*.95)],draws,tris])
	if "--shots" in args and (settings==RETINA or tag in ["Reference","Medium AO","Medium AO 2x","Coarse AO","Short range","No AO","Shadow edges","2 shadows","2x MSAA","90% internal","2x and 90%","No TAA","No SSR","No contacts","No glow"]):
		var dir := ProjectSettings.globalize_path("res://../build/gauntlet/cost/")
		DirAccess.make_dir_recursive_absolute(dir)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir+tag.to_snake_case().replace("%","")+".png")


func main():
	if DisplayServer.get_name()=="headless":
		push_error("Rendering comparisons require a display")
		quit(1)
		return
	view = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.display.apply(Game.Display.Profile.NATIVE)
	current_scene = world
	var arena := world.arena
	var light := arena.valley
	print("Screen ",DisplayServer.screen_get_size()," at ",DisplayServer.screen_get_refresh_rate()," Hz, scale ",DisplayServer.screen_get_scale())
	print("Viewport ", root.size, ", native MSAA ",root.msaa_3d,", TAA ",root.use_taa)
	base_aa = root.msaa_3d
	base_taa = root.use_taa
	if "--retina" in args:
		settings = RETINA
	if "--cost" in args:
		settings = COST
	base_scale = root.scaling_3d_scale
	base_shadow = light.sun.directional_shadow_mode
	blend_splits = light.sun.directional_shadow_blend_splits
	var leaves: Array = []
	var timber: Array = []
	var brush: Array = []
	for oak in arena.forest.get_children():
		for candidate in oak.find_children("*","GeometryInstance3D",true,false):
			if candidate.name in [&"Leaves",&"Crowns",&"Grass",&"Plants",&"Fern",&"Shrubs"]:
				leaves.append(candidate)
			if candidate.name==&"Timber" or candidate.name==&"GroveShade":
				timber.append(candidate)
			if candidate is MultiMeshInstance3D:
				brush.append(candidate)
	for rig in world.rigs:
		for instance: MeshInstance3D in rig.skeleton.get_children():
			if instance.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				shade.append(instance)
	nodes = {
		"No rigs": world.rigs, "No shafts": [light.get_node("Shafts")],
		"No mist": [arena.ridge.basin.get_node("Veil")], "No foliage": leaves,
		"No basin": [arena.ridge.basin], "No particles": [arena.air],
		"No ridge": [arena.ridge], "No decks": [arena.outposts],
		"No trees": timber, "No brush": brush
	}
	if "--portrait" not in args:
		world.start(false)
	for i in 80:
		await process_frame
	paused = true
	if "--forest" in args:
		world.camera.position=Vector3(-2.,3.2,2.4)
		world.camera.rotation=Vector3(.49,-.36,.0)
		world.camera.fov=68.
		world.camera.reset_physics_interpolation()
	print("Motion blur is off in all MSAA trials because rendering transparent objects would erase it.")
	print("                       GPU median   p95   draws   primitives")
	for tag in settings:
		await trial(tag)
	world.shutdown()
