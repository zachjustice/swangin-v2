extends SceneTree
## Exercise the same capsule, reeling and slide response as a live match.

const Grove := preload("res://scripts/grove.gd")
const Climber := preload("res://scripts/climber.gd")
const DT := 1. / 60.
var runner := Climber.new()
var approaches := 0
var walks := 0
var failures := 0


func _initialize():
	check.call_deferred()


func fail_case(index: int, detail: String):
	failures += 1
	push_error("Landing %d at %s, %s" % [index, runner.position, detail])


func approach(index: int, ray: Vector3):
	var goal: Vector3 = Grove.STATIONS[index]
	var entry := goal + ray * 3.55 + Vector3.UP * 3.4
	# Skip entries inside a trunk or under another limb.
	if runner.test_move(Transform3D(Basis.IDENTITY, entry), Vector3.ZERO, null, .01, true):
		return
	approaches += 1
	runner.spawn(entry)
	runner.velocity = Vector3.DOWN * 8. - ray * 12.
	for tick in 38:
		runner.step(DT, Vector3.ZERO, false, Vector3.ZERO, .0)
		if runner.grounded:
			if runner.position.distance_to(goal) > 1.2:
				fail_case(index, "missed approach from " + str(entry))
			return
	fail_case(index, "no floor from " + str(entry))


func walk(index: int, direction: Vector3):
	walks += 1
	var start: Vector3 = Grove.STATIONS[index]
	runner.spawn(start)
	var reach := 2.73 if index < 2 else 1.12
	for tick in 30:
		runner.step(DT, direction, false, Vector3.ZERO, .0)
		if tick > 4 and not runner.grounded:
			fail_case(index, "lost contact while crossing the top")
			return
		if (runner.position - start).dot(direction) >= reach:
			return
	fail_case(index, "blocked on the way to the lip")


# Cross the last few metres of an 18 m/s flight with forward still held.
func touch_down(index: int, attached := false, dashing := false):
	var goal: Vector3 = Grove.STATIONS[index]
	runner.spawn(goal+Vector3(0,1,1.8))
	runner.air_time = .45
	runner.velocity = Vector3(0,-9,-18)
	if dashing:
		runner.dash_cooldown = Climber.DASH_PERIOD-.12
	if attached:
		runner.hooked = true
		runner.anchor = goal+Vector3.UP*10.
		runner.rope_length = 12.
	for tick in 12:
		runner.player_step(DT,Vector3.FORWARD,Vector2.UP,false,Vector3.ZERO,.0)
		if runner.grounded:
			break
	if not runner.grounded or runner.position.distance_to(goal)>.5:
		fail_case(index,"missed the middle of the landing")
	if -runner.velocity.z<14.:
		fail_case(index,"keep impact speed for a strike on the touchdown tick")


func landing_control():
	runner.player_controlled = true
	touch_down(3)
	var first := runner.position
	for tick in 30:
		# React 150 ms after reaching the eastern spur.
		var wish := Vector3.FORWARD if tick<9 else Vector3.ZERO
		runner.player_step(DT,wish,Vector2.ZERO,false,Vector3.ZERO,.0)
		if not runner.grounded or runner.position.distance_to(first)>1.45:
			fail_case(3,"slid off the spur before a late release could stop the run")
			break
	touch_down(0)
	for tick in 21:
		runner.step(DT,Vector3.FORWARD,false,Vector3.ZERO,.0)
		if tick==5 and -runner.velocity.z>6.:
			fail_case(0,"holding forward should still slow a fast landing")
	if not runner.grounded or absf(-runner.velocity.z-runner.run_speed)>.05:
		fail_case(0,"holding forward should smoothly resume running")
	for mode in ["dash","rope","bot"]:
		runner.player_controlled = mode!="bot"
		touch_down(0,mode=="rope",mode=="dash")
		for tick in 4:
			runner.step(DT,Vector3.FORWARD,false,Vector3.ZERO,.0)
		if -runner.velocity.z<14.:
			fail_case(0,"preserve speed for "+mode)


# A ring on the right spot should leave time to release forward. Include
# rails and shelters here and count only actual arrivals near the target.
func landing_sweep(speed: float):
	var arrivals := 0
	var stayed := 0
	var drift := .0
	for i in Grove.STATIONS.size():
		var goal: Vector3 = Grove.STATIONS[i]
		for j in 16:
			var forward := Vector3.FORWARD.rotated(Vector3.UP,TAU*j/16.)
			var entry := goal+Vector3.UP-forward*speed*.1
			if runner.test_move(Transform3D(Basis.IDENTITY,entry),Vector3.ZERO,null,.01,true):
				continue
			runner.spawn(entry)
			runner.air_time = .45
			runner.velocity = forward*speed+Vector3.DOWN*9.
			for tick in 12:
				runner.player_step(DT,forward,Vector2.ZERO,false,Vector3.ZERO,.0)
				if runner.grounded:
					break
			var start := runner.position
			if not runner.grounded or start.distance_to(goal)>1. or runner.grip.mode!=Climber.SurfaceGrip.Mode.FREE:
				continue
			arrivals += 1
			var planted := true
			for tick in 30:
				var wish := forward if tick<9 else Vector3.ZERO
				runner.player_step(DT,wish,Vector2.ZERO,false,Vector3.ZERO,.0)
				planted = planted and runner.grounded
			drift += (runner.position-start).slide(Vector3.UP).length()
			if planted and runner.position.distance_to(goal)<3.:
				stayed += 1
			else:
				fail_case(i,"slid after a %.0f m/s approach from %s"%[speed,entry])
	if arrivals<80:
		fail_case(-1,"too few clear landings at %.0f m/s"%speed)
	print("Landing %.0f m/s  stayed %d/%d  mean drift %.2f m"%[speed,stayed,arrivals,drift/maxi(1,arrivals)])


# A stalled winch must not store excess momentum or drag the body through
# timber. Catch the underside, steer past the lip and climb on the same line.
func winch(index: int, grip: Vector3):
	var peak := .0
	var debt := .0
	var contacts := 0
	var forward := Vector3.FORWARD if index == 0 else Vector3.BACK
	for i in range(-6,7):
		var entry := Vector3(.13 + i * .037, -4.26, -forward.z * 22.42)
		runner.spawn(entry)
		runner.launch_hook(grip)
		runner.velocity = Vector3.UP * 13.
		for tick in 72:
			runner.step(DT,forward,false,Vector3.ZERO,-1.)
			contacts += runner.get_slide_collision_count()
			peak = maxf(peak,runner.velocity.length())
			debt = maxf(debt,runner.chest().distance_to(runner.anchor)-runner.rope_length)
		if runner.position.y < 1.2 or runner.get_slide_collision_count()>0:
			fail_case(index,"winch failed to clear the ledge at "+str(entry))
	print("Porch ", index, "  blocked reel at 13 positions  contacts ", contacts,
		"  peak %.2f m/s  stretch %.4f m" % [peak,debt])
	if contacts<13 or peak>24. or debt>.01:
		fail_case(index, "winch against the ledge")


func fly_under():
	for x: float in [-1., .0, 1.]:
		for dir: float in [-1., 1.]:
			runner.spawn(Vector3(x,-3.4,-9.*dir))
			runner.velocity = Vector3(.0,5.,24.*dir)
			for tick in 45:
				runner.step(DT,Vector3.ZERO,false,Vector3.ZERO,.0)
				if runner.get_slide_collision_count()>0:
					fail_case(2, "snagged under the fork")
					break


# Coast past the bell after a long second swing, then jump back from rest.
func overshoot():
	for x: float in [-2., .6]:
		runner.spawn(Vector3(x,2.67,-28.2))
		runner.velocity = Vector3(.33,-8.06,-14.96)
		for tick in 40:
			runner.step(DT, Vector3.ZERO, false, Vector3.ZERO, .0)
		if not runner.grounded or runner.position.distance_to(Vector3(x,1.5,-31.5)) > 1.6:
			fail_case(1, "missed the bough beyond the bell")
			continue
		for tick in 90:
			var steer := Vector3.BACK if tick < 22 else Vector3.ZERO
			runner.step(DT, steer, tick == 0, Vector3.ZERO, .0)
		if not runner.grounded or runner.position.distance_to(Vector3(x,0,-24)) > 2.8:
			fail_case(1, "could not jump back onto the blue porch")


func check():
	# Isolate the forest so huts and chests cannot block radial walks.
	var forest := Grove.Forest.new()
	root.add_child(forest)
	var anchors: Array[Vector3] = []
	forest.build(anchors,8219)
	root.add_child(runner)
	await physics_frame
	await physics_frame
	winch(0, anchors[3])
	winch(1, anchors[16])
	fly_under()
	overshoot()
	landing_control()
	for i in Grove.STATIONS.size():
		var count := approaches
		for j in 24:
			var ray := Vector3.FORWARD.rotated(Vector3.UP, TAU * j / 24.)
			if j % 3 == 0:
				walk(i, ray)
			approach(i, ray)
		if approaches - count < 15:
			fail_case(i, "too few clear approaches")
		await physics_frame
	forest.free()
	var grove := Grove.new()
	root.add_child(grove)
	await physics_frame
	await physics_frame
	runner.player_controlled = true
	for speed: float in [12.,18.,25.]:
		landing_sweep(speed)
	print("Forest  ", approaches, " approaches  ", walks, " top crossings  ", failures, " failures")
	grove.free()
	runner.free()
	quit(1 if failures else 0)
