extends Node3D
## Crates and roofs take grapples and landings. Keep banners below the capsule.

const SHACK := preload("res://assets/models/lean_to.glb")
const FLAG := preload("res://assets/models/windrag.glb")
const CHEST := preload("res://assets/models/supply_chest.glb")
const RAIL := preload("res://assets/models/guardrail.glb")
const BELL := preload("res://assets/models/alarm_bell.glb")
const TOWER := preload("res://assets/models/watchtower.glb")
const Finish := preload("res://scripts/outpost_finish.gd")

# A yellow trailhead opposite a blue lookout.
const FLAGS := [2, 1]
const HUT := Vector3(-3.08, 0., 1.61)
const BOX := Vector3(2.73, 0., -1.94)

var sight := Plane()
var cutaway: StaticBody3D
var poles: Array[StaticBody3D] = []
var faded_post: StaticBody3D
var pole_fade := .0
var _last_fade := .0
var finish := Finish.new()
var banners: Array[Banner] = []
var lamps: Array[OmniLight3D] = []
var huts: Array[StaticBody3D] = []
var _clock := 0.
var _dusk := 0.
var _haze := ShaderMaterial.new()
var _quad := QuadMesh.new()


class Banner:
	var cloth: MeshInstance3D
	var swing := Vector2.ZERO
	var speed := Vector2.ZERO
	var side := 1.

	func stir(runners: Array,dt: float):
		# Lift the hem ahead of contact. Fade the impulse as it reaches the corners.
		var force := Vector2.ZERO
		var wake := .0
		var centre := cloth.position+Vector3.DOWN*2.3
		for runner: CharacterBody3D in runners:
			if not runner.visible or runner.position.distance_squared_to(centre)>48.:
				continue
			var next := cloth.to_local(runner.position+Vector3.UP*1.18+runner.velocity.limit_length(25.)*.096)
			var closest := next.clamp(Vector3(-.81,-4.66,.26),Vector3(.81,-.37,.26))
			var brush := 1.-smoothstep(.37,1.68,next.distance_to(closest))
			if brush<=wake:
				continue
			var flow := cloth.basis.inverse()*runner.velocity
			if absf(flow.z)>4.8:
				side = signf(flow.z)
			elif swing.length_squared()<.004:
				side = 1. if next.z<.52 else -1.
			wake = brush
			var across := clampf(flow.x*.012,-.27,.27)
			force = Vector2(across,side*lerpf(.33,.596,smoothstep(4.,20.,flow.length())))*brush
		if force==Vector2.ZERO and swing==Vector2.ZERO:
			return
		var pull := 357. if wake>.0 else 44.
		var drag := 24. if wake>.0 else 6.05
		speed += ((force-swing)*pull-speed*drag)*dt
		swing = (swing+speed*dt).limit_length(.71)
		if wake==.0 and swing.length_squared()+speed.length_squared()*.026<.000009:
			swing = Vector2.ZERO
			speed = Vector2.ZERO
			side = 1.
		cloth.set_instance_shader_parameter("brush_wind",swing)


func stir(runners: Array,dt: float):
	for banner in banners:
		banner.stir(runners,dt)


func build(stations: Array):
	_haze.shader = preload("res://shaders/lamplight.gdshader")
	var shadows := preload("res://scripts/shadow_proxy.gd").new()
	for i in stations.size():
		var center: Vector3 = stations[i]
		var direction := Vector3.FORWARD if i == 0 else Vector3.BACK
		var flag := _piece(FLAG,self)
		flag.lod_bias = .53
		flag.position = center+direction*3.23+Vector3.DOWN*.269
		flag.rotation.y = atan2(direction.x,direction.z)
		flag.scale = Vector3(1.19,.79,1.)
		flag.extra_cull_margin = 3.7
		var banner := Banner.new()
		banner.cloth = flag
		banners.append(banner)
		Finish.paint(flag,FLAGS[i])
		flag.set_instance_shader_parameter("phase",i*3.779)
		flag.set_instance_shader_parameter("hem",Vector2(.21,1.13) if i else Vector2(-.45,.79))
		if i == 0:
			_shack(center+HUT,PI*.5)
			_rail(center+Vector3(3.87,0.,.71),-PI*.5)
		else:
			_supplies(center+BOX,-.41)
			_post(center+BOX+Vector3(-1.13,0.,-.29),.48)
			_rail(center+Vector3(-3.87,0.,-.53),PI*.5)
	for site in get_children():
		if site is StaticBody3D:
			shadows.building(site)
	shadows.bake(self)


func _piece(source: PackedScene,parent: Node3D) -> MeshInstance3D:
	var model := source.instantiate()
	var mesh := MeshInstance3D.new()
	mesh.mesh = model.find_children("*","MeshInstance3D",true,false)[0].mesh
	mesh.material_override = finish
	model.free()
	parent.add_child(mesh)
	return mesh


func _box(body: StaticBody3D, at: Vector3, size: Vector3, pitch := .0) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	node.position = at
	node.rotation.x = pitch
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	body.add_child(node)
	return node


func _cut(hut: StaticBody3D, active: bool):
	for part in hut.get_children():
		if part is MeshInstance3D:
			part.set_instance_shader_parameter("shelter",active)


func _fade_post(post: StaticBody3D, value: float):
	for part in post.get_children():
		if part is MeshInstance3D:
			part.set_instance_shader_parameter("pole_fade",value)


# Fade the post and light together to avoid a camera jump. Retain the shadow.
func _posts(eye: Vector3, chest: Vector3, launched: Vector3):
	var selected: StaticBody3D
	var opacity := .0
	var current := .0
	var face := chest+Vector3.UP*.54
	for post in poles:
		var foot := post.position
		var light := foot+post.basis.x*.79+Vector3.UP*1.709
		if light.distance_squared_to(chest)>81.:
			continue
		var top := foot+Vector3.UP*2.69
		var arm := Geometry3D.get_closest_points_between_segments(foot,top,eye,chest)
		var mast := arm[0].distance_to(arm[1])
		var near := Geometry3D.get_closest_point_to_segment(light,eye,face)
		var cover := .0
		var gap := minf(mast,near.distance_to(light))
		# The gable and bell extend past the post on both sides.
		var lintel := foot+Vector3.UP*2.67
		var half := post.basis.x*1.06
		var roof := Geometry3D.get_closest_points_between_segments(lintel-half,lintel+half,eye,chest)
		var bell := foot-post.basis.x*.686+Vector3.UP*1.71
		gap = minf(gap,roof[0].distance_to(roof[1])-.35)
		gap = minf(gap,Geometry3D.get_closest_point_to_segment(bell,eye,chest).distance_to(bell)-.15)
		if launched.is_finite():
			# Clear the rival’s flight path until the lens passes the eaves.
			var flight := Geometry3D.get_closest_points_between_segments(lintel-half,lintel+half,eye,launched)
			var edge := flight[0].distance_to(flight[1])
			var distance := eye.distance_to(lintel)
			cover = 1.-smoothstep(.43,1.44,maxf(edge,distance-3.))
			cover = maxf(cover,1.-smoothstep(1.98,2.38,distance))
		var strength := maxf(cover,1.-smoothstep(.43,.823,gap))
		# The interpolated camera can still be behind last tick’s post.
		var fade := maxf(strength,_last_fade) if post==faded_post else strength
		if fade>opacity:
			current = strength
			opacity = fade
			selected = post
	_last_fade = current
	if selected!=faded_post and faded_post:
		_fade_post(faded_post,0.)
	if selected and (selected!=faded_post or pole_fade!=opacity):
		_fade_post(selected,opacity)
	faded_post = selected
	pole_fade = opacity


# Cut only the intervening roof. Leave neighbouring roofs intact from above.
func track_player(eye: Vector3, target: Vector3, launched := Vector3.INF):
	_posts(eye,target,launched)
	var nearest: StaticBody3D
	var margin := 1.66
	for hut in huts:
		var center := hut.position+Vector3.UP*1.38
		var near := Geometry3D.get_closest_point_to_segment(center,eye,target)
		if near.distance_squared_to(center)>20.:
			continue
		var edge := (hut.basis.inverse()*(near-center)).abs()-Vector3(1.91,1.46,1.34)
		var gap := edge.max(Vector3.ZERO).length()
		if gap<margin:
			margin = gap
			nearest = hut
	if nearest!=cutaway:
		if cutaway:
			_cut(cutaway,false)
		cutaway = nearest
		if cutaway:
			_cut(cutaway,true)
	if not cutaway:
		return
	# Keep low cuts vertical. Follow steep pitch and ease the cut away as the lens clears.
	var line := (eye-target).normalized()
	var flat := line.slide(Vector3.UP)
	var normal := line.lerp(flat.normalized(),smoothstep(.23,.79,flat.length())).normalized()
	sight = Plane(normal,target.lerp(eye,smoothstep(.59,1.66,margin)))
	var clip := Vector4(normal.x,normal.y,normal.z,-sight.d)
	finish.set_shader_parameter("cut_plane",clip)
	_haze.set_shader_parameter("cut_plane",clip)


# A wide shoulder offset can aim at the jamb even when the hand clears it.
func doorway(at: Vector3) -> float:
	for hut in huts:
		if at.distance_squared_to(hut.position)>19.:
			continue
		var local := hut.to_local(at)
		var side := 1.-smoothstep(1.46,2.4,absf(local.x))
		var height := smoothstep(-.67,-.11,local.y)*(1.-smoothstep(1.,2.38,local.y))
		return side*height*(1.-smoothstep(.84,2.14,absf(local.z)))
	return 0.


func _shack(at: Vector3,yaw: float):
	var shack := StaticBody3D.new()
	add_child(shack)
	huts.append(shack)
	shack.add_to_group("shelter")
	shack.position = at
	shack.rotation.y = yaw
	var mesh := _piece(SHACK,shack)
	mesh.set_instance_shader_parameter("phase",at.z)
	_box(shack,Vector3(0.,1.36,-.875),Vector3(3.51,2.8,.15))
	for side in [-1.,1.]:
		_box(shack,Vector3(side*1.66,1.22,.0),Vector3(.183,2.45,1.773))
	_box(shack,Vector3(-1.683,1.05,.862),Vector3(.191,2.11,.188))
	_box(shack,Vector3(1.603,1.04,.865),Vector3(.294,2.13,.192))
	_box(shack,Vector3(.028,1.04,.851),Vector3(.342,2.084,.193))
	_box(shack,Vector3(-.882,.552,.484),Vector3(1.073,1.126,.90))
	_box(shack,Vector3(.0,2.043,.853),Vector3(3.58,.192,.21))
	_box(shack,Vector3(.0,2.577,.028),Vector3(3.877,.312,2.805),.289)
	_lamp(shack,Vector3(-.802,1.337,.915))


func _rail(at: Vector3, yaw: float):
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	body.rotation.y = yaw
	_piece(RAIL,body).set_instance_shader_parameter("phase",at.x)
	_box(body,Vector3(-.954,.531,.0),Vector3(.29,1.11,.31))
	_box(body,Vector3(.954,.682,.0),Vector3(.29,1.39,.31))
	_box(body,Vector3(.0,.971,.132),Vector3(2.26,.22,.29)).rotation.z = .132


func _post(at: Vector3,yaw: float):
	var post := StaticBody3D.new()
	add_child(post)
	poles.append(post)
	post.position = at
	post.rotation.y = yaw
	var oak := _piece(BELL,post)
	oak.lod_bias = .34
	oak.set_instance_shader_parameter("phase",at.z)
	_box(post,Vector3(.0,1.33,.0),Vector3(.25,2.68,.246))
	_box(post,Vector3(.5,2.37,.0),Vector3(.83,.167,.188))
	_lamp(post,Vector3(.79,1.709,.0))


func _lamp(parent: StaticBody3D, at: Vector3):
	var lamp := OmniLight3D.new()
	lamps.append(lamp)
	lamp.position = at
	lamp.omni_range = 4.1
	lamp.light_color = Color("ffac50")
	lamp.omni_attenuation = 1.27
	lamp.light_energy = 1.84
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 32.
	lamp.distance_fade_length = 16.
	parent.add_child(lamp)
	var halo := MeshInstance3D.new()
	halo.mesh = _quad
	halo.material_override = _haze
	halo.extra_cull_margin = 1.3
	halo.position = at
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_instance_shader_parameter("phase",parent.position.z)
	parent.add_child(halo)


func _supplies(at: Vector3,yaw: float):
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	body.rotation.y = yaw
	var loadout := _piece(CHEST,body)
	loadout.set_instance_shader_parameter("bounce",1.)
	_box(body,Vector3(.0,.393,.0),Vector3(1.061,.838,.898))


func watch(at: Vector3, yaw: float, height: float):
	var tower := _piece(TOWER,self)
	tower.position = at
	tower.rotation.y = yaw
	tower.scale = Vector3.ONE*height/18.48
	tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.set_instance_shader_parameter("phase",at.x)
	tower.set_instance_shader_parameter("dye",Vector3(.79,.55,.19))


func weather(_color: Color, _energy: float, phase: Vector3):
	_dusk = phase.y+.42*phase.x
	finish.set_shader_parameter("dusk",_dusk)
	finish.set_shader_parameter("fire",1.+1.32*_dusk)
	if _haze.shader:
		_haze.set_shader_parameter("dusk",_dusk)


func _process(dt: float):
	_clock += dt
	for i in lamps.size():
		var t := _clock*7.+lamps[i].get_parent_node_3d().position.z
		lamps[i].light_energy = (1.84+4.26*_dusk)*(1.+.079*sin(t)+.062*sin(1.8*t+.8))
