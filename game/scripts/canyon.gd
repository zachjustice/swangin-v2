extends "res://scripts/grove.gd"
## Open practice arena. The middle lane has a clear floor and a string of
## overhead catches. Turn west for the oaks, east for the high dive.

const Actor := preload("res://scripts/actor.gd")
const LAUNCH := Vector3(0,14,78)
const LAUNCH_PAD := AABB(Vector3(-7.5,0,72),Vector3(15,14,18))
const FAR_PAD := AABB(Vector3(-8,0,-89),Vector3(16,12,16))
const CROSSING := [
	Vector3(0,30,59), Vector3(0,33,32), Vector3(0,36,2),
	Vector3(0,33,-29), Vector3(0,30,-58),
]
const BLOCK_SIZE := Vector3(10,5,7)
const GROVE_OFFSET := Vector3(-42,12,-18)
const CLIFFS := [
	# x, summit, z, radius. Leave the main crossing open in both directions.
	Vector4(-22,39,59,8), Vector4(-25,45,39,11), Vector4(-20,27,18,7),
	Vector4(24,23,48,8), Vector4(19,39,30,8), Vector4(22,29,16,6),
	Vector4(-20,32,-38,8), Vector4(-25,47,-58,11), Vector4(-12,24,-74,6),
	Vector4(21,36,-47,9), Vector4(36,49,-52,10), Vector4(51,19,-63,7),
	Vector4(66,56,-15,9), Vector4(74,35,2,8), Vector4(67,23,20,6),
	Vector4(-52,23,56,10), Vector4(-67,51,39,9), Vector4(-81,34,16,7),
	Vector4(-83,31,-18,8), Vector4(-74,18,-37,7), Vector4(-53,38,-68,7),
]
const STONE := preload("res://shaders/canyon.gdshader")
const STRATA := preload("res://assets/forest/bark.png")
const MOSS := preload("res://assets/forest/moss.png")
var _stone := ShaderMaterial.new()


static func facing_out(at: Vector3, forward: Vector3) -> bool:
	var pad := LAUNCH_PAD if at.z>.0 else FAR_PAD
	return forward.z*signf(at.z)>.5 and pad.grow(.3).has_point(at)


# Either end block can be the first or last grip. Check the player's
# heading too, so a backswing on the opening rope keeps the swing hint.
static func approaching_pad(p: Actor) -> bool:
	if not p.hooked or p.grounded:
		return false
	var side := signf(p.anchor.z)
	if -p.basis.z.z*side<.5 or p.velocity.z*side<=absf(p.velocity.x):
		return false
	var block: Vector3 = CROSSING[0] if side>.0 else CROSSING[-1]
	if not AABB(block-BLOCK_SIZE*.5,BLOCK_SIZE).grow(.01).has_point(p.anchor):
		return false
	# A glancing swing can carry on to a column beside the lane.
	var pad := LAUNCH_PAD if side>.0 else FAR_PAD
	var edge := pad.position.z if side>.0 else pad.end.z
	var time := (edge-p.position.z)/p.velocity.z
	var x := p.position.x+p.velocity.x*time
	return time>.0 and x>=pad.position.x and x<=pad.end.x


func _ready():
	practice = true
	spawn_points.assign([LAUNCH, Vector3(-52,23,56), Vector3(5,12,-81), Vector3(67,23,20)])
	add_child(valley)
	valley.environment.fog_depth_begin = 33.
	valley.environment.fog_depth_end = 188.
	valley.sun.directional_shadow_max_distance = 88.
	add_child(forest)
	forest.position = GROVE_OFFSET
	var plants := forest.build(anchors,8219)
	forest.follow_sun(valley.sun)
	for i in anchors.size():
		anchors[i] += GROVE_OFFSET
	add_child(outposts)
	add_child(ridge)
	add_child(air)
	air.position.y = 30.
	air.build()
	_stone.shader = STONE
	_stone.set_shader_parameter("strata",STRATA)
	_stone.set_shader_parameter("moss",MOSS)

	# The far cliffs and pines sit beyond the playable rim.
	for i in 25:
		var axis := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/25.)
		ridge.bluff(axis*(148.+7.*sin(i*7.))+Vector3.UP*(27.+18.*cos(i*3.7)),i*2.4,1.65)
	var floor_slab := CylinderMesh.new()
	floor_slab.height = 8.
	floor_slab.top_radius = 107.
	floor_slab.bottom_radius = 107.
	floor_slab.radial_segments = 96
	_solid(Vector3.DOWN*4.,floor_slab,false,true)
	for p: Vector4 in CLIFFS:
		_column(Vector3(p.x,p.y,p.z),p.w,plants)
	for section in range(-3,3):
		var verge := Verge.new()
		verge.trail(section)
		verge.plant(self,plants,null,1.65)
	# The edge of the launch pad leaves room for a running jump or dash.
	_block(LAUNCH_PAD.get_center(),LAUNCH_PAD.size)
	# Point the painted arrow back along the crossing.
	_block(FAR_PAD.get_center(),FAR_PAD.size).rotate_y(PI)
	# The first grip is directly in front of the start. Each next one can
	# be caught on the rise, leaving a clear line for the return swing.
	for p: Vector3 in CROSSING:
		_block(p,BLOCK_SIZE)
	# Staggered cubes in the bowl offer routes up to the eastern spire.
	_block(Vector3(36,5,59),Vector3(10,10,10))
	_block(Vector3(49,15,41),Vector3(9,9,9))
	_block(Vector3(40,27,22),Vector3(11,11,11))
	_block(Vector3(53,39,5),Vector3(8,8,8))
	_block(Vector3(31,11,-17),Vector3(17,3,12))
	_block(Vector3(-23,17,-9),Vector3(9,9,9))
	var sphere := SphereMesh.new()
	sphere.radius = 6.
	sphere.height = 12.
	_solid(Vector3(48,6,-31),sphere,false)
	anchors.append(Vector3(48,12,-31))


func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3):
	st.set_normal((c-a).cross(b-a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _column(top: Vector3, radius: float, plants: Forest.Plants):
	# Taper and twist each stack a little, keeping the summit flat and the
	# sides close to vertical so the climber can run right up to the rim.
	const SIDES := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var phase := top.x*.75+top.z*.24
	var half := (top.y+4.)*.5
	var center := top-Vector3.UP*half
	var verge := Verge.new()
	verge.rng.seed = hash(top)
	var rows := ceili(top.y/9.)
	var above := PackedVector3Array()
	for i in rows+1:
		var t := float(i)/rows
		var ring := PackedVector3Array()
		for j in SIDES:
			var angle := phase+TAU*j/SIDES
			var reach := radius*(1.+.19*t+.09*cos(3.*angle+phase)+.052*sin(i+5.*angle))
			var dir := Vector3(cos(angle),0.,sin(angle))
			ring.append(dir*reach+Vector3.UP*half*(1.-2.*t))
		for j in SIDES:
			var next := (j+1)%SIDES
			if i==0:
				_face(st,Vector3.UP*half,ring[j],ring[next])
				verge.rim(center+ring[j],center+ring[next])
				continue
			_face(st,above[j],ring[j],above[next])
			_face(st,above[next],ring[j],ring[next])
			if j%2==0:
				# The hint is inside the rendered triangle, never on its seam.
				anchors.append(center+above[j]*.47+above[next]*.46+ring[j]*.07)
			if i==rows:
				_face(st,Vector3.DOWN*half,ring[next],ring[j])
				verge.base(center+ring[j],center+ring[next])
		above = ring
	_solid(center,st.commit(),false)
	verge.plant(self,plants,null,2.1)


func _block(at: Vector3, size: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var skin := _solid(at,mesh,true)
	if at.y>size.y*.5:
		anchors.append(at-Vector3.UP*size.y*.5)
	for dir: Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT]:
		anchors.append(at+dir*size*.5+Vector3.UP*(size.y*.5-.65))
	return skin


func _solid(at: Vector3, mesh: Mesh, carved: bool, floor_slab := false) -> MeshInstance3D:
	# Share the exact same surface between collision, grips and hand/foot IK.
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	if not floor_slab:
		body.set_meta(&"bark",mesh.generate_triangle_mesh())
	var skin := MeshInstance3D.new()
	skin.mesh = mesh
	skin.material_override = _stone
	skin.set_instance_shader_parameter("extent",mesh.get_aabb().size*.5)
	skin.set_instance_shader_parameter("carved",carved)
	skin.set_instance_shader_parameter("meadow",floor_slab)
	body.add_child(skin)
	return skin


# Keep the growth low at the takeoff edge. The clear middle of the trail
# and breaks between tufts give a sense of ground speed under a low swing.
class Verge extends "res://scripts/forest_garden.gd":
	func rim(a: Vector3, b: Vector3):
		var face := Vector3.UP.cross(b-a).normalized()
		var edge := a.lerp(b,rng.randf_range(.24,.76))
		_put("grass",edge-face*.4,face,rng.randf_range(1.4,2.7))
		if rng.randf()<.44:
			return
		_put("fern",edge-face*.27,face,rng.randf_range(1.3,2.1))
		for i in 3:
			var tip := edge+(b-a).normalized()*(i-1)*.42
			_put("ivy",tip,face,rng.randf_range(.83,1.8),.03,-.12)

	func base(a: Vector3, b: Vector3):
		var face := Vector3.UP.cross(b-a).normalized()
		var root := a.lerp(b,rng.randf_range(.2,.8)).slide(Vector3.UP)
		_put("fern",root+face*.42,face,rng.randf_range(1.6,2.8))
		for i in 3:
			var at := root+(b-a)*rng.randf_range(-.24,.24)+face*rng.randf_range(.4,2.5)
			_put("grass",at,face,rng.randf_range(.9,2.6))

	func trail(section: int):
		rng.seed = 8917+section
		for i in 28:
			var z := (section+rng.randf())*24.
			var x := (-1. if i%2 else 1.)*rng.randf_range(4.6,9.)-2.2*sin(z*.098)
			var at := Vector3(x,0.,z)
			_put("grass",at,Vector3.BACK,rng.randf_range(.6,1.6))
			if i%3==0:
				_put("reed",at,Vector3.BACK,rng.randf_range(.68,1.2))
