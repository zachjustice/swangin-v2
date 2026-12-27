extends SceneTree
## Engine turntable and physical animation checks. Run at --fixed-fps 60.
## The same script runs without a window, skipping only image readback.

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const Explorer := preload("res://scripts/explorer.gd")
const IK := preload("res://scripts/explorer_ik.gd")
const STUDIO := "res://../build/explorer/engine"
const Tether := preload("res://scripts/tether.gd")
const ALBUM := "res://../docs/review"
const FRAMES := {
	"cast":"cast",
	"cast-rear":"cast-rear",
	"expression":"emotion",
	"hang-back":"action",
}
var publish := "--publish" in OS.get_cmdline_user_args()
var lamps: Node3D
var runner := Climber.new()
var rig := Explorer.new()
var camera := Camera3D.new()
var scene := Node3D.new()
var headless := DisplayServer.get_name()=="headless"
var failed := false
var previous := Vector3.ZERO


func _initialize() -> void:
	_review.call_deferred()


func _expect(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _joint(label: StringName) -> Vector3:
	return rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(label)).origin


func _ticks(count: int) -> void:
	for k in count:
		await physics_frame
		if rig._first:
			continue
		_expect(rig.hand.is_finite() and rig.tips.size()==4,"Invalid endpoints")
		for t in rig.tips:
			_expect(t.is_finite() and t.distance_to(runner.chest())<1.5,"Unbound extremity")
		for id in rig.skeleton.get_bone_count():
			var pose := rig.skeleton.get_bone_pose(id)
			_expect(pose.is_finite() and absf(pose.basis.determinant()-1)<.001,"Malformed joint pose")
		for index in rig._face.get_blend_shape_count():
			var weight := rig._face.get_blend_shape_value(index)
			_expect(is_finite(weight) and weight>=0 and weight<=1,"Expression out of range")
		var wrist := _joint("HandR")
		if not previous.is_zero_approx():
			_expect(previous.distance_to(wrist)<.62,"Discontinuous grasp point at %.3f" %rig._clock)
		previous = wrist


func _view(angle: float, label: String, scale := 2.22, height := 1.02, elevation := .26) -> void:
	if headless:
		await process_frame
		return
	var a := deg_to_rad(angle)
	var target := runner.position+Vector3.UP*height
	var distance := 4.
	if label.begins_with("portrait"):
		target = rig.to_global(rig._frames[rig._bones.Head]*Vector3(0,.185,-.03))
		scale = .65
	if label.begins_with("hand"):
		target = rig.to_global(_joint("HandR"))+runner.transform.basis*Vector3(.0,.0,-.042)
	if label.begins_with("cast"):
		var aspect := float(root.size.x)/root.size.y
		scale = minf(scale,6.35/aspect)
		distance = 9.
		target.x += .08
		elevation = maxf(.45,scale*.5-.79)
	# Keep low shots above the studio floor in the orthographic projection.
	if elevation>0:
		elevation = maxf(elevation,scale*.5+.16-target.y)
	camera.position = target+Vector3(distance*sin(a),elevation,-distance*cos(a))
	camera.look_at(target)
	lamps.rotation.y = -a
	camera.size = scale
	camera.reset_physics_interpolation()
	await process_frame
	# Draw explicitly because macOS may skip presentation for covered windows.
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var shot := ProjectSettings.globalize_path(STUDIO).path_join(label+".png")
	_expect(image.save_png(shot)==OK,"Image write failed")
	if publish and FRAMES.has(label):
		if label.begins_with("cast"):
			var cut := maxi(0,roundi((1.-2.42/scale)*image.get_height()*.5))
			image = image.get_region(Rect2i(0,cut,image.get_width(),image.get_height()-2*cut))
		var path := ProjectSettings.globalize_path(ALBUM).path_join("explorer-%s.jpg"%FRAMES[label])
		_expect(image.save_jpg(path,.97)==OK,"Cannot save review frame "+path)


func _character(label: String, at: Vector3, subject: Actor, puppet: Explorer):
	subject.name = label
	scene.add_child(subject)
	subject.position = at
	subject.grounded = true
	subject.add_child(puppet)
	puppet.setup(subject)
	for mesh: MeshInstance3D in puppet.skeleton.get_children():
		mesh.layers = 2
	puppet.focus = at+Vector3(.38,1.71,-3.12)
	puppet.greeting = label=="Player"
	if subject is Climber and not headless:
		var line := Tether.new()
		scene.add_child(line)
		line.setup(subject,puppet)


func _lamp(at: Vector3, hue: Color, energy: float, key := false):
	var lamp := DirectionalLight3D.new()
	lamps.add_child(lamp)
	lamp.look_at_from_position(at,Vector3.ZERO)
	lamp.light_color = hue
	lamp.light_energy = energy
	lamp.shadow_enabled = key
	lamp.directional_shadow_max_distance = 12.
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.shadow_blur = 1.55
	lamp.light_angular_distance = 1.8 if key else 0.


func _studio():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STUDIO))
	if publish:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ALBUM))
	root.msaa_3d = Viewport.MSAA_4X
	var studio := WorldEnvironment.new()
	scene.add_child(studio)
	var env := Environment.new()
	studio.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("af957f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d5e0f0")
	env.ambient_light_energy = .37
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = .17
	env.ssao_intensity = 2.18
	env.ssao_light_affect = .44
	lamps = Node3D.new()
	scene.add_child(lamps)
	_lamp(Vector3(-3.,4.,-3.7),Color("ffe6cb"),2.32,true)
	_lamp(Vector3(4.,.8,-3.),Color("bfd7ff"),.45)
	_lamp(Vector3(1.8,2.,3.),Color("ffd4a5"),3.5)


func _strike_case(cue: Vector3, label: String) -> void:
	runner.strike_point = rig.to_global(cue)
	for i in 17:
		runner.strike_eta = .305-i/60.
		await _ticks(1)
	_expect(rig._strike.weight>.93,"Impact prediction not committed")
	await _view(79,label,2.33)
	if label=="strike-low":
		var toe := rig.to_local(rig.tips[3])
		_expect(toe.z<-.71 and toe.y<.39,"Boot missed the low target")
		_expect(_joint("KneeR").z<-.46 and _joint("KneeR").y>.46,"Lost the leading knee")
		_expect(_joint("BootL").y>.54,"Trailing leg stayed straight on a downward strike")
	elif label=="strike-high":
		_expect(_joint("HandR").y>1.52,"Right fist did not reach above the shoulder line")
	else:
		var span := _joint("ArmR").distance_to(_joint("HandR"))
		_expect(span<.47,"Near blow should stay bent")
	runner.strike_point = Vector3.INF
	runner.strike_eta = INF
	await _ticks(4)
	_expect(rig._strike.weight>.91,"Strike retracted before contact")
	await _ticks(14)
	_expect(rig._strike.weight==0,"Strike failed to recover")


func _review():
	# Casting at the apex can briefly align limb, pole and target exactly.
	for ray: Vector3 in [Vector3.ZERO,Vector3.UP,Vector3.RIGHT,Vector3.FORWARD]:
		var elbow := IK.bend(ray*.4,ray,.304,.258)
		_expect(is_equal_approx(elbow.length(),.304),"Upper arm collapsed at pole")
		_expect(is_equal_approx(IK.along(ray,ray).determinant(),1.),"Singular elbow frame")
		_expect(is_equal_approx(IK.handle(ray,1.).determinant(),1.),"Singular grip frame")
	root.add_child(scene)
	if not headless:
		_studio()
	scene.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.make_current()
	camera.near = .05
	var ground := StaticBody3D.new()
	scene.add_child(ground)
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = Vector3(11,.18,11)
	ground.add_child(collision)
	var plane := MeshInstance3D.new()
	plane.mesh = BoxMesh.new()
	plane.mesh.size = Vector3(270,.18,270)
	plane.material_override = StandardMaterial3D.new()
	plane.material_override.albedo_color = Color("978777")
	plane.material_override.roughness = 1.
	ground.add_child(plane)
	ground.position.y = -.09
	_character("Player",Vector3.ZERO,runner,rig)
	_expect(rig.skeleton.get_bone_count()>=38,"Skeleton incomplete")
	for shape in ["Blink","Joy","Effort","Alarm","Dazed","Left","Right","Up","Down"]:
		_expect(rig._face.find_blend_shape_by_name(shape)>=0,"Missing expression "+shape)
	await _ticks(24)
	for boot in ["BootL","BootR"]:
		_expect(absf(_joint(boot).y-.107)<.012,"Idle boot height error")
	await _view(0,"front")
	await _view(45,"smile",.75,1.56,1.31)
	await _view(90,"profile")
	await _view(128,"quarter")
	await _view(180,"rear")
	rig.focus = Vector3(.1,1.46,-3)
	await _ticks(44)
	_expect(_joint("HandL").y<1.15 and rig._joy<.16,"Menu stance should stay calm")
	await _view(4,"ready",2.2)
	await _view(-28,"expression",.65,1.71,-.16)
	_expect(_joint("HandR").y>1.15,"Shoulder strap not held")
	rig.greeting = false
	rig.focus = Vector3(1.55,5.35,-8.65)
	await _ticks(25)
	# Turn the spine before the hips without moving the capsule.
	var first_heading := rig.global_basis.z
	for angle in [32.,66.,94.,122.,146.,164.,176.]:
		runner.rotation.y = deg_to_rad(angle)
		await _ticks(1)
		var change := first_heading.angle_to(rig.global_basis.z)
		_expect(change<.57,"Instant body reversal")
		first_heading = rig.global_basis.z
	await _ticks(15)
	_expect(absf(rig.rotation.y)<.04,"Body did not follow heading")
	await _view(125,"turn",2.18)
	for angle in [146.,114.,84.,58.,32.,15.,0.]:
		runner.rotation.y = deg_to_rad(angle)
		await _ticks(1)
	await _ticks(26)
	var neutral_y := _joint("Hip").y
	for i in 24:
		runner.warn = (i+1)/24.
		await _ticks(1)
		if i==7:
			_expect(_joint("Hip").y<neutral_y-.062,"Dash tell was late")
			await _view(16,"warn-early",2.18)
	_expect(_joint("Hip").y<neutral_y-.14,"Dash windup was not loaded")
	_expect(_joint("HandR").z>.045,"Striking arm was not drawn back")
	_expect(rig._dive.weight==0.,"Grounded charge became a dive")
	await _view(27,"warn",2.13)
	await _view(84,"warn-side",2.13)
	await _view(23,"portrait-charge",.54,0,1.1)
	runner.warn = 0.
	runner.grounded = false
	runner.velocity = Vector3(0.,3.8,-24.)
	runner.position.y = .35
	for i in 10:
		runner.dash_cooldown = Actor.DASH_PERIOD-i/60.
		await _ticks(1)
	_expect(rig.hand.z<-.53,"Fist did not lead the dash")
	await _view(65,"dash",2.45)
	await _view(12,"dash-front",2.22)
	await _view(30,"portrait-strike",.57,0,.43)
	await _view(29,"hand-strike",.32,0,.31)
	await _view(102,"hand-side",.32,0,.27)
	await _view(-48,"hand-palm",.32,0,.27)
	for i in range(10,24):
		runner.dash_cooldown = Actor.DASH_PERIOD-i/60.
		await _ticks(1)
	_expect(rig._burst>.90,"Dash relaxed before contact")
	await _view(82,"dash-contact",2.39)
	await _strike_case(Vector3(.12,.13,-.65),"strike-low")
	await _strike_case(Vector3(.13,1.76,-.78),"strike-high")
	await _strike_case(Vector3(.23,1.06,-.37),"strike-near")
	runner.dash_cooldown = 0.
	runner.velocity = Vector3(0.,0.,3.)
	for i in 18:
		runner.stagger = 1.-i/18.
		await _ticks(1)
		if i==5:
			_expect(rig._face.get_blend_shape_value(rig._dazed_index)>.5,"Missing dazed expression")
			await _view(5,"stagger",1.,1.51)
			await _view(65,"stagger-side",2.29)
			await _view(-14,"portrait-stagger",.57,0,.25)
	runner.stagger = 0.
	runner.grounded = true
	runner.position.y = 0.
	runner.velocity = Vector3.ZERO
	await _ticks(26)
	runner.velocity = Vector3.FORWARD*9
	await _ticks(19)
	for i in 10:
		await _view(85,"stride%02d"%i)
		await _ticks(2)
	runner.position.y = 1.2
	runner.grounded = false
	runner.velocity = Vector3(0,8,-8)
	await _ticks(15)
	await _view(122,"jump",2.4)
	runner.launch_hook(Vector3(1.55,6.55,-6.0))
	await _ticks(22)
	_expect(rig.hand.y>runner.chest().y+.4,"Hand failed to reach toward anchor")
	await _view(-27,"joy",1.1,1.54)
	await _view(96,"swing")
	await _view(160,"swing-back")
	runner.anchor = runner.chest()+Vector3(.23,5,-.76)
	runner.rope_length = runner.anchor.distance_to(runner.chest())
	runner.velocity = Vector3(0,1,-14)
	await _ticks(30)
	var support := rig._frames[rig._bones.HandL]*(Explorer.PALM*Vector3(-1,1,1))
	var axis := rig._grasp.direction_to(rig.to_local(runner.anchor))
	var separation := rig._grasp-support
	_expect(rig._assist>.95 and separation.length()<.15,"High-load two-hand catch missed")
	_expect(separation.dot(axis)>.065,"The upper hand should be above the support hand")
	_expect(separation.slide(axis).length()<.035,"Lower grip missed the rope")
	await _view(74,"hang",2.25,1.12)
	await _view(145,"hang-back",2.25,1.12,.46)
	await _view(45,"hand-grip",.42,0,.34)
	await _view(143,"hand-grip-back",.42,0,.21)
	# Swing the trailing leg through, then release the off hand as the line unloads.
	var leading := _joint("BootR")
	var launch := runner.anchor
	for i in 16:
		var t := (i+1)/16.
		runner.anchor = launch.lerp(runner.chest()+Vector3(.22,4.1,5.04),t)
		runner.rope_length = runner.anchor.distance_to(runner.chest())
		runner.velocity = Vector3(0,1,-14).lerp(Vector3(0,4,-3),t)
		await _ticks(1)
	await _ticks(8)
	_expect(_joint("BootL").z<_joint("BootR").z-.25,"Knees did not trade lead through the arc")
	_expect(rig._assist<.1,"Off hand held a slack line")
	await _view(105,"rebound",2.27)
	var rear := Vector3(-.03,.05,1.).normalized()
	var opened := IK.clear_temple(rear,1.,0.)
	_expect(opened.x>.15 and opened.angle_to(rear)<.28,"Rear grip missed the shoulder")
	_expect(IK.clear_temple(rear,.0,.0)==rear,"Widened the cast before the release")
	_expect(IK.clear_temple(rear,1.,1.)==rear,"Split the loaded grip")
	runner.hooked = false
	runner.velocity = Vector3(0,-10,-6)
	await _ticks(25)
	_expect(_joint("BootR").distance_to(leading)>.12,"Release pose never advanced")
	await _view(55,"glide")
	runner.position.y = .42
	await _ticks(6)
	_expect(rig._preplant>.5,"Failed to reach for approaching ground")
	await _view(68,"reach")
	runner.position.y = 0
	runner.velocity = Vector3.FORWARD*2.82
	runner.grounded = true
	await _ticks(1)
	var planted := rig.to_global(_joint("BootR"))
	for i in 4:
		runner.position += runner.velocity/60.
		await _ticks(1)
	var slip := (planted-rig.to_global(_joint("BootR"))).slide(Vector3.UP)
	_expect(slip.length()<.077,"Lead boot slid during weight transfer")
	runner.velocity = Vector3.ZERO
	await _ticks(1)
	_expect(rig._land<-.06,"Landing did not absorb momentum")
	await _view(55,"plant")
	await _ticks(33)
	# An early cast should interrupt a planted pose and prompt a reaction.
	runner.launch_hook(Vector3(1.55,5.35,-8.65))
	runner.grounded = false
	await _ticks(11)
	runner.hooked = false
	runner.released = true
	runner.good_release = false
	await _ticks(14)
	_expect(rig._alarm>.8,"Missing release reaction")
	await _view(0,"startle",1.01,1.41)
	await _view(50,"flail",2.4)
	runner.tumble(Vector3(.2,4,-9))
	await _ticks(23)
	_expect(runner.ragdoll_active and rig._ko.bodies.size()==13,"Physical tumble not started")
	await _view(145,"tumble",2.6)
	for i in 70:
		await _ticks(1)
		for body: RigidBody3D in rig._ko.bodies.values():
			var stable := body.global_transform.is_finite() and body.linear_velocity.length()<45.
			_expect(stable,"Unstable ragdoll")
		if i==21:
			await _view(47,"bounce",2.54)
	runner.spawn(Vector3.ZERO)
	runner.position = Vector3.ZERO
	runner.grounded = true
	runner.rotation.y = 0
	previous = Vector3.ZERO
	await _ticks(7)
	_expect(not runner.ragdoll_active and rig._ko==null,"Ragdoll persisted after respawn")
	await _view(-24,"respawn",2.15)
	await _ticks(8)
	_expect(rig._fall==0 and not rig.hand.is_zero_approx(),"Respawn failed")
	rig.celebrating = true
	rig.focus = Vector3(0,1.5,-3)
	await _ticks(44)
	_expect(rig._joy>.64 and _joint("HandR").y>1.91,"Salute did not lift")
	var raised := _joint("ClavicleR").y
	await _view(-10,"cheer",2.45,1.1)
	await _view(-27,"portrait-win",.56,0,.38)
	await _ticks(47)
	_expect(_joint("ClavicleR").y<raised-.054,"Shoulders did not relax")
	rig.celebrating = false
	rig.greeting = true
	rig.focus = Vector3(-.62,1.68,-4.)
	runner.rotation.y = -.11
	var friends:Array[Explorer]=[]
	for i in 3:
		var ally := Explorer.new()
		friends.append(ally)
		_character(["Sunny","Plum","Mint"][i],Vector3([-1.15,2.29,1.24][i],0,0),Climber.new(),ally)
		ally.focus = Vector3(.57,1.72,-4.)
		ally.actor.rotation.y = [-.15,.07,.16][i]
	# Include the alternate ranger in the studio lineup.
	var panda := Explorer.new()
	_character("Panda",Vector3(-2.32,0,0),Climber.new(),panda)
	panda.set_species("panda")
	friends.append(panda)
	await _ticks(55)
	await _view(0,"cast",3.75)
	await _view(-34,"cast-quarter",3.44)
	await _view(180,"cast-rear",3.75)
	var distinct_meshes := {}
	var animals := {}
	var cast := friends.duplicate()
	cast.append(rig)
	for look: Explorer in cast:
		var skin: MeshInstance3D = look.skeleton.get_node("Explorer")
		distinct_meshes[skin.mesh] = true
		animals[look._animal.mesh] = look.species
		_expect(look.skeleton.find_bone("ThumbR")>=0,"Missing articulated thumb")
		_expect(look.skeleton.get_bone_parent(look._bones.Tail)==look._bones.Hip,"Tail root detached")
		_expect(look.skeleton.get_bone_parent(look._bones.Tip)==look._bones.Brush,"Brush tip detached")
		for ear in ["EarL", "EarR"]:
			_expect(look.skeleton.get_bone_parent(look._bones[ear])==look._bones.Head,"Ear detached")
	_expect(distinct_meshes.size()==4,"Rival meshes were not all selected")
	_expect(animals.size()==5,"Expected five animal meshes")
	for species in Explorer.MODELS:
		_expect(species in animals.values(), "Missing animal "+species)
	var build: Array[float] = []
	for hero: Explorer in [rig,friends[0],friends[1],friends[2]]:
		var bone := hero.skeleton.find_bone("ArmR")
		build.append(hero.skeleton.get_bone_global_rest(bone).origin.x)
	_expect(build[2]<build[0] and build[0]<build[1] and build[1]<build[3],"Cast proportions lost")
	var iris := friends[1].skeleton
	var wrist := iris.get_bone_global_pose(iris.find_bone("HandR")).origin
	_expect(wrist.y>1.05 and wrist.x>.13,"Iris lost her resting hand pose")
	rig.greeting = false
	for hero: Explorer in cast:
		hero.actor.grounded = false
		hero.actor.launch_hook(hero.actor.position+Vector3(.8,5,-4))
		hero.actor.velocity = Vector3(0,3,-12)
	await _ticks(29)
	_expect(friends[1]._lead!=rig._lead,"All runner poses are synchronous")
	await _view(168,"cast-swing",3.96)
	await _planted_turn()
	for companion: Explorer in friends:
		companion.actor.hide()
	await _dive_windup()
	await _counterdash(-1.)
	await _counterdash(1.)
	await _wall_hold()
	await _overhead_guard(-1.)
	await _overhead_guard(1.)
	await _free_flight()
	await _dive_contacts()
	await _interrupt_dive()
	if not failed:
		print("Explorer passed. Expressions, dash, dive, stagger, swing, landing, ",
				"tumble, guard, overhead block, wall grip, turn, cast.")
	quit(1 if failed else 0)


func _planted_turn() -> void:
	# Before the first input the player can orbit the still character.
	runner.spawn(Vector3.ZERO)
	runner.position = Vector3.ZERO
	runner.grounded = true
	runner.rotation.y = .0
	rig.focus = Vector3(.2,5.,10.)
	previous = Vector3.ZERO
	await _ticks(36)
	_expect(absf(rig.global_rotation.y)<.04,"A free orbit dragged the feet")
	var previous_left := rig.to_global(_joint("BootL"))
	var previous_right := rig.to_global(_joint("BootR"))
	var left := false
	var right := false
	rig.aiming = true
	for f in 94:
		var target := Vector3.FORWARD.rotated(Vector3.UP,-3.11*minf(1.,f/62.))
		rig.focus = target*10.+Vector3.UP*5.
		await _ticks(1)
		var a := rig.to_global(_joint("BootL"))
		var b := rig.to_global(_joint("BootR"))
		if a.y>.15:
			left = true
			_expect(previous_right.distance_to(b)<.009,"Support foot slid on a left step")
		if b.y>.15:
			right = true
			_expect(previous_left.distance_to(a)<.009,"Support foot slid on a right step")
		previous_left = a
		previous_right = b
	_expect(left and right,"Aim turn needs both steps")
	_expect(absf(runner.rotation.y)<.001 and rig.global_basis.z.z<-.97,"Capsule turned with feet")
	rig.tracking = true
	await _ticks(14)
	_expect(_joint("HandR").y>1.3 and _joint("HandL").y>1.21,"Guard stayed at the belt")
	rig.tracking = false
	runner.launch_hook(rig.focus)
	runner.grounded = false
	for f in 18:
		runner.rotation.y = lerp_angle(runner.rotation.y,-3.11,.208)
		await _ticks(1)
		_expect(rig.global_basis.z.z<-.94,"Reversed during a turn into a cast")
	await _crossing()


func _crossing() -> void:
	var other := Climber.new()
	scene.add_child(other)
	other.position = Vector3(-.45,.89,1.9)
	other.velocity = Vector3(0,6,-9)
	other.hide()
	rig.nearby.append(other)
	await _ticks(8)
	_expect(not rig._strike.parry,"Defending against invisible actor")
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(2,2,.1)
	wall.add_child(collider)
	scene.add_child(wall)
	wall.position = Vector3(0,1,.79)
	await _ticks(3)
	other.show()
	await _ticks(9)
	_expect(not rig._strike.parry,"Defending through a wall")
	wall.queue_free()
	await _track_parry(12)
	_expect(rig._strike.parry and rig._strike.weight>.72,"Missed a close airborne crossing")
	_expect(_joint("HandL").y>1.44 and runner.hooked,"Lost the free-arm brace or grip")
	rig.nearby.clear()
	other.queue_free()
	await _track_parry(22)
	_expect(not rig._strike.parry,"Guard did not relax")


func _track_parry(frames: int) -> void:
	var last := _joint("HandL")
	for tick in frames:
		await _ticks(1)
		var point := _joint("HandL")
		_expect(last.distance_to(point)<.36,"Wrist skipped across the parry arc")
		if rig._strike.weight>.94:
			_expect(point.x<_joint("Head").x-.18,"Parry obscured the head")
		last = point


func _dive_windup() -> void:
	runner.let_go()
	runner.grounded = false
	runner.position.y = 2.7
	runner.velocity = rig.global_basis*Vector3(0.,-1.5,-11.)
	rig.focus = Vector3.INF
	await _ticks(26)
	rig.focus = rig.to_global(Vector3(-5.,-1.,-4.))
	for tick in range(1,23):
		runner.warn = tick/22.
		await _ticks(1)
		if tick>=10:
			var knee := _joint("KneeR")
			var wrist := _joint("HandR")
			var elbow := _joint("ElbowR")
			var gap := Geometry3D.get_closest_point_to_segment(knee,wrist,elbow).distance_to(knee)
			_expect(gap>.14,"Forearm crossed the raised knee during an aerial attack")
		if tick==14:
			_expect(_joint("KneeR").y>_joint("Hip").y+.07,"No aerial tuck during charge")
			_expect(_joint("BootR").y>.64 and rig._look.y>.44,"Aerial windup missed the target")
			await _view(180,"dive-front",2.4)
			await _view(89,"dive-side",2.4)
		if tick==21:
			_expect(_joint("HandR").z<-.56,"Shoulder stayed back during the dive")
			await _view(150,"dive-throw",2.4)
	runner.warn = 0.
	rig.focus = Vector3.INF
	runner.dash_cooldown = Actor.DASH_PERIOD
	await _ticks(10)
	_expect(rig._dive.weight==0. and rig._burst>.9,"Windup did not hand off to the dash")


func _heading(joint: StringName) -> float:
	var pose := rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(joint))
	var back := rig.global_basis*pose.basis.z
	return atan2(back.x,back.z)


func _counterdash(side: float):
	# An opponent crosses the blind spot. Keep looking over the same shoulder as the
	# shorter turn switches sides.
	previous = Vector3.ZERO
	runner.spawn(Vector3(side*4,0.,.0))
	runner.rotation.y = .0
	runner.grounded = true
	runner.velocity = Vector3.FORWARD*11.
	rig.aiming = true
	rig.tracking = false
	rig.focus = runner.chest()+Vector3.FORWARD*8.
	await _ticks(26)
	rig.tracking = true
	var bearing := .0
	for tick in 12:
		bearing = side*deg_to_rad(165.+2.1*tick)
		rig.focus = runner.chest()+Vector3(0.,1.3,-8.).rotated(Vector3.UP,bearing)
		await _ticks(1)
	var hips := _heading("Hip")
	var chest := _heading("Chest")
	var head := _heading("Head")
	_expect(side*angle_difference(hips,chest)>.17,"Shoulders missed an approaching rival")
	_expect(side*angle_difference(chest,head)>.14,"Lost the rival over the shoulder")

	# Face the new impulse at impact while the capsule finishes turning.
	var capsule := .0
	var last := rig.global_basis.z
	runner.grounded = false
	runner.velocity = Vector3(0.,4.,-21.).rotated(Vector3.UP,bearing)
	for tick in 10:
		capsule = lerp_angle(capsule,bearing,1.-exp(-14./60.))
		runner.rotation.y = capsule
		runner.dash_cooldown = Actor.DASH_PERIOD-tick/60.
		await _ticks(1)
		_expect(last.angle_to(rig.global_basis.z)<.31,"Counterdash snapped the hips")
		_expect(absf(angle_difference(capsule,runner.rotation.y))<.001,"Animation steered the capsule")
		last = rig.global_basis.z
		if tick==6:
			_expect(absf(angle_difference(_heading("Head"),bearing))<.56,"Looking away during a dash")


func _overhead_guard(side: float):
	# A faster opponent closes from above and behind after both let go.
	previous = Vector3.ZERO
	runner.spawn(Vector3(0.,4.,0.))
	runner.rotation.y = .0
	runner.protection = .0
	runner.velocity = Vector3(0.,-3.7,.47)
	rig.focus = Vector3.INF
	rig.aiming = false
	rig.tracking = false
	var other := Climber.new()
	scene.add_child(other)
	rig.nearby.append(other)
	other.position = runner.position+Vector3(.37*side,.96,2.02)
	other.velocity = Vector3(0.,-1.,-11.06)
	other.protection = 1.
	await _ticks(18)
	_expect(not rig._strike.parry,"Reacted to a protected rival")
	other.protection = .0
	runner.dash_cooldown = .72
	await _ticks(8)
	_expect(not rig._strike.parry,"Interrupted a dash with a guard")
	runner.dash_cooldown = .0
	await _ticks(16)
	var label := "L" if side<0 else "R"
	var wrist := "Hand"+label
	var reach := _joint(wrist)-_joint("Head")
	_expect(rig._strike.parry and reach.y>.08,"Missed a descending boot")
	_expect(-side*_heading("Chest")>.54,"Did not turn over the threatened shoulder")
	_expect(_joint("Boot"+label).y>.58,"Did not draw up the guarding knee")
	var elbow := rig.skeleton.find_bone("Elbow"+label)
	var before := rig.skeleton.get_bone_global_pose(elbow).basis.get_rotation_quaternion()
	runner.tumble(Vector3(.73*side,9.,4.1))
	await _ticks(1)
	_expect(runner.ragdoll_active,"Tumble did not take over the guarded pose")
	var after := rig.skeleton.get_bone_global_pose(elbow).basis.get_rotation_quaternion()
	_expect(before.angle_to(after)<.18,"Elbow flipped on handoff to the tumble")
	_expect(reach.distance_to(_joint(wrist)-_joint("Head"))<.073,"Guard popped out of place")
	rig.nearby.clear()
	other.queue_free()


func _wall_hold():
	# Require capsule contact. Neither a slow turn nor a waist-high gap can support a boot.
	previous = Vector3.ZERO
	runner.spawn(Vector3(0.,3.,0.))
	runner.rotation.y = PI*.91
	rig.aiming = false
	rig.tracking = false
	rig.focus = Vector3.INF
	runner.launch_hook(runner.chest()+Vector3(.6,4.,-2.))
	runner.velocity = Vector3.ZERO
	await _ticks(18)
	_expect(rig._wall.weight==.0,"Open swing entered a stalled hold")
	var wood := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.,.6,.2)
	shape.shape = box
	wood.add_child(shape)
	wood.position = runner.position+Vector3(0.,1.4,-.59)
	scene.add_child(wood)
	await _ticks(2)
	runner.rope_length += .7
	await _lean_into_wall(12)
	_expect(runner.is_on_wall() and rig._wall.weight==.0,"Slack line took weight")
	runner.rope_length -= .7
	await _lean_into_wall(3)
	_expect(rig._wall.weight==.0,"A grazing contact interrupted the swing")
	await _lean_into_wall(36)
	_expect(rig._wall.weight==1. and rig._assist==1.,"Failed to catch the vertical load")
	_expect(rig._wall.pressure==.0,"Boot floating below an overhang")
	_expect(rig.global_basis.z.z>.94,"Body turned away from the wall")
	var glove := rig._frames[rig._bones["HandL"]]*(rig.PALM*Vector3(-1.,1.,1.))
	var span := rig.to_global(rig._grasp)-rig.to_global(glove)
	_expect(absf(span.length()-.098)<.005,"Gloves missed the handhold")
	_expect(span.normalized().dot(rig.hand.direction_to(runner.anchor))>.995,"Crossed wrists")
	box.size = Vector3(3.,3.,.2)
	await _lean_into_wall(25)
	_expect(rig._wall.pressure==1.,"Missed the lower foothold")
	var contact := rig._wall._toe
	var boot: int = rig._bones["BootL"]
	for i in 10:
		runner.position.x += .008
		await _lean_into_wall(1)
		var toe := rig.to_global(rig._frames[boot]*rig._wall.TOE)
		_expect(toe.distance_to(contact)<.01,"Toe skating during a loaded grip")
	runner.let_go()
	runner.velocity = Vector3.DOWN*4.
	await _ticks(23)
	_expect(rig._wall.weight==.0 and rig._assist==.0,"Still hanging after release")
	_expect(rig._wall.pressure==.0 and rig._wall.release==.0,"Stale wall pose")
	# A sudden release during the search must abort the attempted step.
	runner.launch_hook(runner.chest()+Vector3(.6,4.,-2.))
	for tick in 40:
		await _lean_into_wall(1)
		if rig._wall.pressure>0:
			break
	var pending := rig._wall.pressure
	runner.let_go()
	await _ticks(1)
	_expect(pending>0 and rig._wall.pressure<pending,"Kept reaching after letting go")
	wood.queue_free()


func _lean_into_wall(ticks: int):
	for i in ticks:
		runner.velocity = Vector3.FORWARD
		runner.move_and_slide()
		await _ticks(1)


# Keep the player rig clear of the studio floor and feed it one continuous
# release, apex, long descent, held dive and recast.
func _free_flight():
	runner.hide()
	runner = Climber.new()
	runner.player_controlled = true
	rig = Explorer.new()
	_character("Flyer",Vector3(0,18,0),runner,rig)
	rig.greeting = false
	rig.focus = Vector3.INF
	previous = Vector3.ZERO
	runner.grounded = false
	runner.launch_hook(runner.position+Vector3(0,11,5))
	runner.velocity = Vector3(0,11,-16)
	await _ticks(34)
	runner.let_go()
	var last := {}
	var float_travel := Vector2.ZERO
	var fall_travel := Vector2.ZERO
	for tick in 185:
		runner.velocity = Vector3(0,11.-Actor.GRAVITY*tick/60.,-16).limit_length(Actor.SPEED_LIMIT)
		runner.dive_held = tick>=136 and tick<164
		if tick==164:
			runner.launch_hook(runner.position+Vector3(3,9,-9))
		await _ticks(1)
		var height := _joint("Head")-_joint("Hip")
		var lean := atan2(-height.z,height.y)
		var reach := _joint("HandL").distance_to(_joint("HandR"))
		var heels := minf(_joint("BootL").y,_joint("BootR").y)
		if tick==34:
			_expect(lean>deg_to_rad(20) and reach>1.1 and heels>.32,"stood upright at the apex")
		if tick==78:
			_expect(lean>deg_to_rad(40) and minf(_joint("BootL").z,_joint("BootR").z)>.17,
					"feet did not trail into freefall")
		if tick==141:
			_expect(reach>1. and lean<PI*.5,"folded into the dive on the input tick")
		if tick==161:
			_expect(lean>deg_to_rad(108) and reach<.99 and heels>_joint("Hip").y+.22,
					"held dive did not point down with the heels above the hips")
		if tick==183:
			_expect(lean<PI*.32 and _joint("HandR").y>_joint("Head").y,"recast stayed in a dive")
		var step := _flight_step(last,tick)
		if tick>=35 and tick<59: float_travel += step
		if tick>=108 and tick<132: fall_travel += step
	_expect(fall_travel.x>1.4*float_travel.x and fall_travel.y>1.4*float_travel.y,
			"arms and legs did not stir after a sustained fall")
	for action in ["jump","brake","land"]:
		runner.spawn(Vector3(0,16,0))
		runner.velocity = Vector3(0,-38,-11)
		runner.dive_held = true
		await _ticks(34)
		last.clear()
		_flight_step(last,0)
		runner.dive_held = action=="land"
		if action=="jump":
			runner.velocity.y = 11.
			runner.launched.emit(Climber.Jump.AIR)
		runner.air_braking = action=="brake"
		for tick in range(1,26):
			if action=="land":
				runner.position.y = maxf(.0,16.-.64*tick)
				if tick==25:
					runner.dive_held = false
					runner.grounded = true
					runner.velocity.y = .0
			await _ticks(1)
			_flight_step(last,tick)
		_expect(_joint("Head").y>_joint("Hip").y+.35,action+" did not recover the chest")
		if action=="land":
			_expect(minf(_joint("BootL").y,_joint("BootR").y)<.14,"no planted boot after diving")


func _flight_step(last: Dictionary, tick: int) -> Vector2:
	var travel := Vector2.ZERO
	for label: StringName in [&"Head",&"HandL",&"HandR",&"BootL",&"BootR",&"KneeL",&"KneeR"]:
		var point := _joint(label)
		if last.has(label):
			var delta := point.distance_to(last[label])
			var limit := .17 if label==&"Head" else .32
			_expect(delta<limit,"%s jumped %.3fm at flight tick %d"%[label,delta,tick])
			if label.begins_with("Hand"): travel.x += delta
			if label.begins_with("Boot"): travel.y += delta
		last[label] = point
	return travel


# Enter the wall midway up, then skim the top with just the leading
# edge of the capsule. The hands and knees must finish turning smoothly.
func _dive_contacts():
	var wall := StaticBody3D.new()
	wall.position = Vector3(55,10.5,-9)
	var box := BoxMesh.new()
	box.size = Vector3(20,60,18)
	wall.set_meta(&"bark",box.generate_triangle_mesh())
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = box.size
	wall.add_child(collision)
	scene.add_child(wall)
	await physics_frame
	for route: String in ["wall","edge","far","freefall"]:
		var landing := route!="wall"
		var start := Vector3(55,30,9)
		if route=="far":
			start = Vector3(55,82,7)
		elif landing:
			start = Vector3(55,82,17.325 if route=="edge" else 23.225)
		runner.spawn(start)
		runner.velocity = Vector3(0,-11,-24 if route=="far" else -15)
		runner.dive_held = route!="freefall"
		previous = Vector3.ZERO
		var last := {}
		var angles := {}
		var contact := -1
		for tick in 120:
			runner.player_step(1./60.,Vector3.FORWARD if landing else Vector3.ZERO,
					Vector2(0,1) if landing else Vector2.ZERO,false,Vector3.ZERO,.0)
			await _ticks(1)
			_flight_step(last,tick)
			for label in ["HandL","HandR","KneeL","KneeR"]:
				var pose: Transform3D = rig._frames[rig._bones[label]]
				var turn := pose.basis.get_rotation_quaternion()
				if angles.has(label):
					_expect(turn.angle_to(angles[label])<PI*.3,"%s flipped on arrival at tick %d"%[label,tick])
				angles[label] = turn
			if contact<0 and (runner.grounded or runner.grip.mode==Climber.SurfaceGrip.Mode.WALL):
				contact = tick
				_expect(runner.grounded==landing,"wrong surface at "+str(start))
			if contact>=0 and tick>=contact+12:
				break
		_expect(contact>=0,"missed the contact at "+str(start))


func _interrupt_dive():
	const DT := 1./60.
	for action: String in ["brake","reverse","hook","resume"]:
		runner.spawn(Vector3(-100,400,60))
		runner.velocity = Vector3(0,-7,-15)
		previous = Vector3.ZERO
		var last := {}
		var depth := .0
		for tick in range(-51,45):
			runner.dive_held = tick<0 or (action=="resume" and tick<28)
			var brake := tick>=0 and tick<12 and action in ["brake","resume"]
			var dash := Vector3.BACK if action=="reverse" and tick==0 else Vector3.ZERO
			if action=="hook":
				if tick==0: runner.launch_hook(runner.chest()+Vector3(2,9,-9))
				if tick==7: runner.let_go()
			var jump := runner.jump_input(DT,false,false,brake)
			runner.player_step(DT,Vector3.FORWARD,Vector2(0,1),jump,dash,.0)
			await _ticks(1)
			if tick< -1:
				continue
			_flight_step(last,tick)
			var visible := rig._air.weight*rig._air.dive
			if tick==-1 or (action=="resume" and tick==26):
				_expect(visible>.9,"missed held dive during "+action)
			if not runner.diving:
				_expect(visible<=depth+.001,action+" restored a released dive at tick "+str(tick))
			depth = visible
		_expect(depth==.0 and _joint("Head").y>_joint("Hip").y,"did not unfold after "+action)
