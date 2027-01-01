extends SceneTree

const Flight := preload("res://scripts/sunreach_pass.gd")
const Canopy := preload("res://scripts/canopy.gd")


var failed := false


class Output extends Logger:
	var markers := []
	var count := 0
	var latest := {}
	var events := []

	func _log_message(message: String, _error: bool) -> void:
		if message.begins_with("PLAY "):
			var row: Dictionary = JSON.parse_string(message.trim_prefix("PLAY "))
			if row.type=="tick":
				count += 1
				latest = row
				events.append_array(row.events)
			else:
				markers.append(row)


func expect(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error("Play log failed at tick %d on %s" % [Engine.get_physics_frames(),label])


func _initialize():
	play.call_deferred()


func vector(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])


func play():
	var output := Output.new()
	OS.add_logger(output)
	var world: Canopy = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var capture := preload("./capture_input.gd").new()
	capture.pad_device = 7
	root.add_child(capture)
	var hero := world.session.player as Canopy.Duel.Climber
	var flight := Flight.new(root,world)
	for i in 60:
		await physics_frame
	expect(output.markers[0].build=="test" and output.markers[0].physics_hz==60,"build and tick rate")
	expect(output.markers[1].type=="start" and output.markers[1].map==world.arena.title,"map start")
	output.events.clear()
	var tick: int = output.latest.tick
	var bent := false
	for i in Flight.FRAMES:
		flight.circuit(i)
		await physics_frame
		var row: Dictionary = output.latest
		expect(row.tick==tick+i+1 and row.grounded==hero.grounded,"tick or footing")
		expect(vector(row.position).is_equal_approx(hero.position),"ranger position")
		expect(vector(row.velocity).is_equal_approx(hero.velocity),"ranger velocity")
		expect(vector(row.camera.position).is_equal_approx(world.camera.position),"camera position")
		if i==9:
			expect(row.input.quick_cast and row.input.cast_key=="W" and "cast" in row.events,"cast from a tap")
		if hero.hooked:
			expect(vector(row.rope.current_anchor).is_equal_approx(hero.current_anchor()),"current anchor")
			expect(vector(row.rope.swing_pivot).is_equal_approx(hero.swing_pivot),"swing pivot")
			expect(row.rope.bends.size()==hero.bends.points.size(),"rope bends")
			bent = bent or not row.rope.bends.is_empty()
		else:
			expect(row.rope.is_empty(),"detached rope")
		if "first_contact" in row.events:
			expect(not row.contacts.is_empty() and vector(row.contacts[0].normal).is_normalized(),"first contact normal")
	expect(bent and output.events.has("transfer") and output.events.has("release"),"wrapped swing, transfer and release")
	var first := output.events.find("first_contact")
	expect(first>output.events.find("release") and output.events.rfind("landing")>=first and hero.grounded,
			"footing after release")
	flight.key(KEY_Z,true)
	await physics_frame
	expect(output.latest.input.reel==-1 and not output.latest.contacts.is_empty(),"reel on the ground")
	flight.key(KEY_Z,false)
	flight.press(KEY_BACKSPACE)
	await physics_frame
	expect(output.latest.contacts.is_empty() and output.latest.floor_normal==null,"no slide on reset")
	expect(output.latest.input.reel==0,"released reel on reset")
	flight.press(KEY_SPACE)
	await physics_frame
	expect(output.latest.input.jump and not output.latest.input.jump_held,"tap between ticks")
	flight.key(KEY_D,true)
	flight.press(KEY_SHIFT)
	flight.key(KEY_D,false)
	await physics_frame
	expect(output.latest.input.dash and vector(output.latest.input.move)==Vector3.ZERO
			and output.latest.input.get("dash_move")==[1.,0.,0.],"dash direction between ticks")
	var count := output.count
	world.pause(true)
	await physics_frame
	expect(output.markers[-1].type=="pause" and output.count==count,"pause")
	world.pause(false)
	var stick := InputEventJoypadMotion.new()
	stick.device = 7
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = .8
	root.push_input(stick)
	await physics_frame
	expect(output.markers[-1].type=="resume" and output.latest.input.pad,"resumed with controller")
	expect(output.latest.input.move[0]>.5,"stick input")
	flight.press(KEY_BACKSPACE)
	await physics_frame
	expect(output.markers[-1].type=="respawn" and output.latest.input.recall,"practice reset")
	world._action("home")
	world.start(false)
	await physics_frame
	expect(output.latest.map==world.arena.title and output.latest.weapon=="RIFLE","switch from Sunreach to High Canyon")
	OS.remove_logger(output)
	if not failed:
		print("Play log passed")
	world.shutdown(int(failed))
