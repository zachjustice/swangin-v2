extends RefCounted

const Sweep := preload("res://scripts/forest_sweep.gd")
const Batch := preload("res://scripts/forest_mesh.gd")
const MODELS := {
	"sail": preload("res://assets/models/reach_sail.glb"),
	"lanterns": preload("res://assets/models/reach_lanterns.glb"),
	"aroid": preload("res://assets/models/reach_aroid.glb"),
	"ivy": preload("res://assets/models/reach_ivy.glb"),
	"frond": preload("res://assets/models/reach_frond.glb"),
	"laurels": preload("res://assets/models/reach_laurels.glb"),
	"star": preload("res://assets/models/reach_star.glb"),
	"torch": preload("res://assets/models/reach_torch.glb"),
	"spray": preload("res://assets/models/reach_spray.glb"),
	"fern": preload("res://assets/models/reach_fern.glb"),
	"fiddle": preload("res://assets/models/reach_fiddle.glb"),
	"orchid": preload("res://assets/models/reach_orchid.glb"),
	"anemone": preload("res://assets/models/reach_anemone.glb"),
	"bells": preload("res://assets/models/reach_bells.glb"),
	"shelf": preload("res://assets/models/reach_shelf.glb")
}
const BLOOMS := [
	["orchid","fiddle","fern","anemone","frond","bells","fern","star"],
	["torch","fern","fiddle","frond","star","torch","fern","orchid"],
	["bells","anemone","frond","fern","fiddle","fern","star","anemone"]
]
const CELL_SIZE := 22.
const SHELF_RANGE := Vector2(60.,83.)
var material := ShaderMaterial.new()
var leaflets := ShaderMaterial.new()
var wood := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var grove := RandomNumberGenerator.new()
var groups := {}
var shelf_roots: Array[Vector3] = []
var vines := Batch.new()
var floor_cover := preload("res://scripts/violet_floor.gd").new()
var crowns: Array[Transform3D] = []


func _init():
	wood.shader = preload("res://shaders/violet_twigs.gdshader")
	wood.set_shader_parameter("rind",preload("res://assets/forest/reach/bark_brown_02_diff_2k.jpg"))
	leaflets.shader = preload("res://shaders/violet_leaflets.gdshader")
	leaflets.set_shader_parameter("foliage",preload("res://assets/forest/cluster.png"))
	leaflets.set_shader_parameter("shade_map",preload("res://assets/forest/cluster.png"))
	rng.seed = 7946
	grove.seed = 21872
	material.shader = preload("res://shaders/violet_garden.gdshader")
	material.set_shader_parameter("leaf_skin",preload("res://assets/forest/reach/leaf_skin.png"))
	material.set_shader_parameter("shade_map",preload("res://assets/forest/cluster.png"))


func _put(kind: String, p: Vector3, toward: Vector3, size: float, tilt := .0):
	if kind!="shelf":
		for foot in shelf_roots:
			if foot.distance_squared_to(p)<6.25:
				return
	var basis := Basis.looking_at(toward.slide(Vector3.UP).normalized(),Vector3.UP,true)
	basis = basis.rotated(basis.x,tilt).scaled(Vector3.ONE*size)
	var cell := Vector3i((p/CELL_SIZE).floor())
	if not groups.has(kind):
		groups[kind] = {}
	if not groups[kind].has(cell):
		groups[kind][cell] = []
	groups[kind][cell].append(Transform3D(basis,p))


func trunk(stem: Sweep, slot: int):
	var face := -stem.rows[20].center.slide(Vector3.UP).normalized()
	var seed_angle := stem.angle_at(20,face)
	for level in 6:
		var row := 12.3+level*3.94+rng.randf_range(-.71,.69)
		var theta := seed_angle+2.39*level+slot*.48
		if level==3:
			theta = seed_angle+(1.29 if slot==0 else .37*cos(slot))
		elif level==4 and slot==6:
			theta += .98
		var spread := rng.randf_range(1.18,2.43)
		if slot==2 and level==5:
			_large_shelves(stem,seed_angle-.63)
			continue
		for i in 4:
			var scale_by: float = spread*[.68,1.,.46,.31][i]*(1.+.21*cos(i+level+slot))
			var k := row+(i-1.2)*(.5+.11*sin(level*3.4+slot))
			var angle := theta+.31*sin(2.7*i+.81*slot+level)
			var root := stem.point(k,angle)
			var normal := stem.rows[roundi(k)].center.direction_to(root).slide(Vector3.UP).normalized()
			var pitch := rng.randf_range(-.1,.13)
			_put("shelf",root-normal*.15,normal,scale_by,pitch)
			stem.shelter(k,angle,scale_by*1.96,.21,.98)
			var rise := scale_by/maxf(.1,stem.rows[floori(k)+1].arc-stem.rows[floori(k)].arc)
			if i in [1,2]:
				var bed := stem.point(k+.67*rise,angle)
				_put("aroid" if i==1 else "spray",bed,normal,.73*scale_by,-.26)
				_put("bells" if i==1 else "fern",bed,normal,.69*scale_by,.05)
			elif i==0:
				_put("ivy",stem.point(k-.66*rise,angle),normal,1.32*spread,.04)
	for side in [-1.,1.]:
		_climber(stem,seed_angle+side*(1.32 if slot==0 else .8+.32*sin(slot*1.3)),slot)
	if slot in [0,1]:
		_fans(stem,seed_angle-.62)


func _large_shelves(stem: Sweep, theta: float):
	for fan: Vector3 in [
		Vector3(28.79,.39,1.73),Vector3(29.53,-.48,2.97),
		Vector3(30.92,.16,4.25),Vector3(32.39,-.29,2.46)
	]:
		var angle := theta+fan.y
		var root := stem.point(fan.x,angle)
		var normal := stem.rows[roundi(fan.x)].center.direction_to(root).slide(Vector3.UP).normalized()
		var pitch := rng.randf_range(-.1,.13)-.18
		_put("shelf",root-normal*.15,normal,fan.z,pitch)
		stem.shelter(fan.x,angle,fan.z*1.96,.21,.98)
		if fan.z>2.5:
			shelf_roots.append(root)
		if fan.y<-.4:
			_tresses(root+normal*.11,normal.cross(Vector3.UP),15.24,2.16)
		elif fan.z<2.:
			_put("ivy",stem.point(fan.x-.43,angle),normal,1.39,.23)
	for bed: Vector4 in [
		Vector4(29.75,.34,1.68,.0),Vector4(28.76,-.3,1.08,.74),Vector4(31.84,1.24,1.52,1.04)
	]:
		var root := stem.point(bed.x,theta+bed.y)
		var normal := stem.rows[roundi(bed.x)].center.direction_to(root).slide(Vector3.UP).normalized()
		_put("frond",root,normal,bed.z,.64)
		_put("aroid",root,normal.rotated(Vector3.UP,.81),.67*bed.z,.21)
		if bed.w>.0:
			_put("ivy",root,normal,bed.w,.26)


func _fans(stem: Sweep, theta: float):
	for fan: Vector3 in [
		Vector3(30.83,-.28,1.43),Vector3(30.41,.06,1.97),Vector3(30.16,.49,1.18),
		Vector3(30.09,-.37,1.19),Vector3(29.7,-.06,.93),Vector3(29.36,.26,1.68),
		Vector3(28.88,.53,.86),Vector3(28.57,-.08,1.34)
	]:
		var row := fan.x
		var angle := theta+fan.y
		var root := stem.point(row,angle)
		var outward := stem.rows[roundi(row)].center.direction_to(root).slide(Vector3.UP).normalized()
		_put("shelf",root-outward*.29,outward,fan.z,.08+.12*sin(row*3.76))
		stem.shelter(row,angle,fan.z*1.57,.13,.97)
		if fan.z>1.3:
			_put("laurels",root+Vector3.UP*fan.z*.38,outward.rotated(Vector3.UP,.58),.96,.54)


func _climber(stem: Sweep, theta: float, slot: int):
	var phase := grove.randf()*TAU
	var points := []
	var radii := []
	for i in 44:
		var t := i/43.
		var row := 11.42+t*22.61
		var angle := theta+.47*sin(t*8.4+phase)+.14*cos(t*19.+phase*2.)
		var root := stem.point(row,angle)
		var outward := stem.rows[roundi(row)].center.direction_to(root).slide(Vector3.UP).normalized()
		var offset := .11+.12*sin(i*.87) if i>0 and i<43 else -.17
		points.append(root+outward*offset)
		radii.append(.17-.129*t)
		if i%7==3:
			var spread := grove.randf_range(1.28,2.5)
			var turn := outward.rotated(Vector3.UP,grove.randf_range(-.81,.81))
			_put("aroid",root,turn,spread,.4)
			_put("frond",root+Vector3.UP*.16,outward,spread*.97,.28)
			_put("torch" if slot%3==0 else "bells",root,turn,.85*spread,.44)
			stem.shelter(row,angle,spread*1.2,.64)
		elif i%3==0 or i%7==4:
			var side := .96 if i%2 else -.96
			var facing := outward.rotated(Vector3.UP,side)
			_put("laurels" if i%2 else "spray",points[-1],facing,grove.randf_range(.73,1.27),.53)
	var runner := Sweep.new(points,radii,Sweep.Kind.BRANCH,phase,5,1)
	runner.bake(vines,1,.34)


func ridge(rib: Sweep, lead: Vector3, index: int):
	var side := lead.cross(Vector3.UP)
	var phase := index*1.67+rib.phase
	for i in 3:
		var k := 6+i*6+index%4
		var origin := rib.rows[k]
		var outward := lead.rotated(Vector3.UP,.63*sin(phase+i))
		var angle := rib.angle_at(k,outward)
		var root := rib.point(k,angle)-outward*.14
		var size := 1.67+.81*sin(phase+i*1.76)
		if root.y>6. and size>2.:
			size = .62
		_put("sail" if index%3==1 else "aroid",root,outward,size,.58)
		_put("ivy",root,side.rotated(Vector3.UP,.48),size*1.49,.0)
		if (index+i)%3==0:
			_put("frond",root,outward,size*1.38,.82)
			_put("lanterns",root+outward*.56*size+Vector3.UP*.33*size,outward,size*1.07,.78)
		if i==1 and index%2==0:
			_tresses(root+lead*.24,side,14.+8.*size,phase)


func pendant(arm: Sweep, index: int):
	var at := arm.rows[2]
	var height := at.center.y
	var radial := at.center.slide(Vector3.UP)
	var length := 17.+11.*cos(index*1.46+at.center.x*.25)
	if radial.length()>52.:
		length += 21.
	if absf(at.center.x)<12. or radial.length()<26.:
		length = minf(length,height-25.)
	if length>5.:
		var angle := arm.angle_at(2,Vector3.DOWN)
		_tresses(arm.point(2,angle)+Vector3.UP*.19,at.side,length,arm.phase)


func _tresses(at: Vector3, side: Vector3, length: float, phase: float):
	var crosswind := Vector3(.82,.0,.43)
	for i in 3:
		var angle := phase+2.4*i
		var root := at+side*(i-2)*.15
		var reach := length*(1. if i==0 else .47+.32*sin(angle))
		var direction := side*cos(angle)+crosswind*sin(angle)
		var width := (.147 if i==0 else .039+.023*cos(angle))*clampf(length*.09,.48,1.46)
		var spine := []
		var sizes := []
		for j in 11:
			var t := j/10.
			var wander := t*.79+.36*sin(t*6.4+angle)-.36*sin(angle)
			var curl := sin(phase+t*13.2)-sin(phase)
			var sway := (.25*curl+.67*t*t)*crosswind+direction*wander
			var p := root-Vector3.UP*t*reach+sway*minf(.077*reach,1.67)
			spine.append(p)
			sizes.append(width*(1.-.89*t)*(.94+.19*cos(21.*t+angle)))
			if i<2 and (j in [1,2,6] or i==1 and j==4):
				_put("ivy",p,side.rotated(Vector3.UP,.76*j),(.85+.39*cos(angle+j*3.))*minf(1.77,.14*reach))
			if i==0 and j in [2,5]:
				_put("laurels",p,crosswind.rotated(Vector3.UP,angle+j),.74,.84)
		if i>0:
			for j in [9,7,3]:
				spine.remove_at(j)
				sizes.remove_at(j)
		var runner := Sweep.new(spine,sizes,Sweep.Kind.BRANCH,angle,4 if i==0 else 3,1)
		runner.bake(vines,1,.32)


func finial(tip: Vector3, forward: Vector3, hanging: bool):
	var side := forward.cross(Vector3.UP)
	if hanging:
		_put("laurels",tip,side,1.38,.42)
		_put("ivy",tip,-forward,1.13,.0)
		_put("spray",tip,-side,1.26,-.14)
	else:
		_put("laurels",tip,side,1.16,.33)
		_put("spray",tip,-forward,.96,.1)


func bough(arm: Sweep, landing: bool):
	var main := arm.rows.size()>12
	var along := 16 if main else 6
	for i in (18 if landing else 10 if main else 3):
		var k := rng.randf_range(4.3 if main else 1.,along)
		var side := 1. if i%2 else -1.
		var theta := rng.randf_range(.51,1.12)*side
		if landing and absf(k-12.)<3.:
			theta = rng.randf_range(.8,1.21)*side
		var facing := arm.rows[roundi(k)].side*side
		var size := rng.randf_range(.59,1.34) if main else rng.randf_range(.39,.84)
		_patch(arm,k,theta,facing,size)
	if landing:
		for i in [8.4,10.2,14.1,15.4]:
			for s in [-1.,1.]:
				_patch(arm,i,.74*s,arm.rows[roundi(i)].side*s,1.05)
		if absf(arm.rows[12].center.x)<1.:
			_border(arm)
			var front := -arm.rows[8].side
			var step := 6.18 if arm.rows[12].center.z<.0 else 6.84
			_tresses(arm.point(step,-2.07)-front*.16,front,6.81,arm.phase)
			_tresses(arm.point(15.27,-1.69)-front*.18,-front,6.37,arm.phase+3.41)
			for j in 5:
				var theta := -1.39-.31*cos(float(j)*3.4+arm.phase)
				var foot := arm.point(8.8+j*.35,theta)
				var axis := front.rotated(Vector3.UP,float(j)*2.58)
				_put("fern" if j%2==0 else "ivy",foot-front*.12,axis,.82+.38*cos(j*1.53),.37)
				arm.shelter(8.8+j*.35,theta,1.51,.51,.97)
		elif absf(arm.rows[12].center.z)>50.:
			var face := -signf(arm.rows[12].center.z)
			for j in 4:
				var row := 14.47+.61*j
				var angle := face*(1.19+.22*sin(j*1.6))
				var aim := arm.rows[roundi(row)].side*face
				var root := arm.point(row,angle)
				_put("fern" if j%2==0 else "frond",root-aim*.15,aim,1.71-.12*j,.63)
				_put("ivy",arm.point(row,angle*1.32),aim,1.42-.14*j,.38)
				arm.shelter(row,angle,1.72,.57)
		_brackets(arm)
	if main:
		floor_cover.scatter(arm,landing)
		_banks(arm,landing)
		_loop(arm)
		_drape(arm,1. if landing else .61)


func _canopy_lip(arm: Sweep, side: float):
	var base := arm.rows[12]
	var south := base.center.z>0.
	for j in 23:
		if j in [3,9,14,15,20]:
			continue
		var phase := 2.39*j+base.center.z*.34
		var row := 7.2+.442*j+.11*sin(phase)
		if not south:
			row -= .82+.77*cos(.36*j)
		var theta := side*(1.69+.44*sin(1.79*phase))
		var foot := arm.point(row,theta)
		var near := absf(foot.x)<1.39
		var tilt := 1.04+.51*cos(2.6*phase)
		var at := arm.rows[roundi(row)]
		var outward := at.side*side
		var dir := outward.rotated(Vector3.UP,.83*sin(phase))
		var size := .72+.36*sin(j+1.)+.14*cos(phase)
		arm.shelter(row,theta,size*1.5,.67,.98)
		if near:
			_put("spray",arm.point(row,side*.64)-Vector3.UP*.04,dir,.74*size,.43)
			continue
		_put("frond" if j%2==0 else "fern",foot-outward*.08,dir,size,tilt)
		if j%4==0:
			_put("ivy",arm.point(row+.03,side*2.26),dir,.74*size,.23)
			_put("fern",arm.point(row+.18,side*1.54),outward,size*1.27,tilt)
		if j in [5,8,17,21]:
			_colony(arm,row,side*1.1,size*1.43)
			if absf(foot.x)>2.84:
				_tresses(arm.point(row,side*2.33)+Vector3.UP*.12,at.tangent,
						size*(3.7 if south else 4.46),phase)


func _fork_beds(arm: Sweep, facing: float):
	var far := absf(arm.rows[12].center.z)>38.
	if far:
		var root := arm.point(7.92,2.37*facing)+Vector3.UP*.27
		_tresses(root,arm.rows[8].side,5.73,arm.phase)
		arm.shelter(7.28,facing*1.96,2.21,.79,.67)
	for j in 3:
		var row: float = [5.73,7.65,15.28][j]
		if not far and j==0:
			continue
		var side := -facing if j==1 and not far else facing
		var foot := arm.rows[roundi(row)]
		var lead := foot.side*side
		for n in 4:
			var arc := row+.36*n
			var seed_angle := j*1.37+n*3.61+arm.phase
			var bearing := side*(1.58+.68*sin(seed_angle))
			var socket := arm.point(arc,bearing)
			if absf(socket.x)<3.6:
				continue
			var axis := lead.rotated(Vector3.UP,.84*cos(seed_angle))
			var scale_by := (1.34 if far else .92)*(.91+.39*cos(seed_angle*.72))
			_put("ivy",socket-lead*.06,axis,scale_by*1.13,.43)
			_put("frond" if n==0 else "fern",arm.point(arc-.17,bearing*.78),axis,scale_by*1.27,.83)
			arm.shelter(arc,bearing,scale_by*1.61,.67,.98)


func _ridge_bed(arm: Sweep, side: float):
	var east := arm.rows[12].center.x>.0
	var row := 10. if east else 7.36
	var base := arm.rows[roundi(row)].side*side
	var anchor := arm.point(row,side*2.15)-base*.13
	_tresses(anchor,base,4.53 if east else 6.11,arm.phase)
	for j in 6:
		var phase := arm.phase+float(j)*2.61
		var k := row+.45*j-1.08
		var theta := side*(1.63+.43*sin(phase))
		var foot := arm.point(k,theta)-base*.09
		var axis := base.rotated(Vector3.UP,.62*sin(phase))
		_put("ivy",foot,axis,2.03+.84*sin(phase),.21)
		_put("laurels" if j%2==0 else "spray",arm.point(k,theta*.73),axis,1.83+.58*cos(phase),.47)
		arm.shelter(k,theta,2.08,.67,.87)


func _banks(arm: Sweep, landing: bool):
	var area := arm.rows[12].center
	var side := -signf(arm.rows[6].side.dot(area))
	var phase := area.x*.61+area.y*2.74+area.z
	var edge := absf(area.x)<1. and landing
	var spread := (1.09+.16*cos(phase)) if landing else .72
	for j in 2:
		var sign_x := side if j==0 else -side
		var row := 5.28+1.18*j+.72*cos(phase+j*4.71)
		var heading := arm.rows[roundi(row)].side*sign_x
		var reach := (.53+.13*sin(phase+j))*sign_x
		var shoulder := arm.point(row,reach)
		if absf(shoulder.x)<6.:
			continue
		var face := heading.rotated(Vector3.UP,.79*sin(phase))
		_put("sail",shoulder-Vector3.UP*.17,face,spread*(1.72-.57*j),-.14+.3*j)
		_put("aroid",arm.point(row+.63,reach),heading,spread*1.7,.26)
		_put("frond",arm.point(row,reach*1.65),heading,spread*1.62,.46)
		_put("fern",arm.point(row-.54,reach*.63),-face,spread*1.42)
		arm.shelter(row,reach,2.74*spread,.71)
		if j==0 and (landing or cos(phase)>.47):
			_colony(arm,row+.5,1.15*sign_x,spread*1.34)
	if absf(area.x)<1. and area.y>14. and absf(area.z)<18.:
		_trail(arm,side)
		_canopy_lip(arm,side)
		_canopy_lip(arm,-side)
	if absf(area.x)<1. and area.y>14.:
		_fork_beds(arm,side)
	elif absf(area.x)>=24. and absf(area.z)>29. and area.y>14.:
		_ridge_bed(arm,side)
	if edge:
		var bays := [8.27,8.61,9.27,9.65,14.3,14.78] if area.z>.0 else [8.28,8.64,9.17,16.66,17.09]
		for i in bays.size():
			var row: float = bays[i]
			var theta := -1.83+.32*sin(i*3.67+area.z*.03)
			var foot := arm.point(row,theta)
			if absf(foot.x)<1.98:
				continue
			var heading := -arm.rows[roundi(row)].side
			var turn := heading.rotated(Vector3.UP,.97*sin(row*1.42))
			var length := (1.28 if area.z>.0 or i<3 else .83)+.36*sin(area.z+row*2.)
			_put("frond",foot-heading*.09,turn,length,1.01)
			_put("ivy",arm.point(row+.29,theta-.12),heading,length*.92,.27)
			arm.shelter(row,theta,length*1.36,.55)
		for row in [8.86,15.77]:
			var heading := arm.rows[roundi(row)].side
			var direction := 1. if row<12. else -1.
			var high := 1.47 if area.z>0. else .81
			_put("sail",arm.point(row,.32),heading.rotated(Vector3.UP,-1.42*direction),high,.03)
			_put("frond",arm.point(row+.29,-.16),-heading,.93,.07)
			_put("fern",arm.point(row-.47,-.32),heading,1.23,.04)
			for n in 5:
				var along: float = row+direction*(.36+n*.23)
				var angle := 1.15+.51*sin(n*1.38)
				var root := arm.point(along,angle)
				_put("frond" if n==1 else "fern",root,heading.rotated(Vector3.UP,.62*sin(n)),1.21-.09*n,.71)
				_put("ivy",arm.point(along,angle+.22),heading,.91+.21*sin(n))
				arm.shelter(along,angle,1.26,.63)
		if area.z>.0:
			_colony(arm,10.16,-.19,.83)
		else:
			_colony(arm,14.45,.22,.97)
			_put("fiddle",arm.point(10.39,-.14),arm.rows[10].side,.73,-.38)
		for i in 19:
			var x := 9.12+i*.374
			if x>11. and x<13.66:
				continue
			var heading := arm.rows[roundi(x)].side
			var scale_by := .56+.22*sin(i*7.16-1.13)
			_put("spray" if i%3 else "fern",arm.point(x,-.46+.26*sin(i*4.)),heading,scale_by,.18)
			_put("fiddle" if i%4==0 else "fern",arm.point(x,.38+.19*cos(i*3.)),-heading,scale_by*.91,-.14)
	elif landing and absf(area.x)>7.:
		var at := arm.point(15.45,-side*.93)
		_put("sail",at,-arm.rows[15].side*side,1.29,.42)


func _colony(arm: Sweep, row: float, bearing: float, height: float):
	var face := arm.rows[roundi(row)].side*signf(bearing)
	for j in 3:
		var k: float = row+[.0,-.46,.67][j]
		var angle := bearing+.19*signf(bearing)*sin(j*4.26)
		var root := arm.point(k,angle)
		var scale_by := height*(1.-.29*j)
		var facing := face.rotated(Vector3.UP,cos(k*4.35))
		_put("lanterns",root,facing,scale_by,absf(angle)*.55)
		_put("fern",root-Vector3.UP*.09,face,scale_by*.71,.25)
		arm.shelter(k,angle,scale_by*1.66,.58,.98)


func _trail(arm: Sweep, side: float):
	var k := 5.52 if arm.rows[12].center.z>0. else 6.23
	var anchor := arm.point(k,2.27*side)+Vector3.UP*.18
	var base := arm.rows[roundi(k)]
	var axis := base.side*side
	_tresses(anchor,axis,9.43,1.07*side)
	for i in 4:
		var t := k-.17*i
		var foot := arm.point(t,(1.16+.42*i)*side)
		_put("ivy",foot,axis.rotated(Vector3.UP,i*.47),2.24-.42*i)
		if i<2:
			_put("frond",foot,axis,1.29,.76)
	var limb := arm.point(k-1.12,side*2.03)
	var slack := .69 if base.center.z<.0 else 1.
	var loop := [limb,limb+axis*.24+Vector3.DOWN*2.33*slack,
			limb+axis*.98+Vector3.DOWN*4.71*slack+base.tangent*.93,
			anchor+axis*.96+Vector3.DOWN*7.73*slack-base.tangent*.57,
			anchor+axis*.42+Vector3.DOWN*6.34*slack+base.tangent*.31,anchor]
	if slack<1.:
		loop[2] += base.tangent*.52
		loop[3] -= base.tangent*.68
	var lead := Sweep.new(loop,[.19,.16,.086,.057,.072,.12],Sweep.Kind.BRANCH,k,6,4)
	lead.bake(vines,1,.31)
	if slack<1.:
		_tresses(lead.rows[11].center,axis,4.28,arm.phase)
	for i in [2,3,7,8,9,13,17,18]:
		var at := lead.rows[i].center
		_put("ivy" if i%2==1 else "spray",at,axis.rotated(Vector3.UP,.77*i),.79+.23*sin(i*4.15),.48)


func _drape(arm: Sweep, size: float):
	var b := arm.rows[7]
	var side := -signf(b.side.dot(b.center))
	for row in [5.14,6.22,6.46,8.75,15.54,16.38]:
		var at := arm.rows[roundi(row)]
		var wave := sin(row*3.71+b.center.z)
		var root := arm.point(row,side*(1.72+.21*wave))
		if absf(root.x)>5.2:
			_put("ivy",root,at.side*side,size*(1.08+.51*wave),-.08)


func _brackets(arm: Sweep):
	var base := arm.rows[7]
	var side := -signf(base.side.dot(base.center))
	for i in 3:
		var row := 6.56+i*.53
		var angle := (1.77+.21*sin(i*3.7+base.center.x))*side
		var foot := arm.point(row,angle)
		var size := .58+.25*cos(2.3*i+base.center.z)
		var facing := arm.rows[roundi(row)].side*side
		_put("shelf",foot-facing*.11,facing,size,-.084)
		arm.shelter(row,angle,size*2.36,.26,.76)


func _border(arm: Sweep):
	var facing := arm.rows[12].side
	var south := arm.rows[12].center.z>.0
	for plant in [
		["aroid",9.11,.63,1.44,.38,.23] if south else ["aroid",9.06,.93,1.1,.62,1.09], ["fern",9.27,.41,1.42,.05,1.3],
		["anemone",9.55,.26,1.38,.08,1.1] if south else ["orchid",9.48,.65,.91,.18,1.38],
		["fiddle",9.82,.39,1.07,.09,-.76],
		["torch",9.96,.14,1.18,-.09,.52] if south else ["star",9.68,.52,1.13,.19,.23],
		["frond",10.27,.52,1.01,.13,.71], ["aroid",10.33,.57,.93,.23,1.72],
		["bells",10.92,.22,.93,.18,1.68], ["fern",10.64,.15,.9,.11,-.48],
		["aroid",14.14,.56,1.41,.16,-.36], ["fiddle",14.32,.13,1.2,-.1,-1.48],
		["frond",14.58,.59,1.27,.16,-2.12], ["orchid" if south else "bells",14.37,.21,1.14,.03,1.32],
		["anemone" if south else "sail",14.83,-.14,1.49,.03,.73], ["fern",15.16,.25,1.62,-.07,1.37],
		["star" if south else "frond",15.57,.19,1.39,-.13,-.86]
	]:
		var foot := arm.point(plant[1],plant[2])
		_put(plant[0],foot-Vector3.UP*.07,facing.rotated(Vector3.UP,plant[5]),plant[3],plant[4])
		arm.shelter(plant[1],plant[2],plant[3]*.67,.61)


func _patch(arm: Sweep, row: float, theta: float, facing: Vector3, size: float):
	var foot := arm.point(row,theta)
	if absf(foot.x)<2.1 and absf(foot.z)<31.:
		return
	if absf(foot.x)<3.9 and absf(absf(foot.z)-27.)<5.:
		return
	if row>15. and theta<.0 and foot.x< -35. and foot.z>26.:
		size *= .42
	var region := 2 if foot.z < -12. else (1 if foot.x < 2. else 0)
	var kind: String = BLOOMS[region][rng.randi_range(0,BLOOMS[region].size()-1)]
	var turn := facing.rotated(Vector3.UP,rng.randf_range(-1.2,1.2))
	var big := arm.rows[roundi(row)].radius>1.48
	var base := "aroid" if big and grove.randf()<.61 else "spray"
	var spread := .81 if absf(foot.z)>51. and base=="aroid" else 1.16
	_put(base,foot-Vector3.UP*.06,turn,size*spread,rng.randf_range(.21,.67))
	_put(kind,arm.point(row,theta*.82)-Vector3.UP*.09,facing,size*1.11,.22)
	if big:
		var plant := "fern" if kind!="fern" else "fiddle"
		_put(plant,arm.point(row+.23,theta*.88)-Vector3.UP*.04,-turn,size*.71,-.31)
		if absf(theta)>.71 and grove.randf()<.63:
			_put("frond",arm.point(row-.23,theta*1.23),facing,size*1.29,.37)
		arm.shelter(row,theta,size*1.06,.56)


func _loop(arm: Sweep):
	var around := rng.randf_range(2.09,3.96)
	var start := arm.point(3.2,around)
	var span := 5.1 if absf(arm.rows[12].center.x)<1. and arm.rows[12].center.y>14. else 7.7
	var end := arm.point(span,around+.58)
	if minf(absf(start.x),absf(end.x))<7.:
		return
	var swing := rng.randf_range(2.18,4.08)
	var phase := start.x*.21+end.z*.52
	if absf(start.x)>12. and absf(end.x)>9. and cos(phase)>-.67:
		var depth := 8.62+4.6*sin(phase)
		_tresses(start+Vector3.UP*.26,arm.rows[4].side,depth,phase)
		swing *= 1.57 if absf(end.x)>11. else .81
	if absf(start.x)>46. or absf(end.x)<13.:
		swing *= .66
	var broken := absf(end.x)>21. and sin(phase+.39)<.29
	for j in 2:
		var points := []
		var radii := []
		for i in 10:
			var t := i/9.
			var hook := pow(maxf(.0,sin(PI*t)),.59)
			var drop := swing*hook*(1.+.35*sin(phase)*cos(PI*t))
			var drape := start.lerp(end,t)-Vector3.UP*drop
			if j==1:
				var lean := t*.44+.11*sin(t*4.)
				drape = start.lerp(end,lean)-Vector3.UP*(.92*drop+t*t*swing*.77)
			if broken:
				var tip := end if j==1 else start
				var lean := (end-start)*(.078+.029*cos(phase))*t
				drape = tip+lean-Vector3.UP*swing*t*(2.04 if j==0 else 1.03)
			var side := arm.rows[4].side
			drape += side*(sin(t*TAU)*(.29+.58*j)+.19*sin(18.*t)*hook)
			points.append(drape+Vector3.UP*.14)
			radii.append((.129-.058*j)*(1.+.19*sin(t*13.))*(1.-.88*t*(1 if broken else j)))
			if i in [1,2,6,7] and j==0 and (i<5 or absf(end.x)>13.):
				_put("spray",drape,side,.71,.55)
			if (i==4 or i in [6,8] and absf(end.x)>13.) and j==0 or i==6 and j==1:
				_put("ivy",drape+Vector3.UP*.14,side,1.13+.62*cos(3.7*i),.0)
		var vine := Sweep.new(points,radii,Sweep.Kind.BRANCH,rng.randf()*TAU,6,2)
		vine.bake(vines,1,.32)


func spray(tip: Vector3, direction: Vector3, size := 1.):
	var kind := "laurels" if grove.randf()<.61 else "spray"
	if absf(tip.x)<7. and absf(tip.z)<12. and tip.y<4.:
		size *= .20
	_put(kind,tip,direction,size*rng.randf_range(.91,1.67),rng.randf_range(-.29,.45))


func bud(tip: Vector3, direction: Vector3, height: float, hanging := false):
	var side := .24*sin(tip.x*2.35+tip.z)
	var inner := absf(tip.x)<7. and absf(tip.z)<12. and tip.y<4.
	var plant := "spray" if hanging else "frond" if inner else "laurels"
	_put(plant,tip,direction.rotated(Vector3.UP,side),height,
			(.51 if hanging else -.17)+side)


func plant(parent: Node3D):
	for kind: String in groups:
		var model: Node3D = MODELS[kind].instantiate()
		var shape: Mesh = model.find_children("*","MeshInstance3D",true,false)[0].mesh
		model.free()
		for section: Array in groups[kind].values():
			var fade := Vector2(19.,32.)
			var shadow := false
			var near := false
			for pose: Transform3D in section:
				if kind in ["fern","frond"] and absf(pose.origin.x)<14. and absf(pose.origin.z)>46. and pose.origin.y<9.:
					fade = Vector2(34.,49.)
				if kind in ["fern","frond"] and absf(pose.origin.x)<19. and absf(pose.origin.z)<49. and pose.origin.y>14. and pose.origin.y<27.:
					fade = Vector2(51.,64.)
					near = true
				if absf(pose.origin.x)<6. and absf(absf(pose.origin.z)-27.)<5.:
					fade = Vector2(33.,49.)
					near = true
					shadow = kind in ["aroid","sail","frond","anemone"]
			if kind in ["spray","laurels","aroid","ivy","sail"]:
				fade = Vector2(36.,52.)
				if section[0].origin.y>=22. or kind=="laurels":
					fade = Vector2(45.,61.)
			if kind in ["ivy","spray","laurels"]:
				var high: Vector3 = section[0].origin
				if high.y>16. and absf(high.x)>26. and absf(high.z)>22.:
					fade = Vector2(58.,71.)
			if kind=="lanterns":
				fade = Vector2(28.,39.)
			if kind=="shelf":
				fade = SHELF_RANGE
			if kind in ["fern","ivy","frond"] and near:
				for pose: Transform3D in section:
					if absf(pose.origin.x)<17. and absf(absf(pose.origin.z)-43.)<4. and absf(pose.origin.y-19.)<2.7:
						fade = Vector2(74.,93.)
						break
			for patch: Array in _patches(section,kind):
				_bed(parent,shape,patch,kind,fade,near,shadow)


func _patches(section: Array, kind: String) -> Array:
	if section.size()<6 or kind not in ["fern","frond","ivy","laurels","sail","aroid","spray"]:
		return [section]
	var first: Vector3 = section[0].origin
	if absf(first.x)>CELL_SIZE or absf(first.z)>2.*CELL_SIZE or first.y<.0 or first.y>CELL_SIZE:
		return [section]
	var parts := {}
	for pose: Transform3D in section:
		var cell := Vector3i((pose.origin*(3./CELL_SIZE)).floor())
		if not parts.has(cell):
			parts[cell] = []
		parts[cell].append(pose)
	return parts.values()


func _bed(parent: Node3D, shape: Mesh, section: Array, kind: String, fade: Vector2, near: bool, shadow: bool):
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = shape
	batch.instance_count = section.size()
	for i in section.size():
		batch.set_instance_transform(i,section[i])
	var bed := MultiMeshInstance3D.new()
	bed.name = kind.capitalize()
	bed.multimesh = batch
	bed.material_override = material
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.set_instance_shader_parameter("fade_range",fade)
	var center := batch.get_aabb().get_center()
	var radius := .0
	for pose: Transform3D in section:
		radius = maxf(radius,center.distance_squared_to(pose.origin))
	bed.visibility_range_end = fade.y+sqrt(radius)
	if kind=="shelf":
		bed.lod_bias = .105
	elif near:
		bed.lod_bias = .068
	elif kind in ["aroid","sail"]:
		bed.lod_bias = .046
	elif kind in ["ivy","spray","laurels"]:
		bed.lod_bias = .036
	else:
		bed.lod_bias = .023
	parent.add_child(bed)
