extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
var world: Canopy
var failures := 0
var half_clear := 0


func _initialize():
	run.call_deferred()


func expect(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)


func dimensions(size: float):
	var hero := world.session.player
	var shape := hero._hitbox.shape as CapsuleShape3D
	expect(hero.body_scale==size and world.rigs[0].scale==Vector3.ONE*size,"Ranger and rig scale")
	expect(hero.scale.is_equal_approx(Vector3.ONE),"Keep the physics body transform unscaled")
	expect(is_equal_approx(shape.height,1.85*size) and is_equal_approx(shape.radius,.49*size),"Capsule dimensions")
	expect(is_equal_approx(hero._hitbox.position.y,shape.height*.5),"Capsule bottom at the feet")
	expect(hero.chest().is_equal_approx(hero.position+Vector3.UP*1.02*size),"Scaled chest point")


func projected_height(hero: Canopy.Duel.Actor) -> float:
	var top := hero.position+Vector3.UP*1.85*hero.body_scale
	return world.camera.unproject_position(top).distance_to(world.camera.unproject_position(hero.position))


func wait_on_perch():
	for i in 40:
		await physics_frame


func run():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await wait_on_perch()
	var hero := world.session.player as Canopy.Duel.Climber
	var tree := world.arena as Canopy.Sunreach
	dimensions(.5)
	var half_height := projected_height(hero)
	expect(hero.grounded and hero.position.distance_to(tree.spawn_points[0])<.05,"Half-height ranger on the same perch")
	for half in [true,false]:
		var clear := 0
		for y in range(-10,101):
			var at := Transform3D(Basis.IDENTITY,Vector3(-21.8,y*.1,0.)-Vector3(.5,0.,1.).normalized()*14.)
			if not hero.test_move(at,Vector3(.5,0.,1.).normalized()*28.):
				clear += 1
		if half:
			half_clear = clear
			world._action("home")
			world._action("sunreach")
			await wait_on_perch()
			dimensions(1.)
			var full_height := projected_height(hero)
			expect(absf(full_height/half_height-1.)<.08,"Comparable screen height at 50% and 100%")
			print("Perch projected height, current %.2f px, half %.2f px"%[full_height,half_height])
		else:
			expect(half_clear>clear,"Half-height capsule clears more of the same hollow corridor")
			print("Clear hollow sweeps at 10 cm increments, current ",clear,", half ",half_clear)
	world.pause(true)
	world._change_ranger_size(75)
	expect(Canopy.Logbook.new(world._main_book.snapshot()).ranger_size==75,"Save the Sunreach size in preferences")
	world.pause(false)
	await wait_on_perch()
	dimensions(.75)
	expect(absf(projected_height(hero)/half_height-1.)<.08,"Comparable screen height at 75%")
	world._action("home")
	world._action("play")
	for i in 10:
		await physics_frame
	dimensions(1.)
	expect(not world.arena.solo and not hero.solo and hero.kit.enabled,"Restore armed Arena play")
	for actor in world.session.actors:
		expect(actor.visible and actor.body_scale==1.,"Original cast restored")
	print("Sunreach scale ",failures," failures")
	world.shutdown(1 if failures else 0)
