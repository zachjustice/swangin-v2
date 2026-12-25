extends Node3D
## One height field aligns the river, woodland, scree and cloud banks below the arena.

const MOSS := preload("res://assets/forest/moss.png")
const RIVER := -62.4
const WIDTH := 288.
const CELLS := 112
var crowns := ShaderMaterial.new()
var bed := ShaderMaterial.new()
var rapids := ShaderMaterial.new()
var vapour := ShaderMaterial.new()
var _weathered := FastNoiseLite.new()
var _landform := FastNoiseLite.new()
var _dice := RandomNumberGenerator.new()
var _grid := PackedFloat32Array()
var _trees: Array[Transform3D] = []
var _variants: Array[Color] = []


func _init():
	crowns.shader = preload("res://shaders/wildwood.gdshader")
	bed.shader = preload("res://shaders/basin.gdshader")
	rapids.shader = preload("res://shaders/brook.gdshader")
	rapids.set_shader_parameter("ripple",MOSS)
	vapour.shader = preload("res://shaders/spindrift.gdshader")
	vapour.render_priority = -8
	_weathered.seed = 51792
	_weathered.frequency = .136
	_weathered.fractal_octaves = 2
	_landform.seed = 4120
	_landform.frequency = .0253
	_landform.fractal_octaves = 4
	_dice.seed = 51792


func build():
	_terrain()
	_stream()
	_thicket()
	_banks()


func weather(color: Color, energy: float, phase: Vector3):
	var glow := color.srgb_to_linear() * energy
	rapids.set_shader_parameter("light",phase)
	vapour.set_shader_parameter("mist",Vector3(glow.r,glow.g,glow.b)*(.83-.097*phase.y))


func _channel(z: float) -> float:
	return 5.26*cos(z*.046)+6.97*sin(z*.083)+2.31*sin(z*.139+.05)


func _height(x: float,z: float) -> float:
	var warp := _weathered.get_noise_2d(x,z)
	var distance := Vector2(x,z).length()
	var ridge := _landform.get_noise_2d(x,z)
	var bend := _channel(z)
	var delta := absf(x-bend)+warp*.72
	# The rapids narrow at the head of the ravine.
	var course := smoothstep(2.97,31.,delta+1.92*sin(z*.086))
	var rise := smoothstep(9.,57.,distance+ridge*23.)*22.
	var crag := rise+23.*ridge+2.74*warp
	var top := -65.+maxf(5.,12.+crag)*course+3.9*ridge
	# Broad shelves of trees break up the occasional sheer wall.
	top += 4.6*float(smoothstep(11.,12.2,delta))*course
	top += 7.3*smoothstep(21.,23.,delta)*course
	top += (sin(top*.62+1.3*warp)+.3)*1.64*course
	top = minf(top,lerpf(-36.,-10.,smoothstep(21.,61.,distance)))
	top -= 47.*smoothstep(96.,142.,distance)
	# Hide both river ends under scree, even from the highest hook.
	if absf(z)>87. and absf(x)<53.:
		var bend_height := -51.+ridge*8.+warp*1.83
		var bank := smoothstep(87.,112.,absf(z)+warp*5.)*(1.-smoothstep(40.,53.,absf(x)))
		top = lerpf(top,maxf(top,bend_height),bank*(1.-smoothstep(120.,142.,absf(z))))
	return top


func _terrain():
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := CELLS+1
	_grid.resize(stride*stride)
	for j in stride:
		for i in stride:
			var x := (float(i)/float(CELLS)-.5)*WIDTH
			var z := (float(j)/float(CELLS)-.5)*WIDTH
			var altitude := _height(x,z)
			_grid[j*stride+i] = altitude
			st.add_vertex(Vector3(x,altitude,z))
			if i==0 or j==0:
				continue
			var q := j*stride+i
			for idx in [q-stride-1,q-stride,q,q-stride-1,q,q-1]:
				st.add_index(idx)
	st.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.name = "Banks"
	terrain.mesh = st.commit()
	terrain.material_override = bed
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func _surface(point: Vector2) -> Vector2:
	# Sample terrain heights with barycentric interpolation on the grid triangles.
	# Filter planting by slope.
	var cell := WIDTH/CELLS
	var grid := point/cell+Vector2.ONE*(CELLS*.5)
	var tile := grid.floor()
	var frac := grid-tile
	var index := int(tile.y)*(CELLS+1)+int(tile.x)
	var bottom := _grid[index]
	var top := _grid[index+CELLS+2]
	var slope := Vector2(_grid[index+1]-bottom,top-_grid[index+1])
	if frac.y>frac.x:
		slope = Vector2(top-_grid[index+CELLS+1],_grid[index+CELLS+1]-bottom)
	return Vector2(bottom+slope.dot(frac),slope.length()/cell)


func _stream():
	var water := MeshInstance3D.new()
	water.name = "Stream"
	var plane := PlaneMesh.new()
	plane.size = Vector2(76.,239.)
	water.mesh = plane
	water.position.y = RIVER
	water.material_override = rapids
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _thicket():
	# Follow contours in dense stands. Vary species within larger groups.
	for i in 5400:
		var d := sqrt(_dice.randf())*113.
		var point := Vector2.from_angle(_dice.randf()*TAU)*d
		var ground := _surface(point)
		var y := ground.x
		if y<RIVER+1.35 or ground.y>2.05:
			continue
		var patch := _landform.get_noise_2dv(point*.89+Vector2(9.,157.))
		var broadleaf := patch > _dice.randf_range(-.21,.18) or y< -52.
		var kind := _dice.randi_range(0,3)
		if broadleaf:
			kind += 4
			if kind==5 and patch<.152:
				kind = 4
		var size := _dice.randf_range(6.2,14.5) * (.77 if broadleaf else 1.)
		if y> -19.:
			size *= .82
		size *= lerpf(1.03,.49,smoothstep(.9,2.18,ground.y))
		var loc := Vector3(point.x,y-size*.17,point.y)
		sapling(loc,size,kind,_dice.randf_range(.71,1.16))


func sapling(loc: Vector3,height: float,variant: int,warmth := 1.):
	var spread := (.88 if variant>=4 else .54)*_dice.randf_range(.79,1.24)
	var b := Basis(Vector3.UP,_dice.randf()*TAU)
	b = b.scaled(Vector3(spread,1.,spread)*height)
	var power := _dice.randf_range(.44,1.12)
	_trees.append(Transform3D(b,loc))
	_variants.append(Color((variant+.5)*.125,power*warmth,power,power/warmth))


func _headwaters():
	# Plant past the valley rim to soften both saddles that hide the river ends.
	for side in [-1.,1.]:
		for i in 212:
			var point := Vector2(_dice.randf_range(-47.,47.),side*_dice.randf_range(106.,127.))
			var y := _surface(point).x
			if y<RIVER+.6:
				continue
			var size := _dice.randf_range(5.,13.)
			sapling(Vector3(point.x,y-size*.16,point.y),size,_dice.randi_range(0,3),.81)


func seal():
	if _trees.is_empty():
		return
	_headwaters()
	var cluster := _cluster()
	_stand("Wildwood",cluster,crowns,_trees,_variants,2.)
	_trees.clear()
	_variants.clear()


func _cluster() -> ArrayMesh:
	# The distant canopy is a curved surface with a central spine and
	# smaller, slightly raised lower boughs. Its pole follows elevation.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 4:
		for i in 3:
			var u := i*.5
			var v := j/3.
			var p := Vector3(u-.5,v,.273*sin(PI*u)*sin(PI*v)-.09+(.5-v)*.18)
			st.set_uv(Vector2(u,1.-v))
			st.add_vertex(p)
			if i>0 and j>0:
				var q := j*3+i
				for k in [-4,-3,0,-4,0,-1]:
					st.add_index(q+k)
	st.generate_normals()
	return st.commit()


func _stand(id: String,mesh: Mesh,mat: ShaderMaterial,poses: Array[Transform3D],colors: Array[Color],extent: float):
	var shapes := MultiMesh.new()
	shapes.transform_format = MultiMesh.TRANSFORM_3D
	shapes.use_custom_data = true
	shapes.mesh = mesh
	shapes.instance_count = poses.size()
	for i in poses.size():
		shapes.set_instance_transform(i,poses[i])
		shapes.set_instance_custom_data(i,colors[i])
	var display := MultiMeshInstance3D.new()
	display.multimesh = shapes
	display.name = id
	display.material_override = mat
	display.extra_cull_margin = extent
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)


func _banks():
	var field := FastNoiseLite.new()
	field.seed = 912
	field.frequency = .035
	field.fractal_octaves = 6
	field.fractal_gain = .57
	var motion := field.get_image(256,256)
	motion.generate_mipmaps()
	vapour.set_shader_parameter("vapor",ImageTexture.create_from_image(motion))
	var clouds: Array[Transform3D] = []
	var data: Array[Color] = []
	for j in 57:
		var a := j*2.39996
		var r := _dice.randf_range(17.,84.)
		var pos := Vector3(sin(a)*r,.0,cos(a)*r)
		pos.y = _dice.randf_range(-36.,-17.)+_height(pos.x,pos.z)*.24
		if j%4==1:
			pos.x = _channel(pos.z)+_dice.randf_range(-13.,13.)
			pos.y = _dice.randf_range(-53.,-33.)
		if j%7==6:
			pos.z = _dice.randf_range(-71.,-44.)
			pos.x = _dice.randf_range(-8.,12.)
			pos.y = _dice.randf_range(-43.,-19.)
		var span := _dice.randf_range(23.,54.)
		var shape := Vector3(span,span*_dice.randf_range(.32,.72),1.)
		clouds.append(Transform3D(Basis.from_scale(shape),pos))
		data.append(Color(_dice.randf(),_dice.randf(),_dice.randf(),_dice.randf_range(.24,.64)))
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	_stand("Veil",puff,vapour,clouds,data,21.)
