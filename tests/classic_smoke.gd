extends SceneTree


func _initialize():
	if change_scene_to_file("res://scenes/cloud_circuit.tscn") != OK:
		quit(1)
		return
	scene_changed.connect(check)


func check():
	var game = current_scene
	if not game.get_script() or not game.get_script().can_instantiate():
		push_error("Could not load main scene script")
		quit(1)
		return
	if not root.get_camera_3d() or game.rigs.size() != 4 or game.arena.spawn_points.size() != 8:
		push_error("Incomplete camera, cast or course")
		quit(1)
		return
	for rig in game.rigs:
		if (
			rig.parts.size() != 8
			or rig.model.find_children("*", "MeshInstance3D", true, false).size() < 8
		):
			push_error("Runner is missing articulated parts")
			quit(1)
			return
	for i in 10:
		await physics_frame
	if not game.session.player.grounded or not game.session.can_grapple:
		push_error("Player failed to settle with a valid opening grapple")
		quit(1)
		return
	print("Camera, four articulated runners, eight platforms and opening reticle passed.")
	quit()
