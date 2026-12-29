extends RefCounted

const Batch := preload("res://scripts/forest_mesh.gd")
const Sweep := preload("res://scripts/forest_sweep.gd")
const Giant := preload("res://scripts/violet_giant.gd")
const CROWN := preload("res://assets/models/reach_crown.glb")
const HIGH_CROWN := preload("res://assets/models/reach_high_crown.glb")
const EMERGENT := preload("res://assets/models/reach_emergent.glb")
const STRANGLER := preload("res://assets/models/reach_strangler.glb")
const FALL := Vector3(43,32,-159)
const BANKS := [
	Vector4(-48.,-11.,-29.,16.), Vector4(-36.,2.,-20.,14.),
	Vector4(-23.,8.7,-12.,10.7), Vector4(-11.6,2.4,-7.8,6.8),
	Vector4(.0,.38,-11.6,11.4), Vector4(11.7,4.7,-9.8,7.8),
	Vector4(23.,15.,-12.3,11.1), Vector4(37.,7.8,-24.,13.4),
	Vector4(50.,-4.6,-29.,16.2)
]
const STRATA := [
	Vector2(.0,.01), Vector2(.32,.46), Vector2(.91,.78), Vector2(1.71,1.),
	Vector2(3.73,1.06), Vector2(4.54,.89), Vector2(7.6,.92), Vector2(9.4,1.09),
	Vector2(12.1,1.13), Vector2(14.3,.96), Vector2(17.5,1.01), Vector2(21.3,1.29),
	Vector2(24.6,1.24), Vector2(29.3,1.08), Vector2(34.,1.21), Vector2(39.8,1.48),
	Vector2(54.6,1.39), Vector2(68.7,1.64), Vector2(92.,1.85), Vector2(145.,2.13),
	Vector2(231.,2.86)
]
const GROVE := [
	Vector4(-125.,118.,-144.,1.48), Vector4(-47.,24.,-207.,1.39),
	Vector4(-12.,97.,-252.,1.76), Vector4(57.,51.,-247.,1.38),
	Vector4(73.,137.,-342.,1.51), Vector4(-139.,126.,221.,1.67),
	Vector4(-27.,47.,192.,1.23), Vector4(41.,117.,236.,1.46),
	Vector4(158.,51.,-241.,1.32), Vector4(292.,122.,27.,2.02),
	Vector4(-281.,68.,87.,1.57), Vector4(-178.,88.,-151.,1.26)
]
const SKYLINE := [
	Vector4(-32.,157.,-347.,1.53), Vector4(8.,136.,-287.,.82),
	Vector4(-12.,-42.,-177.,.92), Vector4(-153.,68.,-269.,1.31),
	Vector4(166.,132.,-215.,1.64), Vector4(-127.,162.,-313.,1.82),
	Vector4(-56.,89.,219.,1.39), Vector4(16.,6.,205.,1.12),
	Vector4(81.,128.,211.,1.41)
]
var shade := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var layers: Dictionary[PackedScene,ArrayMesh] = {}


func build(parent: Node3D, crowns: Array[Transform3D]):
	rng.seed = 60214
	shade.shader = preload("res://shaders/violet_distance.gdshader")
	shade.set_shader_parameter("foliage",preload("res://assets/forest/cluster.png"))
	shade.set_shader_parameter("cloud",preload("res://assets/forest/moss.png"))
	shade.set_shader_parameter("waterfall",FALL)
	var high: Array[Transform3D] = []
	var lower: Array[Transform3D] = []
	for pose in crowns:
		if pose.origin.y>36. or pose.origin.slide(Vector3.UP).length()>62.:
			high.append(pose)
		else:
			lower.append(pose)
	_layer(parent,CROWN,lower,"Canopy")
	_layer(parent,HIGH_CROWN,high,"Emergent")
	_waterfall(parent)
	var forest: Array[Transform3D] = []
	var spires: Array[Transform3D] = []
	for site: Vector4 in GROVE:
		forest.append(_tree(Vector3(site.x,site.y,site.z),site.w))
	for site: Vector4 in SKYLINE:
		spires.append(_tree(Vector3(site.x,site.y,site.z),site.w))
	for i in 14:
		var a := TAU*(i+rng.randf_range(-.41,.41))/14.
		var peak := Vector3.FORWARD.rotated(Vector3.UP,a)*rng.randf_range(327.,445.)
		peak.y = rng.randf_range(69.,219.)+34.*cos(3.41*a)
		forest.append(_tree(peak,rng.randf_range(1.55,3.06)))
	for band in 3:
		var count := 18+8*band
		for i in count:
			var angle := TAU*(i+rng.randf_range(-.32,.32))/count
			var radius := 183.+band*61.+rng.randf_range(-7.,12.)
			var at := Vector3.FORWARD.rotated(Vector3.UP,angle)*radius
			at.y = -48.+band*42.+33.*sin(5.*angle+.42)+rng.randf_range(-42.,34.)
			if (at-FALL).slide(Vector3.UP).length()<53.:
				continue
			forest.append(_tree(at,rng.randf_range(.89,1.57)))
	_layer(parent,EMERGENT,forest.filter(_visible),"Highlands")
	_layer(parent,STRANGLER,spires,"Overstory")
	var valley: Array[Transform3D] = []
	for i in 56:
		var at := Vector3.FORWARD.rotated(Vector3.UP,i*2.39996)*sqrt(i+.5)*28.
		at.y = -222.+24.*sin(i*1.63)+rng.randf_range(-21.,15.)
		valley.append(_tree(at,rng.randf_range(1.02,1.82)))
	_layer(parent,EMERGENT,valley,"Lowlands")


func _visible(pose: Transform3D) -> bool:
	var radial := pose.origin.slide(Vector3.UP)
	for giant: Vector3 in Giant.PARENTS:
		var axis := giant.slide(Vector3.UP)
		var closest := Geometry3D.get_closest_point_to_segment(axis,Vector3.ZERO,radial)
		if axis.distance_to(closest)<giant.y*.66:
			return false
	return true


func _tree(at: Vector3, scale_by: float) -> Transform3D:
	var reach := Vector3(scale_by,scale_by*rng.randf_range(.77,1.22),scale_by*rng.randf_range(.74,1.28))
	var frame := Basis(Vector3.UP,TAU*rng.randf()).scaled_local(reach)
	var lean := .061*sin(.139*at.x+.097*at.z)
	frame.y += at.cross(Vector3.UP).normalized()*reach.y*lean
	return Transform3D(frame,at)


func _fringe(mesh: Mesh, canopy: bool) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	if not canopy:
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for j in points.size():
			var p := points[j]
			var low := smoothstep(17.,107.,-p.y)
			var spread := smoothstep(5.,33.,p.slide(Vector3.UP).length())
			p.x += low*(4.21*sin(.034*p.y)+1.31*cos(.073*p.y))
			p.z += low*2.8*cos(.046*p.y)
			p.y += spread*(.12*p.x-.08*p.z+2.46*sin(.14*p.z+.071*p.x))
			points[j] = p
		data[Mesh.ARRAY_VERTEX] = points
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var outer := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var family := uv[indices[i]].x
		if family<.5 or family>1.5:
			outer.append(indices[i])
			outer.append(indices[i+1])
			outer.append(indices[i+2])
	var result := ArrayMesh.new()
	var lods := {}
	lods[.012 if canopy else .11] = outer
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
	return result


func _layer(parent: Node3D, model: PackedScene, poses: Array[Transform3D], label: String):
	if not layers.has(model):
		var source := model.instantiate()
		var mesh: Mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh
		layers[model] = mesh if model==HIGH_CROWN else _fringe(mesh,model==CROWN)
		source.free()
	var group := Node3D.new()
	group.name = label
	parent.add_child(group)
	var cells := {}
	var crown := model==CROWN or model==HIGH_CROWN
	var span := Vector3(28.,21.,28.) if crown else Vector3(96.,132.,96.)
	for pose in poses:
		var cell := Vector3i((pose.origin/span).floor())
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(pose)
	for section: Array in cells.values():
		_batch(group,layers[model],section,.22 if model==CROWN else .28)


func _batch(parent: Node3D, mesh: Mesh, poses: Array, detail: float):
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var layer := MultiMeshInstance3D.new()
	layer.multimesh = batch
	layer.material_override = shade
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.lod_bias = detail
	parent.add_child(layer)


func _ledge(top: Vector3, radius: float, phase: float, row: int, angle: float) -> Vector3:
	var band: Vector2 = STRATA[row]
	var drop := band.x*(.93+.14*sin(phase))
	var crack := .11*sin(5.*angle+phase)+.062*cos(8.*angle-1.26*phase)
	var wear := .13*cos(.37*drop+phase+3.*angle)+.055*sin(.74*drop-7.*angle)
	var span := radius*band.y*(1.+crack+wear)
	var p := top+span*Vector3(cos(angle),.0,sin(angle))
	p.x += .13*drop*cos(phase)+1.14*sin(.34*drop+phase)
	p.z += minf(drop,52.)*(.11+.09*cos(phase))
	p.y += band.y*(1.3*sin(3.*angle+phase)-.17*(p.x-top.x))-drop
	var channel := smoothstep(4.8,10.2,absf(p.x))
	p.y = lerpf(minf(p.y,.21+.061*p.x),p.y,channel)
	p.z = lerpf(minf(p.z,-1.42-.12*p.y),p.z,channel)
	return FALL+p


func _outcrop(wall: Batch, top: Vector3, radius: float, phase: float):
	var last := STRATA.size()-1
	for k in STRATA.size():
		for j in 19:
			var a := TAU*j/18.
			var p := _ledge(top,radius,phase,k,a)
			var edge := _ledge(top,radius,phase,k,a+.1)-_ledge(top,radius,phase,k,a-.1)
			var below := _ledge(top,radius,phase,mini(k+1,last),a)
			var above := _ledge(top,radius,phase,maxi(k-1,0),a)
			var n := edge.cross(below-above).normalized()
			var seam := .64+.14*cos(5.*a+phase)+.18*sin(1.36*k+phase)
			wall.vertex(p,n,Color.WHITE,Vector2(3.,seam))
	wall.grid(STRATA.size(),19,true)


func _ivy(wall: Batch, root: Vector3, phase: float):
	for j in 3:
		var s := phase+j*2.4
		var length := 3.64+2.84*sin(s)
		var axis := Vector3(cos(s),.0,sin(s))
		var at := root+axis*1.76
		for k in 6:
			var t := k/5.
			var p := at+Vector3(.34*sin(4.*t+s),-length*t,1.47*t+.34*cos(s+t*5.))
			var side := Vector3.RIGHT.lerp(axis,.31)*(.35-.28*t)
			for u in [0.,1.]:
				wall.vertex(p+side*(u*2.-1.),Vector3.BACK,Color(.0,.07,.0),Vector2(2.+.98*u,1.-t))
		wall.grid(6,2)


func _thicket(crowns: Array[Transform3D], at: Vector3, radius: float, phase: float):
	var basis := Basis(Vector3.UP,phase)
	basis = basis.rotated(basis.x,.29*cos(phase)).rotated(basis.z,.18*sin(phase*1.1))
	var scale_by := Vector3(radius,radius*(1.18+.56*cos(phase)),.92*radius)
	crowns.append(Transform3D(basis.scaled_local(scale_by),at))


func _timber(wall: Batch, points: Array, widths: Array, phase: float, steps := 6):
	var branch := Sweep.new(points,widths,Sweep.Kind.BRANCH,phase,steps,2)
	for ring in branch.rows:
		for j in steps+1:
			var p := ring.rim[j%steps]
			wall.vertex(p,ring.center.direction_to(p),Color.WHITE,Vector2.ZERO)
	wall.grid(branch.rows.size(),steps+1)


func _spray(wall: Batch, root: Vector3, phase: float, span: float, count: int):
	for i in count:
		var a := phase+2.4*i
		var out := Vector3(cos(a),.0,sin(a))
		var side := out.cross(Vector3.UP)*span
		var top := root+span*(out+Vector3.UP*(.83+.28*sin(2.7*a)))
		var normal := out.lerp(Vector3.UP,.61).normalized()
		var paint := Color(.0,.16+.08*cos(a),.0)
		wall.vertex(root-side*.51,normal,paint,Vector2(2.,.0))
		wall.vertex(root+side*.51,normal,paint,Vector2(2.98,.0))
		wall.vertex(top-side,normal,paint,Vector2(2.,1.))
		wall.vertex(top+side,normal,paint,Vector2(2.98,1.))
		wall.grid(2,2)


func _bank_tree(wall: Batch, crowns: Array[Transform3D], west: bool, scale_by: float):
	var root := FALL+(Vector3(-23.,7.,-11.) if west else Vector3(23.,13.,-10.))
	var x := Vector3.RIGHT*scale_by*(1. if west else -1.)
	var y := Vector3.UP*scale_by
	var z := Vector3.BACK*scale_by
	var shoulder := root+1.9*x+7.3*y+.7*z
	var neck := shoulder-1.1*x+4.7*y+1.3*z
	var lead := neck-3.8*x+4.4*y+z
	var high := lead+1.6*x+6.4*y-2.6*z
	_timber(wall,[root-6.*y,root,root+4.*y+.67*x,shoulder,neck,lead,high],
			[4.3,3.8,2.16,2.26,1.72,1.06,.19],3.1,9)
	_thicket(crowns,high,5.43*scale_by,root.x)
	var bases := [shoulder,neck,neck,lead]
	var limbs := [
		Vector3(18.,7.,3.), Vector3(-16.,8.3,-6.2), Vector3(11.,9.7,-7.6), Vector3(-8.,6.4,8.)
	] if west else [
		Vector3(-14.,11.,2.8), Vector3(15.,6.6,4.7), Vector3(-16.,8.1,-3.), Vector3(9.,7.,-4.)
	]
	for j in limbs.size():
		var base: Vector3 = bases[j]
		var shape: Vector3 = limbs[j]
		var reach := x*shape.x+z*shape.z
		var rise := y*shape.y
		var side := reach.cross(Vector3.UP).normalized()
		var phase := root.z+j*2.4
		var elbow := base+reach*.21+rise*.51+side*1.74
		var fork := base+reach*.46+rise*.72-side*.87
		var crook := base+reach*.73+rise*.66+side*.73
		var tip := base+reach+rise
		var size := 1.59-.23*j
		_timber(wall,[base,elbow,fork,crook,tip],[size,.8*size,.61*size,.31*size,.13],phase)
		var top := fork+reach*.25+side*(4.6*cos(phase))+y*5.18
		var bend := fork.lerp(top,.45)+y*1.26+side
		_timber(wall,[fork,bend,top],[.54*size,.35*size,.07],phase+.74,5)
		var spur := elbow+reach*.11-side*2.46+y*(3.85+1.2*cos(phase))
		var bud := crook+reach*.19+side*3.91+y*(2.94+1.3*sin(phase))
		_timber(wall,[elbow,elbow.lerp(spur,.57)-y*.41+side*.72,spur],[.32,.19,.027],phase,4)
		_timber(wall,[crook,crook.lerp(bud,.42)+y*.97,bud],[.21,.13,.031],phase-.92,4)
		_spray(wall,spur,phase,2.34*scale_by,2)
		_spray(wall,bud,phase+.91,1.93*scale_by,2)
		if j%2==0:
			_spray(wall,fork+y*.73,phase-1.04,1.77*scale_by,3)
		_thicket(crowns,tip,scale_by*(4.67+1.3*sin(phase)),phase)
		_thicket(crowns,top,scale_by*(3.17+.83*cos(phase)),phase*1.52)


func _waterfall(parent: Node3D):
	var wall := Batch.new()
	var crowns: Array[Transform3D] = []
	for i in BANKS.size():
		var site: Vector4 = BANKS[i]
		var top := Vector3(site.x,site.y,site.z)
		var phase := 2.4*i+.72
		var r := site.w*rng.randf_range(.91,1.07)
		if i!=4:
			top.y += rng.randf_range(-1.24,1.42)
		_outcrop(wall,top,r,phase)
		if i in [1,7]:
			_bank_tree(wall,crowns,i==1,rng.randf_range(.93,1.12) if i==1 else rng.randf_range(.66,.87))
		for k in 7:
			var a := PI*.5+rng.randf_range(-.84,.84)
			var turn := rng.randf_range(.0,TAU)
			var size := rng.randf_range(2.74,6.03)
			if i==4:
				continue
			var row := 1+floori(k*2.42)
			var seat := _ledge(top,r,phase,row,a)
			var room := absf(seat.x-FALL.x)-6.2
			if room<2.9:
				continue
			size = minf(size,.51*room)
			_thicket(crowns,seat,size,turn)
			if k in [1,3,5]:
				_ivy(wall,seat,turn)
	for i in 6:
		var bank: Vector4 = BANKS[3 if i%2==0 else 5]
		var side := signf(bank.x)
		var lip := FALL+Vector3(side*(7.8+1.24*i),-.47*i+sin(i),-4.3+1.3*cos(i))
		_thicket(crowns,lip,1.87+.34*i,2.4*i)
	_thicket(crowns,FALL+Vector3(15.7,14.2,-7.6),3.58,1.4)
	_thicket(crowns,FALL+Vector3(15.8,11.,-3.9),2.48,-.76)
	_layer(parent,CROWN,crowns,"WaterfallRim")
	wall.add_mesh(parent,"Escarpment",shade,.0,false)
	var flow := Batch.new()
	for i in 41:
		var t := pow(float(i)/40.,1.42)
		for j in 9:
			var u := float(j)/8.
			var span := (u-.5)*(26.4+17.6*t)
			var position := FALL+Vector3(span+.92*sin(t*6.),1.27-108.*t,-8.+14.*(1.-exp(-67.*t))+19.*t)
			flow.vertex(position,Vector3.BACK,Color.WHITE,Vector2(u,t))
	flow.grid(41,9)
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/violet_water.gdshader")
	water.set_shader_parameter("cloud",preload("res://assets/forest/moss.png"))
	flow.add_mesh(parent,"Cascade",water,.0,false)
