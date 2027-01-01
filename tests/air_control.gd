extends SceneTree

const Climber := preload("res://scripts/climber.gd")
const DT := 1./60.
var hero := Climber.new()
var checks := 0
var failures := 0


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("Air control failed: %s at velocity %s" % [label,hero.velocity])


func fall(v: Vector3):
	hero.spawn(Vector3.ZERO)
	hero._coyote_time = .0
	hero.velocity = v


func fly(frames: int, wish := Vector3.ZERO, held := false):
	for tick in frames:
		var jump := hero.jump_input(DT,false,false,held)
		hero.player_step(DT,wish,Vector2.ZERO,jump,Vector3.ZERO,.0)


func jump_step(pressed := true, held := false):
	var request := hero.jump_input(DT,pressed,held)
	hero.player_step(DT,Vector3.ZERO,Vector2.ZERO,request,Vector3.ZERO,.0)


func running_jump(speed: float):
	hero.spawn(Vector3.DOWN*.03)
	hero.grounded = true
	hero.velocity = Vector3.RIGHT*speed
	jump_step()


func jump_range():
	hero.tuning.air_speed = 1.75
	for height in [2.,3.25,4.]:
		for distance in [8.,9.,10.5,14.]:
			hero.tuning.jump_height = height
			hero.tuning.jump_distance = distance
			running_jump(hero.run_speed)
			var peak := .0
			var last := hero.position
			for tick in 76:
				last = hero.position
				peak = maxf(peak,last.y)
				fly(1,Vector3.RIGHT)
				if hero.position.y<=.0:
					break
			var across := last.lerp(hero.position,inverse_lerp(last.y,hero.position.y,.0))
			expect(absf(peak-height)<.01,"reach the selected peak at distance "+str(distance))
			expect(absf(across.x-distance)<.01,"return to launch height at the selected distance")
			expect(hero.jump_gravity==hero.GRAVITY and hero._air_jump,"coast off the edge with normal gravity and an air jump")
		running_jump(.0)
		expect(is_equal_approx(hero.velocity.y,hero.JUMP_SPEED-hero.GRAVITY*DT),"preserve a standing jump")
	running_jump(hero.run_speed*.65-.001)
	fly(48,Vector3.RIGHT)
	var slow := hero.position
	running_jump(hero.run_speed*.65+.001)
	fly(48,Vector3.RIGHT)
	expect(hero.position.distance_to(slow)<.01,"blend smoothly from a jog at maximum air speed")
	hero.tuning.reset()
	hero.tuning.air_speed = 1.75
	running_jump(hero.run_speed)
	fly(20,Vector3.RIGHT,true)
	var predicted := hero.position.y+hero.velocity.y*.2-hero.gravity_drop(.2)
	fly(12,Vector3.RIGHT,true)
	expect(absf(hero.position.y-predicted)<.08,"predict the transition from the running arc to a glide")
	expect(hero.air_braking and is_equal_approx(hero.velocity.x,hero.run_speed),"braking cannot accelerate the running jump")
	expect(hero.velocity.y==-hero.tuning.brake_fall and is_zero_approx(hero.gravity_drop(.25)),
			"strike warnings respect the glide speed through the end of the running arc")
	fly(16,Vector3.RIGHT,true)
	expect(is_zero_approx(hero.gravity_drop(.25)),"the warning stays steady once the running arc has ended")
	hero.tuning.reset()
	running_jump(hero.run_speed)
	hero.tuning.jump_distance = 14.
	hero.tuning.jump_height = 2.
	fly(22)
	expect(absf(hero.position.y-3.25)<.01,"keep the original arc after a midair settings change")
	jump_step()
	expect(not hero._air_jump and is_equal_approx(hero.velocity.y,hero.JUMP_SPEED-hero.GRAVITY*DT),
			"air jump uses its own impulse and gravity")
	hero.tuning.jump_height = 4.
	hero.tuning.jump_distance = 8.
	running_jump(hero.run_speed)
	jump_step()
	expect(not hero._air_jump and hero.velocity.y>13. and hero.velocity.y<14.,
			"early air jump gives the normal boost without inheriting the short jump's gravity")
	running_jump(hero.run_speed)
	hero.launch_hook(hero.chest()+Vector3(14,0,0))
	expect(hero.jump_gravity==hero.GRAVITY and hero.hooked and hero.velocity.y<13.,
			"the line takes the load from a running jump")
	running_jump(hero.run_speed)
	hero.player_step(DT,Vector3.ZERO,Vector2.ZERO,false,Vector3.FORWARD,.0)
	expect(hero.jump_gravity==hero.GRAVITY and hero.dash_cooldown>.0 and hero.velocity.y<13.,
			"dash interrupts the running arc without adding height")
	hero.spawn(Vector3.ZERO)
	hero.grounded = true
	hero.velocity = Vector3.RIGHT*hero.run_speed
	hero.player_step(DT,Vector3.RIGHT,Vector2.ZERO,true,Vector3.RIGHT,.0)
	expect(hero.dash_cooldown>.0 and is_equal_approx(hero.velocity.y,hero.JUMP_SPEED-hero.GRAVITY*DT),
			"jump and dash together use ordinary lift")
	hero.tuning.reset()


func glancing_jump():
	var wall := StaticBody3D.new()
	var hitbox := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1,12,48)
	hitbox.shape = box
	wall.add_child(hitbox)
	wall.position = Vector3(1.6,3,0)
	wall.set_meta(&"bark",true)
	root.add_child(wall)
	await physics_frame
	var along := Vector3(.18,0,-1).normalized()
	hero.spawn(Vector3.ZERO)
	hero.grounded = true
	hero.velocity = along*hero.run_speed
	jump_step()
	for tick in 34:
		fly(1,along)
		if hero._plant_left>DT:
			break
	expect(hero._plant_left>DT and hero.grip.mode==Climber.SurfaceGrip.Mode.FREE,"slide past the trunk at a shallow angle")
	jump_step()
	expect(hero.velocity.x< -7. and hero._air_jump and hero.jump_gravity==hero.GRAVITY,
			"wall jump after a running jump restores normal gravity and preserves the air jump")
	wall.free()


func jump_chain():
	var events: Array[int] = []
	var record := func(kind: int): events.append(kind)
	hero.launched.connect(record)
	fall(Vector3(22.,-7.,0.))
	fly(1,Vector3.ZERO,true)
	expect(hero.air_braking and hero._air_jump and hero.velocity.y<.0,
			"independent brake takes effect on the first step without jumping")
	jump_step(true,true)
	expect(hero.velocity.y>10. and hero.velocity.x>21. and not hero._air_jump and not hero.air_braking,
			"air jump lifts on press while keeping forward momentum")
	for i in 13:
		jump_step(false,true)
	expect(hero.air_braking and hero.velocity.y>5. and events==[Climber.Jump.AIR],
			"keeping jump held transitions into a glide without another impulse")
	fly(1)
	jump_step()
	expect(hero.velocity.y<6. and hero._jump_buffer>.0,"a spent press only buffers a landing")
	hero.launch_hook(hero.chest()+Vector3(0,12,-10))
	expect(hero._air_jump and hero._jump_buffer==.0,"catch cancels an old buffer and refills once")
	hero.jump_from_rope()
	fly(8)
	jump_step()
	expect(hero.velocity.y>10. and not hero._air_jump and events==[Climber.Jump.AIR,Climber.Jump.ROPE,Climber.Jump.AIR],
			"jumping off the rope keeps the renewed jump for the next press")
	fly(1)
	hero.launch_hook(hero.chest()+Vector3(0,12,-10))
	hero.let_go()
	fly(18)
	jump_step()
	expect(hero.velocity.y>10. and not hero._air_jump and events.size()==4,
			"letting go without jumping still grants one new press")
	hero.launched.disconnect(record)


func steering():
	fall(Vector3.DOWN*hero.SPEED_LIMIT)
	fly(15,Vector3.RIGHT)
	expect(absf(hero.velocity.x-hero.run_speed)<.15 and hero.velocity.y< -39.,
			"reach running speed even during a terminal fall")
	fly(29,Vector3.LEFT)
	expect(absf(hero.velocity.x+hero.run_speed)<.15,"reverse direction in under half a second")
	fall(Vector3(24,-5,0))
	fly(8)
	fly(8,Vector3.RIGHT)
	expect(absf(hero.velocity.x-24.)<.01,"coast and keep a dash while steering along it")
	fly(32,Vector3.FORWARD*.5)
	expect(absf(hero.velocity.x)<.01 and absf(hero.velocity.z+6.)<.01,
			"a partial stick cancels sideways drift and sets a slower speed")


func corrections():
	for speed: float in [12.,18.,25.]:
		fall(Vector3.FORWARD*speed)
		var largest := .0
		for tick in 12:
			var before := hero.velocity.slide(Vector3.UP)
			fly(1,Vector3.RIGHT)
			var after := hero.velocity.slide(Vector3.UP)
			largest = maxf(largest,rad_to_deg(before.angle_to(after)))
			expect(absf(after.length()-speed)<.01,"redirect earned speed without pumping")
		var exit := hero.velocity.slide(Vector3.UP)
		expect(exit.x>.85*speed and largest<=7.51,"take a deliberate turn without snapping")
		fly(12)
		expect(hero.velocity.slide(Vector3.UP).distance_to(exit)<.01,"coast after a cut")
		fall(Vector3.FORWARD*speed)
		var farthest := .0
		for tick in 30:
			fly(1,Vector3.BACK)
			farthest = maxf(farthest,-hero.position.z)
		var ordinary := speed*speed/(2.*hero.tuning.air_accel)
		expect(farthest<ordinary*.85 and hero.velocity.z>0.,"brake before running back")
	for side in [-1.,1.]:
		fall(Vector3(side*5.2,7.75,-18.))
		fly(1,Vector3.FORWARD)
		expect(absf(hero.velocity.z+18.)<.01,"keep the approach pace while rising")
		fly(30)
		fly(12,Vector3.FORWARD)
		expect(hero.velocity.slide(Vector3.UP).distance_to(Vector3.FORWARD*18.)<.01,
				"remove drift without overshooting the landing")
	fall(Vector3.FORWARD*25.)
	var aim := Vector3.FORWARD.rotated(Vector3.UP,.3)
	fly(12,aim*.5)
	var aimed := hero.velocity.slide(Vector3.UP)
	expect(aimed.length()>18. and aimed.normalized().dot(aim)>.999,"short half-stick correction")
	fly(24,aim*.5)
	expect(hero.velocity.slide(Vector3.UP).distance_to(aim*6.)<.01,"sustain partial input to slow")


func trim_response():
	for speed in [12.,18.,25.]:
		for degrees in [5.,10.,15.]:
			var prior := .0
			var heading := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(degrees))
			var entry := Vector3(.0,-4.,-speed)
			var drop := .0
			for i in range(100,201):
				var v := hero.flight_velocity(entry,heading*(i/200.),DT,false,false)
				var pace := v.slide(Vector3.UP).length()
				drop = maxf(drop,prior-pace)
				prior = maxf(prior,pace)
			expect(drop<.0001,"smooth trim at %d m/s and %d degrees"%[speed,degrees])


func braking():
	fall(Vector3.DOWN*hero.SPEED_LIMIT)
	fly(60,Vector3.RIGHT,true)
	var y := hero.position.y
	fly(60,Vector3.LEFT,true)
	expect(absf(y-hero.position.y-5.)<.02 and absf(hero.velocity.x+hero.run_speed)<.01,
			"glide down five metres in one second while reversing at full speed")
	fly(30)
	expect(not hero.air_braking and hero.velocity.y< -15. and absf(hero.air_brake_left-28.5)<.001,
			"restore gravity and recharge after release")
	hero.tuning.brake_capacity = 5.
	hero.sync_brake_capacity()
	expect(absf(hero.air_brake_left-4.75)<.001,"preserve charge fraction on a live change")
	hero.tuning.brake_recharge = 3.
	fly(5)
	expect(is_equal_approx(hero.air_brake_left,5.),"limit recharge to tuned capacity")
	hero.tuning.brake_recharge = .25
	fly(300,Vector3.ZERO,true)
	fly(60,Vector3.ZERO,true)
	expect(not hero.air_braking and absf(hero.air_brake_left-.25)<.001,
			"exhausted brake recharges at the tuned rate without pulsing")
	hero.launch_hook(hero.chest()+Vector3.UP*14.)
	fly(3,Vector3.ZERO,true)
	hero.jump_from_rope()
	fly(3,Vector3.ZERO,true)
	expect(not hero.air_braking and hero.air_brake_left>.25,"held brake stays spent across a grapple")
	fly(1)
	fly(1,Vector3.ZERO,true)
	expect(hero.air_braking,"release and press to spend the new charge")


func tuning():
	hero.tuning.brake_drag = .0
	hero.tuning.air_accel = 20.
	fall(Vector3(18,-4,0))
	fly(50,Vector3.ZERO,true)
	expect(absf(hero.velocity.x-18.)<.01,"disable horizontal drag")
	fly(30,Vector3.LEFT,true)
	expect(absf(hero.velocity.x-8.)<.01,"air acceleration applies during a glide")
	hero.tuning.brake_drag = 6.
	for speed: float in [.5,1.75]:
		for sink: float in [2.,12.]:
			hero.tuning.air_speed = speed
			hero.tuning.brake_fall = sink
			fall(Vector3.DOWN*hero.SPEED_LIMIT)
			fly(100,Vector3.FORWARD,true)
			expect(absf(hero.velocity.y+sink)<.01 and absf(hero.velocity.z+hero.run_speed*speed)<.01,
					"configured run and glide speed at maximum drag")
	var runner := Climber.new()
	var wish := Vector3.RIGHT
	var baseline := runner.flight_velocity(Vector3.ZERO,wish,DT,false,false)
	expect(is_equal_approx(baseline.x,20.*DT) and baseline==hero.flight_velocity(Vector3.ZERO,wish,DT,true,false),
			"preserve bot and normal rope handling")
	runner.free()


func angled_landings():
	var grove := preload("res://scripts/forest.gd").new()
	root.add_child(grove)
	var anchors: Array[Vector3] = []
	grove.build(anchors,8219)
	await physics_frame
	for route in [
		[Vector3(2.576008,4.717427,-2.343076),Vector3(10.82702,-7.75766,-8.141657),Vector3(.371238,0,-.928538),14],
		[Vector3(-1.024415,4.877003,.63799),Vector3(9.573121,-16.63656,3.854589),Vector3(.318053,0,.948073),13],
		[Vector3(.666034,-3.165626,-12.66975),Vector3(-1.194537,-15.28052,-12.8695),Vector3(.498131,0,-.867102),13],
	]:
		hero.spawn(route[0])
		hero.velocity = route[1]
		hero.air_time = .3
		hero._coyote_time = .0
		var touch := -1
		for tick in 55:
			fly(1,route[2] if touch<0 or tick-touch<=route[3] else Vector3.ZERO)
			if touch<0 and hero.grounded:
				touch = tick
			if touch>=0 and not hero.grounded:
				break
		expect(touch>=0 and hero.grounded,"plant on the turn from "+str(route[0]))
	grove.free()


func dive():
	var start := Vector3(12,5,0)
	fall(start)
	fly(12)
	var rise := hero.velocity
	fly(35)
	var falling := hero.velocity
	fall(start)
	hero.dive_held = true
	fly(12)
	expect(hero.velocity.is_equal_approx(rise) and not hero.diving,"dive preserves takeoff")
	var path := preload("res://scripts/swing_path.gd").predict(hero)
	fly(35)
	expect(hero.diving and hero.velocity.y<falling.y-6. and is_equal_approx(hero.velocity.x,start.x),
			"pick up speed in a dive without sacrificing forward travel")
	fly(1)
	expect(hero.chest().distance_to(path.points[12])<.02,"dive preview follows the turn at the apex")
	var down := hero.velocity.y
	hero.dive_held = false
	fly(1)
	expect(not hero.diving and is_equal_approx(hero.velocity.y,down-Climber.GRAVITY*DT),
			"release preserves momentum")
	hero.dive_held = true
	fly(10,Vector3.FORWARD,true)
	expect(not hero.diving and hero.air_braking and hero.velocity.y>down and hero.velocity.z<-.5,
			"brake and steer out of a dive")
	fly(8)
	hero.launch_hook(hero.chest()+Vector3(0,14,-10))
	fly(3)
	expect(hero.hooked and not hero.diving and hero._air_jump,"swing out of a dive")
	fall(Vector3.DOWN*10.)
	expect(not hero.diving,"spawn clears dive")


func play():
	hero.player_controlled = true
	root.add_child(hero)
	await physics_frame
	await angled_landings()
	dive()
	jump_range()
	await glancing_jump()
	jump_chain()
	steering()
	corrections()
	trim_response()
	braking()
	tuning()
	print("Air control  ",checks," checks  ",failures," failures")
	quit(1 if failures else 0)
