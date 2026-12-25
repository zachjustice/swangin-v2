extends SceneTree


## Wall-clock frame times. Use with --disable-vsync and no video encoder.
func _initialize():
	measure.call_deferred()


func measure():
	seed(47)
	var world := load("res://scenes/cloud_circuit.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	var timings: Array[float] = []
	var previous := Time.get_ticks_usec()
	var start := previous
	for i in 720:
		await process_frame
		var now := Time.get_ticks_usec()
		if i == 120:
			start = now
		elif i > 120:
			timings.append((now - previous) / 1000.0)
		previous = now
		world.yaw = sin((now - start) * 0.000001) * 0.42
		if i == 120:
			world.yaw = 0
			world.pitch = 0.15
		if i == 121:
			world.session._hook_held = true
		if i == 430:
			world.session._hook_held = false
	timings.sort()
	print(
		"Resolution ",
		root.size,
		"  FPS ",
		snappedf(timings.size() * 1e6 / (previous - start), 0.1),
		"  p50 ms ",
		timings[299],
		"  p95 ms ",
		timings[569],
		"  p99 ms ",
		timings[593]
	)
	world.shutdown()
