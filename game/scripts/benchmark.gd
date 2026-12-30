extends Node

const Controls := preload("res://scripts/playback.gd")
const SunreachPass := preload("res://scripts/sunreach_pass.gd")
const VioletPass := preload("res://scripts/violet_pass.gd")
const Duel := preload("res://scripts/duel.gd")
const DEV_OUTPUT := "res://../build/gauntlet/"
const APP_OUTPUT := "user://profile/"
const FRAME_MS := 1000./60.
var world
var session: Duel
var ticks := 0
var total_hits := 0
var total_hooks := 0
var total_returns := 0
var overlap := 0
var peak_gunners := 0
var sample := false
var phase := ""
var loop := 0
var clock := 0
var frames := {}
var data: Array[Array] = []
var viewport: RID
var wall_start := 0


func _ready():
	world = get_parent()
	profile.call_deferred()


func _input(event: InputEvent):
	if event.device==-7:
		return
	if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed:
		world.shutdown()
	get_viewport().set_input_as_handled()


func stats(values: Array) -> Array:
	var count := values.size()
	var sum := 0.
	var late := 0
	for v in values:
		sum += v
		late += int(v > FRAME_MS)
	values.sort()
	return [sum/count,values[floori(.5*count)],values[floori(.95*count)],values[floori(.99*count)],values[-1],100.*late/count]


func report(tag: String, rows: Array):
	if rows.size()<2:
		return
	var wall := stats(rows.map(func(v): return v[2]))
	var gpu := stats(rows.map(func(v): return v[3]))
	var cpu_time := stats(rows.map(func(v): return v[4]))
	var draws := stats(rows.map(func(v): return float(v[5])))
	var tris := stats(rows.map(func(v): return float(v[6])))
	var gaps := rows.filter(func(v): return v[2]>FRAME_MS*1.5).size()
	print("%15s %5d frames %6.1f fps | wall %.2f %.2f %.2f %.2f %.2f %.2f%% | GPU %.2f %.2f %.2f %.2f %.2f %.2f%% | render CPU p95 %.2f ms | draws p95 %d tris p95 %d | wall over 25 ms %d" % (
		[tag,rows.size(),1000./wall[0]]+wall+gpu+[cpu_time[2],draws[2],tris[2],gaps]))


func attackers() -> int:
	var count := 0
	for i in session.actors.size():
		var kit := session._kit(i)
		count += int(kit.firing or kit.sword_phase==Duel.Arsenal.Phase.ACTIVE)
	return count


func observe():
	var now := Time.get_ticks_usec()
	var dt := float(now-clock)*.001
	clock = now
	if not sample:
		return
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	var render_cpu := RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	var row := [ticks,phase,dt,gpu,render_cpu,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.,
		Engine.get_frames_drawn(),loop,
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)),
		world._fade[1],world._fade[2],world._fade[3],attackers()]
	if not frames.has(phase):
		frames[phase] = []
	frames[phase].append(row)
	data.append(row)


func bout(pad: Controls):
	phase = "entry"
	session.bot_random.seed = 16
	world.start(true)
	for f in range(84,1244):
		await get_tree().physics_frame
		ticks += 1
		pad.run(f)
		match f:
			160: phase = "leap"
			245: phase = "transfer"
			295: phase = "porch strike"
			350: phase = "turn"
			417: phase = "low swing"
			519: phase = "winch"
			576: phase = "branches"
			697: phase = "respawn"
			854: phase = "side route"
			1104: phase = "recovery"


func canopy(pad: Controls):
	phase = "ramp"
	world.start(false)
	for f in 476:
		await get_tree().physics_frame
		ticks += 1
		if f==18:
			pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
		if f==44:
			phase = "high canopy"
		if f>42 and f<253:
			pad.move(Vector2(-14.,-5.7 if f<120 else .0))
		if f==207:
			pad.key(KEY_Z,true)
		if f==253:
			phase = "crown chase"
			pad.key(KEY_Z,false)
			pad.mouse(MOUSE_BUTTON_XBUTTON1,false)
			pad.key(KEY_D,true)
			pad.press(KEY_SHIFT)
		if f>253 and f<310:
			pad.move(Vector2(12.,11.))
		if f==306:
			pad.key(KEY_D,false)
			pad.press(KEY_C)
		if f==341:
			pad.mouse(MOUSE_BUTTON_XBUTTON1,true)
		if f>349:
			pad.move(Vector2(13.,-8.))
	pad.mouse(MOUSE_BUTTON_XBUTTON1,false)


func showcase(pad: Controls):
	session.bot_random.seed = Controls.SHOWCASE_SEED
	var finish := 0
	for f in Controls.SHOWCASE_FRAMES:
		await get_tree().physics_frame
		ticks += 1
		pad.demo(f)
		match f:
			83: phase = "entry"
			163: phase = "first swing"
			246: phase = "porch volley"
			352: phase = "landing"
			417: phase = "return fire"
			505: phase = "transfer"
			615: phase = "approach"
			727: phase = "pursuit"
		var gunners := attackers()
		peak_gunners = maxi(peak_gunners,gunners)
		overlap += int(gunners>=2)
		if session.state==Duel.WON:
			phase = "results"
			finish += 1
			if finish>=68:
				break
	print("Match overlap ",overlap," ticks, peak ",peak_gunners," attackers, scores ",session.scores)


func crossing() -> bool:
	var pad := VioletPass.new(get_tree().root,world)
	session.bot_random.seed = 16
	phase = "overlook"
	world.start(false)
	await pad.overlook()
	var landed := false
	var hero := session.player
	for f in VioletPass.FRAMES:
		ticks += 1
		phase = pad.crossing(f)
		await get_tree().physics_frame
		if f==262:
			landed = hero.grounded and hero.position.distance_to(world.arena.spawn_points[1])<2.5
	var home := hero.grounded and hero.position.distance_to(world.arena.spawn_points[0])<2.5
	return landed and home and session.peak_speed>19. and session.scores[0]>0


func circuit() -> bool:
	var pad := SunreachPass.new(get_tree().root,world)
	world.start(false)
	phase = "perch"
	for i in 60:
		await get_tree().physics_frame
	var hero := session.player
	var outside := false
	for f in SunreachPass.FRAMES:
		ticks += 1
		phase = pad.circuit(f)
		await get_tree().physics_frame
		outside = outside or (hero.position.x>20. and hero.position.z< -28.)
	return outside and hero.grounded and hero.position.distance_to(world.arena.spawn_points[0])<10.


func launch():
	if not "--no-save" in OS.get_cmdline_user_args():
		push_error("Launch timing requires --no-save")
		world.shutdown(1)
		return
	var pad := Controls.new(get_tree().root,world)
	await RenderingServer.frame_post_draw
	var initial: String = world.book.species
	pad.press(KEY_RIGHT)
	await RenderingServer.frame_post_draw
	print("Picker ",Time.get_unix_time_from_system()," ",initial," -> ",world.book.species)
	pad.press(KEY_ENTER)
	pad.key(KEY_W,true)
	var origin := session.player.global_position
	for i in 300:
		await RenderingServer.frame_post_draw
		if session.started and session.player.global_position.distance_to(origin)>.2:
			print("Movement ",Time.get_unix_time_from_system()," ",session.player.global_position-origin)
			for frame in 120:
				await get_tree().process_frame
			world.shutdown(int(initial==world.book.species))
			return
	world.shutdown(2)


func profile():
	if DisplayServer.get_name()=="headless":
		push_error("Frame profiling requires a display.")
		get_tree().quit(1)
		return
	var root := get_tree().root
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	session = world.session
	var args := OS.get_cmdline_user_args()
	var violet := "--violet" in args
	if violet and ("--match" in args or "--launch" in args):
		push_error("Use --violet alone for crossings. The --match and --launch profiles start on the title screen.")
		world.shutdown(1)
		return
	if "--performance" in args:
		world.display.apply(world.Display.Profile.PERFORMANCE)
	if "--native" in args:
		world.display.apply(world.Display.Profile.NATIVE)
	print("Metal shader loading ",OS.get_environment("GODOT_MTL_SHADER_LOAD_STRATEGY"))
	print("Times in ms. Columns for each series are mean, p50, p95, p99, max, percent over 16.67 ms.")
	get_tree().process_frame.connect(observe)
	if "--launch" in args:
		await launch()
		return
	session.scored.connect(func(_w,v,_at): print("KO ",ticks," ",v))
	session.restored.connect(func(i): print("Restore ",ticks," ",i))
	session.grappled.connect(func(_at): print("Hook ",ticks))
	for i in 120:
		await get_tree().physics_frame
	print("Resolution ",root.size," 3D ",Vector2i(Vector2(root.size)*root.scaling_3d_scale),
		" scale ",root.scaling_3d_scale," samples ",1<<root.msaa_3d," TAA ",root.use_taa,
		" quality ",world.Display.LABELS[world.display.profile],
		" sync ",DisplayServer.window_get_vsync_mode()," device ",RenderingServer.get_video_adapter_name())
	var sunreach := "--sunreach" in args
	phase = "overlook" if violet or sunreach else "title"
	sample = true
	wall_start = Time.get_ticks_usec()
	for i in 90:
		await get_tree().physics_frame
	var passes := 1 if "--short" in args else 2
	for arg in args:
		if arg.begins_with("--passes=") and arg.substr(9).is_valid_int():
			passes = clampi(arg.substr(9).to_int(),1,20)
	var pad := Controls.new(root,world)
	session.grappled.connect(func(_at): total_hooks+=1)
	session.scored.connect(func(w,_v,_at): total_hits+=int(w==0))
	session.restored.connect(func(i): total_returns+=int(i==0))
	var full_match := "--match" in args
	var crossed := true
	if violet or sunreach:
		for j in passes:
			loop = j
			var success := await circuit() if sunreach else await crossing()
			crossed = crossed and success
	elif full_match:
		await showcase(pad)
	else:
		for j in passes:
			loop = j
			await bout(pad)
			await canopy(pad)
	sample = false
	print("Elapsed ",(Time.get_ticks_usec()-wall_start)*.000001,"s  knockouts ",total_hits,"  grapples ",total_hooks,"  returns ",total_returns)
	for tag in frames:
		report(tag,frames[tag])
	report("ALL",data)
	var folder := APP_OUTPUT
	if OS.has_feature("editor"):
		folder = DEV_OUTPUT
		for arg in args:
			if arg.begins_with("--profile-dir="):
				folder = arg.trim_prefix("--profile-dir=")
	var dir := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("frames.csv")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		push_error("Cannot save timings in "+dir)
		world.shutdown(1)
		return
	print("Samples written to ",path)
	file.store_csv_line(["tick","stage","frame_ms","gpu_ms","render_cpu_ms","draws","primitives","physics_ms","frame","pass","canvas","mesh","surface","draw","specialization","opacity1","opacity2","opacity3","attackers"])
	for row in data:
		file.store_csv_line(PackedStringArray(row))
	file.close()
	var complete := total_hits>=passes and total_hooks>=3*passes and total_returns>=passes
	if sunreach:
		complete = total_hooks>=6*passes and crossed
	elif violet:
		complete = total_hooks>=4*passes and total_hits>=passes and crossed
	elif full_match:
		complete = session.state==Duel.WON and session.winner==0 and total_hits==5 and overlap>=30
	if not complete:
		push_error("Benchmark did not exercise the complete arena")
	world.shutdown(0 if complete else 1)
