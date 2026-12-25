extends "./traversal.gd"
## A later sideways dash and high catch brush a shoot on the inside of the turn.

var previous_turn := Quaternion.IDENTITY
var previous_center := Vector2.ZERO
var nudge := "--nudge" in args
var target_yaw := .0


func _play():
	route = "attack"
	root.size = Vector2i(960,960) if "--square" in args else Vector2i(960,540)
	await super._play()


func _input_tick(f: int):
	if f==488:
		pad.move(Vector2(deg_to_rad(-20.)/Canopy.Controller.RADIANS_PER_PIXEL,.0))
	if nudge and f==547:
		var cam := world.camera
		target_yaw = cam.rotation.y-cam._lead_angle-Canopy.Controller.RADIANS_PER_PIXEL
		pad.move(Vector2.RIGHT)
	super._input_tick(f-15 if f>=455 else f)


func _observe(f: int):
	super._observe(f-15 if f>=455 else f)
	if failed or f<514:
		return
	var cam := world.camera
	var center := cam.unproject_position(hero.chest())/root.get_visible_rect().size
	if nudge and f==547:
		var yaw := cam.rotation.y-cam._lead_angle
		_check(absf(angle_difference(yaw,target_yaw))<.0001,"one pixel of immediate manual aim")
	if f>=515:
		_check(hero.hooked and cam.hero_visible and cam.is_position_in_frustum(hero.chest())
				and world.session._view_ray(cam.position,hero.chest()).is_empty(),"lost the climber at %d"%f)
		_check(cam.position.distance_to(last_eye)<1.1 and previous_turn.angle_to(cam.quaternion)<deg_to_rad(6.)
				and center.distance_to(previous_center)<.15,"camera cut around the trunk at %d"%f)
	previous_turn = cam.quaternion
	previous_center = center
