extends Node3D

const COUNT := 48
const WIDTH := 64
var _marks: Array[Decal] = []
var _textures: Dictionary
var _life := PackedFloat32Array()
var _next := 0


func _ready():
	_textures = {"wood": _hole(false), "metal": _hole(true), "scorch": _burn()}
	_life.resize(COUNT)
	for i in COUNT:
		var mark := Decal.new()
		mark.cull_mask = 1
		mark.normal_fade = .74
		mark.distance_fade_enabled = true
		mark.distance_fade_begin = 19.
		mark.distance_fade_length = 9.
		mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mark.hide()
		add_child(mark)
		_marks.append(mark)


func _hole(metal: bool) -> ImageTexture:
	var image := Image.create(WIDTH,WIDTH,false,Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = 653
	for y in WIDTH:
		for x in WIDTH:
			var uv := (Vector2(x,y)+Vector2.ONE*.5)*(2./WIDTH)-Vector2.ONE
			var angle := uv.angle()
			var tooth := sin(13.*angle+.61*cos(22.*angle))*.041+random.randf_range(-.027,.034)
			var radius := uv.length()+tooth
			var groove := smoothstep(.09,.26,radius)
			var color := Color("1c120f")
			if metal:
				var bevel := smoothstep(.18,.26,radius)*(1.-smoothstep(.26,.42,radius))
				var light := .49+.47*cos(angle-.29)+.23*tooth
				color = color.lerp(Color("b8c6ce"),bevel*light)
				color.a = 1.-smoothstep(.36,.61,radius)
			else:
				var grain := .47+.26*sin(uv.x*193.)+.11*sin(angle*29.)
				color = color.lerp(Color("dea462"),groove*grain)
				var fracture := absf(uv.x+tooth*.23)+absf(uv.y)*.078
				var crack := (1.-smoothstep(.026,.09,fracture))*(1.-smoothstep(.53,.91,radius))
				color = color.lerp(Color("311a12"),crack)
				color.a = maxf(crack,1.-smoothstep(.21,.64,radius))
			image.set_pixel(x,y,color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _burn() -> ImageTexture:
	var image := Image.create(WIDTH,WIDTH,false,Image.FORMAT_RGBA8)
	for y in WIDTH:
		for x in WIDTH:
			var p := (Vector2(x,y)+Vector2.ONE*.5)*(2./WIDTH)-Vector2.ONE
			var radius := p.length()+.033*sin(p.x*34.+.83*sin(p.y*31.))
			var charred := Color("170f0e").lerp(Color("774325"),smoothstep(.21,.71,radius))
			charred.a = .89*(1.-smoothstep(.17,.89,radius))
			image.set_pixel(x,y,charred)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func scorch(previous: int, at: Vector3, normal: Vector3) -> int:
	if previous>=0 and _life[previous]>.0:
		var last := _marks[previous]
		if last.texture_albedo==_textures.scorch and last.global_position.distance_squared_to(at)<.0036:
			_life[previous] = 1.6
			last.modulate = Color.WHITE
			return previous
	var slot := _next
	place("scorch",at,normal)
	return slot


func place(kind: String, at: Vector3, normal: Vector3):
	var mark := _marks[_next]
	var scorched := kind=="scorch"
	var turn := float(_next)*2.39996
	var rotation_to_surface := Quaternion(Vector3.UP,normal.normalized())
	mark.global_transform = Transform3D(Basis(rotation_to_surface)*Basis(Vector3.UP,turn),at)
	mark.texture_albedo = _textures[kind]
	var width := .187 if scorched else .134
	mark.size = Vector3(width,.083,width)
	mark.modulate = Color.WHITE
	mark.show()
	_life[_next] = 1.6 if scorched else 5.
	_next = (_next+1)%COUNT


func advance(dt: float):
	for i in COUNT:
		if _life[i]<=.0:
			continue
		_life[i] -= dt
		if _life[i]<=.0:
			_marks[i].hide()
		elif _life[i]<.44:
			_marks[i].modulate = Color(1.,1.,1.,smoothstep(.0,.44,_life[i]))


func reset():
	for mark in _marks:
		mark.hide()
	_life.fill(.0)
