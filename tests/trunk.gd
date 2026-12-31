extends "./traversal.gd"

var previous_turn := Quaternion.IDENTITY
var previous_center := Vector2.ZERO
var nudge := "--nudge" in args
var target_yaw := .0


func _play():
	route = "attack"
	root.size = Vector2i(960,960) if "--square" in args else Vector2i(960,540)
	await super._play()


func _input_tick(f: int):
	if f==413:
		pad.move(Vector2(deg_to_rad(-4.)/Canopy.Controller.RADIANS_PER_PIXEL,.0))
	if f==488:
		pad.move(Vector2(deg_to_rad(-20.)/Canopy.Controller.RADIANS_PER_PIXEL,.0))
	if nudge and f==547:
		var cam := world.camera
		target_yaw = cam.rotation.y-cam._lead_angle-Canopy.Controller.RADIANS_PER_PIXEL
		pad.move(Vector2.RIGHT)
	super._input_tick(f-15 if f>=455 else f)


func _observe(f: int):
	super._observe(f-15 if f>=455 else f)
	var run := world.session
	match f:
		487: target_yaw = run._heading()+deg_to_rad(20.)
		488: _check(absf(angle_difference(target_yaw,run._heading()))<.001,"missed the 20° turn")
		514: _check(not hero.hooked,"early high cast")
		515:
			_check(hero.hooked and run.quick_hook and run.quick_key==KEY_F,"missed the high cast at tick 515")
			held_pivot = hero.swing_pivot
		585: _check(first_wall>515,"missed the trunk in the first 70 ticks of the hooked turn")
	if not failed and f>=488:
		var expected := Basis(Vector3.UP,run._heading()).x if f<504 else Vector3.ZERO
		_check(run.held_movement().distance_to(expected)<.001,"unexpected steering at tick %d"%f)
	if failed or f<514:
		return
	var cam := world.camera
	var center := cam.unproject_position(hero.chest())/root.get_visible_rect().size
	if nudge and f==547:
		var yaw := cam.rotation.y-cam._lead_angle
		_check(absf(angle_difference(yaw,target_yaw))<.0001,"one pixel of immediate manual aim")
	if f>=515:
		_check(hero.hooked and hero.swing_pivot==held_pivot,"lost the high anchor at %d"%f)
		_check(cam.hero_visible and cam.is_position_in_frustum(hero.chest())
				and world.session._view_ray(cam.position,hero.chest()).is_empty(),"lost the climber at %d"%f)
		_check(cam.position.distance_to(last_eye)<1.1 and previous_turn.angle_to(cam.quaternion)<deg_to_rad(6.)
				and center.distance_to(previous_center)<.15,"camera cut around the trunk at %d"%f)
	previous_turn = cam.quaternion
	previous_center = center
