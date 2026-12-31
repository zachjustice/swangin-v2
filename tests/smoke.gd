extends SceneTree

const Grove := preload("res://scripts/grove.gd")
const Climber := preload("res://scripts/climber.gd")
const STEPS := 420
var failures := 0


func _initialize():
	check.call_deferred()


func expect(valid: bool, reason: String):
	if not valid:
		push_error(reason)
		failures += 1


func check():
	var grove := Grove.new()
	root.add_child(grove)
	var air := grove.air
	await physics_frame
	await physics_frame
	check_layout(grove)
	expect(air.birds.size()==6,"Six kites in the valley")
	expect(grove.outposts.lamps.size()==2 and grove.outposts.banners.size()==2,"Two lit porches")
	expect(grove.outposts.huts.size()==1, "One trailhead")
	expect(grove.ridge.tower.get_child_count()>0,"Lookout on the ridge")
	check_lighting(grove.valley)
	var state := grove.get_world_3d().direct_space_state
	check_canopy(grove, state)
	var clearance := INF
	var space := PhysicsShapeQueryParameters3D.new()
	var wings := SphereShape3D.new()
	wings.radius = 1.4
	space.shape = wings
	space.collision_mask = 1
	for j in air.birds.size():
		var wing := air.birds[j]
		var strikes := 0
		var approach := INF
		for k in STEPS:
			var u := wing.path.get_baked_length()*k/STEPS
			var a := air._arc(wing.path,u)+Vector3.UP*wing.lift
			var b := air._arc(wing.path,u+.9)+Vector3.UP*wing.lift
			var ray := PhysicsRayQueryParameters3D.create(a,b,1)
			space.transform.origin = a
			if state.intersect_ray(ray) or state.intersect_shape(space,1):
				strikes += 1
			var ground := grove.ridge.basin.global_position.y + grove.ridge.basin._surface(Vector2(a.x,a.z)).x
			approach = minf(approach,a.y-ground)
		clearance = minf(approach,clearance)
		expect(strikes==0,"Kite %d hits an oak at %d points"%[j,strikes])
		expect(approach>11.,"Kite %d crosses the lower forest"%j)
	for i in 4:
		grove.valley.set_light(i,true)
		await physics_frame
		var weather: Vector3 = grove.valley.LIGHT[i][8]
		var sky := grove.valley.sky
		expect(sky.get_shader_parameter("light")==weather,"Probe follows the weather")
		var beam: Vector3 = sky.get_shader_parameter("sun")
		expect(beam.is_equal_approx(grove.valley.sun.global_basis.z),"Sky and shadows share a sun")
		expect(weather==grove.ridge.basin.rapids.get_shader_parameter("light"),"River lighting")
		var weight: float = grove.outposts.finish.get_shader_parameter("dusk")
		expect(is_equal_approx(weight,weather.x*.42+weather.y),"Lantern light")
		expect(wing_transforms_finite(air),"Kite transforms")
	print("Grove smoke test. %d flight samples, %.2f m minimum terrain clearance, %d failures." %
		[air.birds.size()*STEPS,clearance,failures])
	quit(1 if failures else 0)


func check_layout(grove: Grove):
	expect(grove.forest.get_child_count()==12 and grove.spawn_points.size()==15,"Twelve oaks and fifteen landings")
	var diameter: Array[float] = []
	var rim := 0
	for i in Grove.TRUNKS.size():
		var oak: Vector3 = Grove.TRUNKS[i]
		if absf(oak.z)<1.:
			diameter.append(oak.x)
		if absf(oak.length()-58.)<3.:
			rim += 1
		for j in i:
			expect(oak.distance_to(Grove.TRUNKS[j])>26.,"Swing space between trees %d and %d"%[i,j])
	diameter.sort()
	expect(rim==8 and diameter.size()==4,"Eight perimeter trees and four trunks across the centre")
	for i in range(1,diameter.size()):
		expect(diameter[i]-diameter[i-1]>=30.,"Clear channel across the diameter")


func check_lighting(valley: Grove.Valley):
	var env := valley.environment
	expect(env.ambient_light_source==Environment.AMBIENT_SOURCE_SKY and env.ambient_light_sky_contribution>0.,
			"Sky supplies diffuse light")
	expect(env.reflected_light_source==Environment.REFLECTION_SOURCE_SKY and env.sky.sky_material==valley.sky,
			"Sky supplies offscreen reflections")
	for parameter in ["high_sun","low_sun"]:
		var probe := valley.sky.get_shader_parameter(parameter) as Texture2D
		expect(probe!=null and probe.get_width()==2*probe.get_height(),"Panorama for "+parameter)
	expect(valley.sun.shadow_enabled and valley.sun.shadow_contact_shadows_allow
			and ProjectSettings.get_setting("rendering/lights_and_shadows/contact_shadow/enabled"),
			"Sunlight reaches small contact shadows")
	var maps := load(ProjectSettings.get_setting("shader_globals/surface_maps").value) as TextureLayered
	expect(maps!=null and maps.get_layers()==8 and maps.has_mipmaps(),"Mipmapped surface maps")


func check_canopy(grove: Grove, state: PhysicsDirectSpaceState3D):
	expect(grove.anchors.size()>=32, "Bark catches across both gaps and the central fork")
	for i in grove.anchors.size():
		var point := grove.anchors[i]
		var support := state.intersect_ray(PhysicsRayQueryParameters3D.create(
				point-Vector3.UP*.14,point+Vector3.UP*.14,1))
		expect(support and support.position.distance_to(point)<.015 and support.shape==0
				and support.collider.has_meta(&"bark"),"Bark at anchor %d"%i)

	var climber := Climber.new()
	root.add_child(climber)
	for route in [[0,3,2,70],[1,16,2,68],[4,3,2,70],[5,16,2,70],[2,3,0,58],[3,16,1,80]]:
		var target_anchor := grove.anchors[route[1]]
		var shelf: Vector3 = Grove.STATIONS[route[2]]
		var release: int = route[3]
		climber.spawn(Grove.STATIONS[route[0]])
		for frame in 5:
			climber.step(1./60.,Vector3.ZERO,false,Vector3.ZERO,.0)
		var eye := climber.chest()
		var hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(
				eye,target_anchor+eye.direction_to(target_anchor)*.14,1))
		expect(hit and hit.position.distance_to(target_anchor)<.8 and hit.shape==0
				and hit.collider.has_meta(&"bark"),"Reach anchor %d from start %d"%[route[1],route[0]])
		climber.launch_hook(target_anchor)
		for tick in 200:
			if tick==release:
				climber.let_go()
			var aim := shelf-climber.position-climber.velocity*.24
			var steer := aim.slide(Vector3.UP).limit_length(1.) if tick>release-20 else Vector3.ZERO
			climber.step(1./60.,steer,false,Vector3.ZERO,-1.)
			if tick>release and climber.grounded:
				break
		expect(climber.grounded and climber.position.distance_to(shelf)<2.5,
				"Missed landing %d from %d, landed at %s"%[route[2],route[0],climber.position])
	climber.free()


func wing_transforms_finite(air: Grove.Thermal) -> bool:
	for bird in air.birds:
		if not bird.wing.transform.is_finite() or bird.wing.transform.basis.determinant() < .99:
			return false
	return true
