extends RefCounted

const Sweep := preload("res://scripts/forest_sweep.gd")
const Batch := preload("res://scripts/forest_mesh.gd")
const Plants := preload("res://scripts/forest_plants.gd")
const RANGE := {"grass": 23., "tuft": 31., "litter": 16., "roots": 54., "lace": 51., "cushion": 41.}
var rng := RandomNumberGenerator.new()
var growth := RandomNumberGenerator.new()
var patches := {}


func _init():
	rng.seed = 68029
	growth.seed = 61158


func _foot(arm: Sweep, row: float, angle: float) -> Transform3D:
	var i := floori(row)
	var j := fposmod(angle/TAU,1.)*arm.columns
	var column := floori(j)%arm.columns
	var next := (column+1)%arm.columns
	var start := arm.rows[i]
	var end := arm.rows[i+1]
	var x := row-i
	var z := j-floorf(j)
	var a := start.rim[column]
	var b := end.rim[column]
	var c := start.rim[next]
	var d := end.rim[next]
	var p := a+(b-a)*x+(c-a)*z
	var forward := a.direction_to(b)
	var normal := (c-a).cross(forward).normalized()
	if x+z>1.:
		p = d+(c-d)*(1.-x)+(b-d)*(1.-z)
		forward = c.direction_to(d)
		normal = (d-b).cross(forward).normalized()
	return Transform3D(Basis(forward,normal,forward.cross(normal)),p)


func _add(kind: String, foot: Transform3D, size: float, sink: float):
	var basis := foot.basis.rotated(foot.basis.y,growth.randf()*TAU).scaled_local(Vector3.ONE*size)
	var pose := Transform3D(basis,foot.origin-basis.y*sink)
	var cell := Vector3i((foot.origin/19.).floor())
	if not patches.has(kind):
		patches[kind] = {}
	if not patches[kind].has(cell):
		patches[kind][cell] = []
	patches[kind][cell].append(pose)


func _lip(arm: Sweep, landing: bool):
	var middle := arm.rows[12].center
	var main := absf(middle.x)<1. and middle.y>14. and absf(middle.z)<18.
	var bank := absf(middle.x)<1. and landing
	if absf(middle.x)>29. or middle.y< -8. or absf(middle.z)>38.:
		return
	for side: float in [-1.,1.]:
		for j in (13 if main else 6 if bank else 4):
			var row := growth.randf_range(4.1,17.8)
			var angle := side*growth.randf_range(1.32,2.22)
			var size := growth.randf_range(.73,1.66) if main else growth.randf_range(.46,1.18)
			var foot := _foot(arm,row,angle)
			if absf(foot.origin.x)<1.32 and not bank:
				continue
			for k in growth.randi_range(2,4):
				var at := row+growth.randf_range(-.34,.34)
				var shift := angle+growth.randf_range(-.26,.12)
				var spot := _foot(arm,at,shift)
				_add("cushion",spot,size*growth.randf_range(.42,1.42),.016)
			arm.shelter(row,angle,size*.86,.52,.93)
			if j%3!=0 and absf(foot.origin.x)>1.63:
				var anchor := foot.origin+foot.basis.y*.06
				var hang := Transform3D(Basis.IDENTITY,anchor)
				_add("lace",hang,size*.86,.0)
				if j%3==1:
					_add("roots",hang,size*growth.randf_range(.82,1.64),.0)
		if bank:
			for k in 41:
				var row := growth.randf_range(8.5,16.2)
				if row>11.28 and row<13.21:
					continue
				var angle := growth.randf_range(.028,.72)*side
				var spot := _foot(arm,row,angle)
				var size := growth.randf_range(.42,1.17)
				_add("cushion",spot,size,.016)
				arm.shelter(row,angle,size*.69,.62,.94)


func drape_forks(arm: Sweep, tine: Sweep):
	var middle := arm.rows[12].center
	var edge := absf(middle.x)<1.
	var rim := absf(middle.z)>49.
	var middle_bay := absf(middle.z)<2.
	if not (edge or rim or middle_bay):
		return
	var old := growth.state
	var hand := -1. if middle.z<.0 else 1.
	growth.seed = roundi(3456.+arm.phase*263.)
	var facing := -1. if edge else 1. if middle_bay or middle.z<.0 else -1.
	for j in (6 if edge else 4):
		var fork := j>=3
		var branch := tine if fork else arm
		var k: float = [5.1,7.65,9.25,2.12,4.55,6.07][j]
		if rim and fork:
			k = 4.82
		var front := -facing if rim and fork else facing
		var angle := front*(1.65+.35*sin(arm.phase+2.7*j))
		if j==1:
			angle += facing*.41
		var span := .87+.47*sin(j+arm.phase*2.34)
		if rim:
			span *= 1.27
		for i in 5:
			var row := k+.61*sin(i*1.65+j)
			var theta := angle+.24*cos(i*3.67+j+hand)
			var surface := _foot(branch,row,theta)
			var size := span*growth.randf_range(.62,1.32)
			_add("cushion",surface,size*1.34,.026)
			var hang := Transform3D(Basis.IDENTITY,surface.origin+surface.basis.y*.057)
			if i==1 or i==3:
				_add("lace",hang,size*1.57,.0)
			else:
				_add("roots",hang,size*1.94,.0)
			branch.shelter(row,theta,size*1.03,.57,.93)
	growth.state = old


func scatter(arm: Sweep, landing: bool):
	_lip(arm,landing)
	var pivot := arm.rows[12].center
	var hero := landing and absf(pivot.x)<1.
	for side: float in [-1.,1.]:
		for j in (13 if hero else 7 if landing else 5):
			var row := rng.randf_range(6.6 if hero else 4.8,17.3)
			var angle := rng.randf_range(.39,1.12)
			var size := rng.randf_range(.22,.57)
			for k in rng.randi_range(2,5):
				var at := row+rng.randf_range(-.32,.32)
				var theta := angle+rng.randf_range(-.104,.104)
				var spot := _foot(arm,at,theta*side)
				var kind := "tuft" if k==1 else "grass"
				_add(kind,spot,size*rng.randf_range(.53,1.37),.039)
			if j%2==1:
				var start := _foot(arm,row,side*rng.randf_range(1.26,1.72))
				if absf(start.origin.x)>4.8:
					start.origin -= start.basis.y*.076
					start.basis = Basis.IDENTITY
					_add("roots",start,rng.randf_range(.64,1.73),.0)
		if landing:
			for k in (36 if hero else 14):
				var row := rng.randf_range(9.2,15.2)
				var angle := rng.randf_range(.056,.71)*side
				var spot := _foot(arm,row,angle)
				_add("litter",spot,rng.randf_range(.52,1.43),.0)
		if hero:
			for k in 17:
				var row := rng.randf_range(9.1,15.3)
				if row>11.1 and row<13.36:
					continue
				var theta := rng.randf_range(.07,.48)*side
				_add("grass",_foot(arm,row,theta),rng.randf_range(.15,.47),.04)


static func _fallen() -> ArrayMesh:
	var leaf := Batch.new()
	for i in 14:
		var t := i/13.
		var f := clampf((t-.12)/.88,.0,1.)
		var breadth := .048*pow(maxf(.003,sin(PI*pow(f,.87))),.72)
		if i<2:
			breadth = .0019
		var p := Vector3((t-.5)*.249,-.001+.023*pow(absf(2.*t-1.),2.36),.019*sin(5.1*t))
		for j in 5:
			var side := (j-2.)*.5
			var edge := side*breadth*(1.+.075*sin(i*4.2+j))
			var twist := .24+.21*sin(i*.68+j)+.09*sin(6.1*i+j)
			var point := p+Vector3(absf(edge)*.57,absf(edge)*twist,edge)
			var n := Vector3(.27-.54*t,1.,-side*twist*1.38).normalized()
			var color := Color(.183,.048,.009).lerp(Color(.316,.162,.055),t)
			leaf.vertex(point,n,color,Vector2(5.01+.245*j,t))
	leaf.grid(14,5)
	return leaf.surface(null,.004)


static func _fringe() -> ArrayMesh:
	var mat := Batch.new()
	for j in 7:
		var angle := 2.39*j
		var span := .19+.92*pow(.5+.5*cos(2.51*j),1.31)
		var side := Vector3.RIGHT.rotated(Vector3.UP,angle)
		var front := Vector3.UP.cross(side)
		var start := side*.079+Vector3.UP*.167
		var branch := Vector3.ZERO
		for i in 12:
			var t := i/11.
			var radius := (.011+.005*cos(angle))*pow(1.02-t,.68)
			var p := start+Vector3.DOWN*t*(span+.167)
			p += side*(.043*sin(7.34*t+angle)+.087*t*t)
			p += front*(.038*cos(9.92*t+angle)+.012*sin(23.3*t))
			var tint := Color(.059,.03,.011).lerp(Color(.16,.147,.056),t)
			for k in 4:
				var dir := side.rotated(Vector3.UP,k*TAU/3.+t*1.7)
				mat.vertex(p+radius*dir,dir,tint,Vector2(6.01+.32*k,t))
			if i==5:
				branch = p
		mat.grid(12,4)
		for i in 7:
			var t := i/6.
			var p := branch+side*t*(.12-.075*sin(4.85*t+angle))
			p += front*(.041*t*cos(8.55*t+angle))
			p.y -= (.17+.25*span)*t
			for k in 2:
				var tint := Color(.093,.064,.017).lerp(Color(.24,.26,.089),t)
				var point := p+front*(.005-.0046*t)*(2.*k-1.)
				mat.vertex(point,side,tint,Vector2(6.01+.98*k,(5.+4.*t)/11.))
		mat.grid(7,2)
	return mat.surface(null,.004)


static func _cushion() -> ArrayMesh:
	var mound := Batch.new()
	for i in 6:
		var v := i/5.
		var f := maxf(.001,sin(PI*.5*v))
		for j in 15:
			var angle := TAU*j/14.
			var lobe := .73+.11*sin(angle*3.+.22*v)+.067*sin(7.*angle)+.087*cos(5.*angle-.35*v)
			var face := Vector3(cos(angle),.0,sin(angle))
			var h := .073*lobe+.013*sin(3.*angle+v*5.8)*f+.019*sin(angle*6.+1.4*v)*f-.074*pow(f,4.)-.042*v*v*v
			var p := face*Vector3(.52,.0,.31)*f*lobe+Vector3.UP*h
			var color := Color(.28,.23,.17).lerp(Color(.036,.029,.024),pow(v,2.41))
			var normal := Vector3.UP.lerp(face,pow(v,2.63)).normalized()
			mound.vertex(p,normal,color,Vector2(7.5+p.x, .5+p.z*1.2))
	mound.grid(6,15)
	for j in 17:
		var point_index := (5*j+1)%14
		var angle := TAU*point_index/14.
		var face := Vector3(cos(angle),.0,sin(angle))
		var side := Vector3.UP.cross(face)
		var foot := mound.points[(1+j%3)*15+point_index]-Vector3.UP*.014
		var tall := .066+.038*cos(5.1*j)
		for k in 3:
			var dir := face.rotated(Vector3.UP,k*1.77)
			for i in 3:
				var v := i*.5
				var p := foot+Vector3.UP*(.002+tall*v)+.058*dir*v*v
				var tone := Color(.019,.028,.003).lerp(Color(.17,.243,.033),v)
				var width := .007*(1.03-v*v)
				var n := dir.lerp(Vector3.UP,.46*v).normalized()
				for s in 2:
					mound.vertex(p+side*width*(s*2.-1.),n,tone,Vector2(2.01+.98*s,v))
			mound.grid(3,2)
	return mound.surface(null,.0022)


static func _lace() -> ArrayMesh:
	var fern := Batch.new()
	for j in 3:
		var angle := 2.19*j
		var face := Vector3.FORWARD.rotated(Vector3.UP,angle)
		var side := Vector3.UP.cross(face)
		var previous := Vector3.UP*.11
		var span := .94-.17*j
		var steps := 14-j*2
		for i in steps:
			var t := float(i+1)/steps
			var wave := sin(t*PI)
			var offset := (.21+.081*cos(3.6*j))*t+.085*wave+.014*sin(8.2*t+angle)*t
			var p := face*offset+Vector3.UP*(.11-.2*t-.83*pow(t,1.5)*span)
			p += side*(.037*(sin(7.25*t+angle)-sin(angle))+.13*pow(t,2.4))
			var dir := previous.direction_to(p)
			var axis := dir.cross(side).normalized()
			for vertex: Vector3 in [previous,p]:
				for k in 2:
					var edge := (.01-.005*t)*(k*2.-1.)
					fern.vertex(vertex+side*edge,axis,Color(.084,.113,.017),Vector2(8.01+k*.98,t))
			fern.grid(2,2)
			var outward := side.rotated(dir,.69*sin(4.8*t+2.57*j))
			var light := .49+.46*wave+.11*sin(8.3*t)
			if i>0:
				for s: float in [-1.,1.]:
					var size := (.019+.119*pow(maxf(.001,wave),.62))*span*(1.+.24*cos(2.78*i+3.16*j+s))
					var root := previous.lerp(p,.5+.19*s)
					var blade := (outward*s+dir*.69+face*.17).normalized()
					var normal := blade.cross(dir)*s
					var tint := Color(.071,.166,.021).lerp(Color(.32,.408,.048),t*.68)
					for m in 4:
						var v := m/3.
						var at := root+blade*(size*v)+axis*(.021*sin(3.83*v))+Vector3.DOWN*.029*v*v
						var half_width := (.0014+.022*sin(v*PI))*(.47+wave*.63)*(1.16-.53*v)
						for k in 2:
							var point := at+dir*half_width*(k*2.-1.)
							fern.vertex(point,(normal+axis*.56*cos(v*PI)).normalized(),tint*(light*(.38+.79*v)),Vector2(.01+k*.98,v))
					fern.grid(4,2)
			previous = p
	return fern.surface(null,.0037)


func models() -> Dictionary:
	var forms := Plants.new().models
	return {"grass":forms.grass,"tuft":forms.tuft,"litter":_fallen(),"roots":_fringe(),"cushion":_cushion(),"lace":_lace()}


func plant(parent: Node3D):
	var kit := models()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/violet_floor.gdshader")
	material.set_shader_parameter("moss",preload("res://assets/forest/moss.png"))
	material.set_shader_parameter("leaf_skin",preload("res://assets/forest/reach/leaf_skin.png"))
	material.set_shader_parameter("shade_map",preload("res://assets/forest/cluster.png"))
	for kind: String in patches:
		var reach: float = RANGE[kind]
		for section: Array in patches[kind].values():
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = kit[kind]
			batch.instance_count = section.size()
			for i in section.size():
				batch.set_instance_transform(i,section[i])
			var inst := MultiMeshInstance3D.new()
			inst.name = kind.capitalize()
			inst.multimesh = batch
			inst.material_override = material
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.lod_bias = .24
			inst.visibility_range_end = reach+batch.get_aabb().size.length()*.5
			inst.set_instance_shader_parameter("extent",reach)
			parent.add_child(inst)
