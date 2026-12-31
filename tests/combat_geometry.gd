extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Duel := Canopy.Duel
const Kit := Duel.Arsenal
const Boxes := Duel.Hurtboxes
const DT := 1./60.
var world: Canopy
var run: Duel
var checks := 0
var failures := 0
var effects: Array[String] = []


func _initialize():
	play.call_deferred()


func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func pose_hit(boxes: Boxes, zone: String, bone: int):
	var center := boxes.starts[bone].lerp(boxes.ends[bone],.5)
	var ray := Vector3.ZERO
	for n in 12:
		var direction := Vector3.BACK.rotated(Vector3.UP,n*TAU/12.)
		if boxes.trace(center-direction*5.,direction,6.)<INF and boxes.zone==zone:
			ray = direction
			break
	expect(ray!=Vector3.ZERO,"exposed animated "+zone)
	if ray==Vector3.ZERO:
		return
	var actor := run.player as Duel.Climber
	actor.position = center-ray*5.-actor.CHEST_OFFSET
	world.camera.position = actor.chest()
	world.camera.look_at(center)
	actor.kit = Kit.new()
	var rifle := actor.kit
	rifle.aim(true)
	rifle.aim_dir = ray
	rifle.muzzle = actor.chest()+ray*.68
	rifle.trigger(true)
	rifle.advance(DT,false)
	var victim := run._kit(1)
	var hp := victim.hp
	var motion := run.actors[1].velocity
	run._contacts(positions())
	expect(victim.hit_zone==zone and is_equal_approx(hp-victim.hp,6.*Duel.MULTIPLIER[zone]),"live first surface "+zone)
	expect(rifle.headshot==(zone=="head") and rifle.confirmed_left>.0,"correct hit marker "+zone)
	expect(run.actors[1].velocity==motion and run.actors[1].hooked,"gun hit preserves rope and velocity "+zone)


func positions() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for actor in run.actors:
		points.append(actor.chest())
	return points


func limbs():
	var rival := run.actors[1] as Duel.Climber
	rival.position = Vector3(64,48,57)
	rival.swing_pivot = rival.chest()+Vector3(-3,11,-4)
	rival.velocity = Vector3(7,4,13)
	rival.grounded = false
	rival.hooked = true
	rival.protection = .0
	rival.kit.aim(true)
	rival.kit.aim_dir = Vector3(1,.13,.25).normalized()
	var rig := world.rigs[1]
	for tick in 35:
		rig._physics_process(DT)
	var boxes := Boxes.new()
	boxes.sample(rig,rival.chest())
	pose_hit(boxes,"head",0)
	pose_hit(boxes,"torso",1)
	pose_hit(boxes,"arm",4)
	pose_hit(boxes,"leg",9)
	var before := boxes.starts[0]
	rival.position += Vector3(1.3,1.2,-.7)
	rival.kit.aim_dir = Vector3.BACK
	rig._physics_process(DT)
	boxes.sample(rig,rival.chest())
	expect(boxes.starts[0].distance_to(before)>1.,"head capsule follows a swinging target")
	pose_hit(boxes,"head",0)


func surface(label: String, collider: Node3D, points: PackedVector3Array, solid: bool) -> bool:
	for i in range(0,points.size()-2,3):
		var a := collider.to_global(points[i])
		var b := collider.to_global(points[i+1])
		var c := collider.to_global(points[i+2])
		var area := (b-a).cross(c-a)
		if area.length_squared()<.00000001:
			continue
		var normal := area.normalized()
		if absf(normal.y)>.985:
			normal = (normal+Vector3.RIGHT*.28).normalized()
		var at := (a+b+c)/3.
		if label=="trunk" and (at.y> -8. or at.y< -13. or absf(normal.y)>.45):
			continue
		var start := at+normal*1.12
		var end := at-normal*1.02
		var contact := run.cover(start,end)
		if solid and (not contact or contact.collider!=collider or contact.position.distance_to(at)>.01):
			normal = -normal
			start = at+normal*1.12
			end = at-normal*1.02
			contact = run.cover(start,end)
		if contact.is_empty()==solid:
			continue
		if solid and (contact.collider!=collider or contact.position.distance_to(at)>.01):
			continue
		if not solid and (run.cover(start+Vector3.UP*.32,end) or run.cover(start,end-normal*.62)):
			continue
		for attacker in [0,2]:
			for weapon in 3:
				fire(label,attacker,weapon,start,end,solid)
		print("World surface ",label," ",collider.get_path()," at ",at)
		return true
	return false


func fire(label: String, attacker: int, weapon: int, start: Vector3, end: Vector3, solid: bool):
	run.begin(0,1,true,false)
	for i in 4:
		run.actors[i].position = Vector3(-60,44,50+i*4)
	var actor := run.actors[attacker]
	actor.position = start-actor.CHEST_OFFSET
	run.actors[1].position = end-actor.CHEST_OFFSET
	var ray := start.direction_to(end)
	world.camera.position = start-ray
	world.camera.look_at(end)
	var kit := run._kit(attacker)
	kit.select(weapon)
	kit.advance(.4,false)
	kit.aim_dir = (start+Vector3.UP*.32).direction_to(end) if attacker>0 and weapon!=2 else ray
	kit.muzzle = start+ray*.67
	kit.blade = PackedVector3Array([start+ray*.37,start+ray*2.47])
	kit.trigger(true)
	if weapon==2:
		kit.trigger(false)
		kit.advance(.12,false)
	kit.advance(DT,false)
	effects.clear()
	run._contacts(positions())
	var description := "%s, attacker %d, weapon %d"%[label,attacker,weapon]
	expect((run._kit(1).hp==100.)==solid,"damage behind "+description)
	var impact := "wood" in effects or "metal" in effects or "scorch" in effects
	expect(impact==solid,"first impact on "+description)
	if weapon==2:
		expect(kit.stopped==solid,"blade checked by "+description)


func forest():
	run.rigs = []
	var found := {}
	var violet := world.arena is Canopy.Violet
	for node in world.arena.forest.find_children("*","StaticBody3D",true,false):
		var body := node as StaticBody3D
		if body.name==&"BranchTips" and not found.has("branch"):
			var layer := Duel.Grove.Forest.Oak.TWIG_LAYER if violet else Duel.Grove.Forest.Oak.LENS_LAYER
			expect(body.collision_layer==layer,"branch surface uses the intended weapon mask")
			var shape := body.get_child(0) as CollisionShape3D
			if surface("branch",body,shape.shape.get_faces(),true):
				found.branch = true
		if str(body.name).begins_with("Heartwood") and not found.has("trunk"):
			var trunk := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
			if trunk and surface("trunk",body,trunk.shape.get_faces(),true):
				found.trunk = true
		if body.name==&"Heartwood" and body.get_child_count()>1 and not found.has("deck"):
			var deck := body.get_child(1) as CollisionShape3D
			if deck and surface("deck",body,deck.shape.get_faces(),true):
				found.deck = true
	var foliage := "Leaflets" if violet else "Leaves"
	for mesh in world.arena.forest.find_children(foliage,"MeshInstance3D",true,false):
		if surface("leaves",mesh,mesh.mesh.get_faces(),false):
			found.leaves = true
			break
	if not violet:
		expect(found.has("deck"),"platform sample")
	expect(found.has("leaves"),"soft foliage sample")
	expect(found.has("branch") and found.has("trunk"),"woody branch and trunk sample")


func play():
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	run = world.session
	world.start(false)
	for n in 15:
		await physics_frame
	run.cue.connect(func(_i,kind,_at,_dir): effects.append(kind))
	limbs()
	forest()
	print("Combat geometry  ",checks," checks  ",failures," failures")
	world.shutdown(int(failures>0))
