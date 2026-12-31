extends RefCounted

const Sweep := preload("res://scripts/forest_sweep.gd")
const Batch := preload("res://scripts/forest_mesh.gd")
const Dawn := preload("res://scripts/violet_dawn.gd")
const RINGS := preload("res://assets/forest/reach/sections.tres")
const FORKS := preload("res://assets/forest/reach/reach_forks.res")
enum Fork { LEADER, SNAG, SPUR, LONG_SPUR }
static var bud_bases := _bases()
var heart: Batch
var twigs: Batch
var leaves := Batch.new()


func _init(wood: Batch, shoots: Batch):
	heart = wood
	twigs = shoots


static func weather(limb: Sweep, phase: float):
	for k in limb.rows.size():
		var ring := limb.rows[k]
		ring.phase = limb.phase+.071*sin(phase+ring.arc*.34)
		var bulge := 1.+.057*cos(phase+1.6*k)+.042*sin(3.1*k+.7*phase)
		for j in limb.columns:
			var a := TAU*j/limb.columns+phase
			var scale := bulge+.083*cos(3.*a+.09*k)+.059*cos(5.*a+.47*k)+.04*cos(7.*a-.26*k)
			ring.rim[j] = ring.center+(ring.rim[j]-ring.center)*scale
			ring.light[j] = minf(1.,scale*.84+.15)


static func heartwood(arm: Sweep, branch: int, fork: bool):
	var length := arm.rows.size()-1
	var seed := arm.phase
	var clock := roundi(seed*72./TAU)
	var angle := TAU/arm.columns
	var step := 72./arm.columns
	var bend := .5+.5*sin(seed*7.91)
	var beyond := not fork and absf(arm.rows[12].center.z)>50.
	var lead := arm.rows[6].tangent.slide(Vector3.UP).normalized()
	for i in range(1,length+1):
		var ring := arm.rows[i]
		var y := roundi(56.*i/length)
		var seam := clock+roundi(3.1*sin(.31*i+seed))
		var turn := smoothstep(branch-1,branch+2,i)
		var neck := 1.-smoothstep(.13,.99,absf(float(i-branch))*.31)
		var base := (1.-smoothstep(4.,12.,i)) if not fork else .0
		var tip := smoothstep(5. if fork else 17. if beyond else 15.,length,i)
		var flank := ring.side*sin(seed*3.14)
		var offset := (lead*(2.53-1.37*bend)+flank*1.21+Vector3.UP*(1.4-3.9*bend))*tip
		if fork:
			offset *= .53
			if arm.rows[0].center.z< -50.:
				var fork_end := smoothstep(4.,8.,i)
				offset += Vector3(-1.39,-2.82,.29)*fork_end+Vector3.UP*tip*.92
			elif absf(arm.rows[0].center.x)<5. and absf(arm.rows[0].center.z)>23.:
				var rise := sin(.83*float(i-5)) if i>5 else .0
				offset += Vector3.UP*(rise*.58-tip*1.75)+lead*tip*2.07
		elif beyond and arm.rows[12].center.z<.0:
			offset += Vector3(1.91,-2.61,-1.82)*smoothstep(18.,20.,i)+Vector3.UP*1.25*tip
		elif absf(arm.rows[12].center.x)>6.:
			offset = Vector3.ZERO
		if beyond:
			var hand := signf(arm.rows[12].center.z)
			var bend_at_fork := smoothstep(18.,20.,i)
			var split := smoothstep(18.,21.,i)
			offset += Vector3(-hand*4.23*split,-bend_at_fork*(1.62 if hand<.0 else 2.54),hand*split)
		ring.center += offset
		for j in arm.columns:
			var side := sin(angle*j)
			var down := -cos(angle*j)
			var x := posmod(seam+roundi(j*step),72)
			var relief := RINGS.get_pixel(x,y)
			var r := (relief.r-.502)*1.328
			var g := (relief.g-.502)*1.328
			var weight := smoothstep(.53,.89,absf(side)) if down>.0 else smoothstep(.87,1.,absf(side))
			if fork and i<6:
				weight = .0
			if not fork and i>=11 and i<=14 and j>=13:
				weight *= smoothstep(1.1,5.,absf(i-12))
			if fork:
				weight *= smoothstep(1.,5.,i)
			if beyond and i>13 and j<=13:
				weight *= tip
			if not fork:
				weight *= smoothstep(2.,5.,i)
			weight = lerpf(weight,1.,tip)
			var growth := .58*r+.39*g+.067*neck+.12*base+.24*turn
			if fork:
				growth += .24*sin(1.53*i+seed)-.37*turn+.17*(1.-tip)
			if down>.0 and i<16:
				growth = minf(.07,growth)-.065*down
			var compression := base*.087-.04*neck
			var push := Vector3.DOWN*(compression*ring.radius*smoothstep(-.21,.91,down))
			if not fork and absf(arm.rows[12].center.x)<1.:
				var edge := smoothstep(14.,16.,i)
				var dip := .73*smoothstep(5.,8.,i) if i<10 else 1.-smoothstep(9.,11.,i)
				if i==6:
					dip *= smoothstep(.31,.69,absf(side))
				var lower := smoothstep(.13,.94,down)
				var swell := .14*dip-.12*edge
				var rip := (.17*r+.13*g)*smoothstep(.1,.8,absf(side))
				growth += (swell+rip)*smoothstep(4.,8.,i)
				weight = maxf(weight,.87*maxf(dip,edge)*lower)
				push += Vector3.DOWN*(dip*.27-edge*.19)*lower
			var span := ring.rim[j]+offset-ring.center
			ring.rim[j] = ring.center+span*(1.+growth*weight)+push*weight
			if beyond:
				var thin := smoothstep(12.,14.,i)*(1.-smoothstep(14.,17.,i))
				if i>14:
					thin *= smoothstep(11.,15.,j)
				thin *= smoothstep(-.61,.11,down)
				var under := smoothstep(-.37,.87,down)*thin
				var hollow := Vector3.UP*(.48*under)
				ring.rim[j] += hollow-span*.18*thin*absf(side)
			ring.light[j] *= 1.+minf(.0,weight*(.71*r+.52*g))
		ring.phase += .079*sin(.67*i+seed)
	if not fork and absf(arm.rows[12].center.x)<1.:
		_carve(arm)


static func _grain(row: int, column: int, hand: int) -> float:
	var face := TAU*column/24.
	var guard := smoothstep(.96,1.69,absf(row-6.))
	var anchor_clearance := lerpf(smoothstep(1.89,3.38,absf(column-12.)),1.,guard)
	var across := smoothstep(4.,6.,column)*(1.-smoothstep(9.,11.,column))
	var outside := smoothstep(1.99,3.14,absf(row-12.))
	var edge := lerpf(across,1.,outside)*anchor_clearance
	edge *= 1.-smoothstep(.53,.95,cos(face))*(1.-smoothstep(5.7,8.9,absf(row-12.)))
	edge *= smoothstep(1.,4.,row)*(1.-smoothstep(16.,19.,row))
	if edge==.0:
		return .0
	var sample := RINGS.get_pixel(posmod(column*3+13*hand,72),row*3)
	var folds := face+.14*sin(row*.67+hand)+.045*cos(.96*row+face)+.022*sin(2.6*row+face)
	var grain := 10.*folds+.98*cos(4.*face+row*.23)
	var score := 19.*folds+1.6*sin(6.*face-.09*row)
	var ridge := .081*cos(grain)+.052*cos(score)+.061*cos(6.*folds-1.2*row)
	var scales := .042*sin(8.3*row+7.*face)*cos(22.*folds)
	var relief := .21*(sample.r-.502)+.24*(sample.g-.502)
	var flare := .21*(1.-smoothstep(3.,10.,row))
	return edge*(flare+.86*(relief+ridge+scales))


static func _carve(arm: Sweep):
	var hand := int(signf(arm.rows[12].center.z))
	for i in range(2,19):
		var ring := arm.rows[i]
		for j in arm.columns:
			var ridge := _grain(i,j,hand)
			ring.rim[j] += (ring.rim[j]-ring.center)*ridge
			ring.light[j] *= 1.+minf(.0,ridge)*1.49


static func age(parent: Sweep, branch: int, lateral: bool):
	for i in parent.rows.size():
		var ring := parent.rows[i]
		var k := ring.arc
		var progress := float(i)/(parent.rows.size()-1)
		var swell := 1.+.21*exp(-pow((i-branch)*.89,2.))
		var notch := .092*sin(.86*k+parent.phase)+.057*sin(2.7*k+.71*parent.phase)
		var strength := smoothstep(.762,.94,progress)
		if lateral:
			strength = smoothstep(.34,.51,progress)*smoothstep(.27,.61,progress)
		if strength==.0:
			continue
		for j in parent.columns:
			var theta := TAU*j/parent.columns
			var weight := smoothstep(.52,.89,absf(sin(theta)))
			var seam := theta+parent.phase+.037*k
			var ridge := .06*cos(4.*seam)+.054*sin(.61*k-7.*seam)+.037*cos(2.14*k+3.*seam)
			var size := 1.+strength*weight*(swell-1.+notch+ridge)
			ring.rim[j] = ring.center+(ring.rim[j]-ring.center)*size


func _tuft(point: Vector3, heading: Vector3, width: float, phase: float, base := Vector3.INF):
	var lead := heading.slide(Vector3.UP).normalized()
	if lead==Vector3.ZERO:
		lead = Vector3.FORWARD
	var sway := .16+.43*sin(3.6*phase)
	var axis := lead.rotated(Vector3.UP,sway)
	var side := axis.cross(Vector3.UP)
	var tip := (axis+Vector3.UP*(.093+.35*heading.y+.22*sin(phase))).normalized()
	var across := side.rotated(tip,.58*cos(phase))
	var normal := across.cross(tip).normalized()
	var warm := .5+.5*sin(1.71*phase)
	if base!=Vector3.INF:
		var size := clampf(.028*width,.03,.053)
		var tip_bud := point+width*(.37*tip+.109*normal)
		var stalk := Sweep.new([base,point,tip_bud],[size*1.73,size,size*.54],Sweep.Kind.BRANCH,phase,3,1)
		stalk.bake(twigs,1,.34)
	for i in 3:
		var y := i*.5
		for j in 3:
			var u := j*.5
			var out := (u-.357-.143*y)*(.76+.23*sin(phase)+.35*sin(PI*y))
			var offset := tip*y+across*out+normal*(.53*y-.52*y*y-.68*out*out*minf(2.*y,1.))
			var tint := Color(.58+.39*warm,.84+.16*warm,.65-.26*warm,y)
			var n := (normal+across*(out*.94)+Vector3.UP*(.18+.29*y)).normalized()
			leaves.vertex(point+width*offset,n,tint,Vector2(u,1.-y))
	leaves.grid(3,3)


func _leaves(at: Vector3, lead: Vector3, span: float, phase: float):
	var width := clampf(span*.84,.74,3.39)
	for i in 3:
		var axis := lead.slide(Vector3.UP).normalized()
		var direction := axis.rotated(Vector3.UP,(i-1.)*(1.12+.49*sin(phase)))
		direction = (direction+Vector3.UP*(.24+.33*cos(phase+5.4*i))).normalized()
		var origin := at-lead*width*(.07+.22*i)
		_tuft(origin,direction,width*(.83+.26*sin(phase+4.74*i)),phase+i*2.4)


func _branch(start: Vector3, axis: Vector3, reach: float, width: float, phase: float, order: int):
	var left := axis.cross(Vector3.UP).normalized()
	var roll := 1. if cos(phase)>.0 else -1.
	var curl := left*roll
	var bend := .082+.063*cos(1.72*phase)
	var knuckle := start+(axis*.32+curl*bend-Vector3.UP*(.104*cos(phase*2.58)))*reach
	var second := start+(axis*.69-curl*.056+Vector3.UP*.073*sin(phase*1.4))*reach
	var top := start+(axis+curl*.064+Vector3.UP*(.12+.11*cos(phase)))*reach
	var first := start.lerp(knuckle,.39)-curl*.027*reach
	var radius := [width*1.23,width*.87,width*.79,width*.47,width*.19]
	var limb := Sweep.new([start,first,knuckle,second,top],radius,Sweep.Kind.BRANCH,
			phase,10 if width>.62 else 6 if width>.39 else 4,2 if width>.56 else 1)
	weather(limb,phase)
	if order>0:
		var slant := .68+.22*sin(.47*phase)
		var fork := (axis*.46+curl*slant+Vector3.UP*(.29+.31*sin(phase))).normalized()
		var forward := (axis-curl*.31+Vector3.UP*.073).normalized()
		_branch(knuckle,fork,reach*(.65+.14*cos(2.*phase)),width*.51,phase*1.17+3.11,order-1)
		_branch(second,forward.rotated(Vector3.UP,-.4*roll),reach*.56,width*.32,phase+2.39,order-1)
		if order>1 or sin(phase)>.36:
			_branch(top,(axis+curl*.41).normalized(),reach*.48,width*.19,phase+.94,0)
		var at := int(limb.subdivisions*2)
		limb.shelter(at,limb.angle_at(at,fork),width*.97,.71,.61)
	if order==0 or sin(phase)>.16:
		_leaves(top,second.direction_to(top),reach,phase)
	if order==0:
		var v := (axis*.59-curl*.69+Vector3.UP*.39).normalized()
		var bud := second+v*reach*.32
		_tuft(bud,v,clampf(reach*.27,.33,1.67),phase-2.31,second)
	var solid := width>.62
	limb.bake(heart if solid else twigs,maxi(1,ceili(width*1.67)),.156 if solid else .214)


func _shoot(parent: Sweep, index: int, axis: Vector3, reach: float, width: float, phase: float, order: int):
	var socket := parent.rows[index]
	var face := parent.angle_at(index,axis)
	var foot := parent.point(index,face)
	var start := socket.center.lerp(foot,.34)
	parent.shelter(index,face,width*2.5,.72,.89)
	_branch(start,axis,reach,width,phase,order)


func _collar(parent: Sweep, i: int, lead: Vector3, width: float, turn: float):
	var at := parent.rows[i]
	var facing := parent.angle_at(i,lead)
	var across := at.tangent.cross(lead).normalized()
	var behind := parent.point(i-2,facing+turn*.23)
	var join := parent.point(i,facing+turn*.22)
	var first := at.center.lerp(parent.point(i,facing),.34)
	var side := across*turn*width*.6
	var brace := first+side+lead*(at.radius*.91+width*.51)
	var root := behind.lerp(parent.rows[i-2].center,.23)
	var gate := join.lerp(behind,.42)+side*.36
	var foot := first.lerp(join,.91)+side*.46
	var end := first+lead*(at.radius+width*1.33)
	var collar := Sweep.new([root,gate,foot,brace,end],[.21*width,.46*width,.71*width,.52*width,.049*width],
			Sweep.Kind.ROOT,parent.phase+turn,8,2)
	weather(collar,parent.phase)
	collar.bake(heart,1,.18)


func _crotch(arm: Sweep, i: int, direction: Vector3, span: float, r: float, phase: float):
	var lead := direction.normalized()
	_shoot(arm,i,lead,span,r,phase,2)
	_collar(arm,i,lead,r,1.)
	_collar(arm,i,lead,r,-1.)


static func _bases() -> PackedVector3Array:
	var data := FORKS.surface_get_arrays(Fork.LEADER)
	var tips: PackedVector3Array = FORKS.get_meta(FORKS.surface_get_name(Fork.LEADER))
	var ids := {}
	var sums := PackedVector3Array()
	var counts := PackedInt32Array()
	for i in tips.size():
		ids[tips[i]] = i
		sums.append(Vector3.ZERO)
		counts.append(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in faces.size():
		var k: int = ids.get(points[faces[i]],-1)
		if k>=0:
			var next := i-2 if i%3==2 else i+1
			sums[k] += points[faces[next]]
			counts[k] += 1
	for i in tips.size():
		sums[i] = sums[i]/counts[i] if counts[i] else tips[i]
	return sums


func _graft(root: Sweep, i: int, branch: Fork, axis: Vector3, size: float, roll: float, girth := 1.):
	var socket := root.rows[i]
	var lead := axis.normalized()
	var facing := root.angle_at(i,lead)
	var p := socket.center.lerp(root.point(i,facing),.32)
	var up := Vector3.UP.slide(lead).normalized().rotated(lead,roll)
	var axes := Basis(up,lead,up.cross(lead))
	var width := size*girth
	var basis := axes.scaled_local(Vector3(width,size,width))
	var frame := Transform3D(basis,p)
	var xform := basis.inverse().transposed()
	if branch==Fork.SPUR and size>7.:
		branch = Fork.LONG_SPUR
	var data := FORKS.surface_get_arrays(branch)
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var rgb: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var local: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tris: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var offset := heart.points.size()
	heart.points.append_array(frame*local)
	var tex := Vector2(width*.411,size*.205)
	if branch in [Fork.SPUR,Fork.LONG_SPUR]:
		tex = Vector2(width*.62,size*.253)
	for j in local.size():
		var normal := (xform*normals[j]).normalized()
		var neck := smoothstep(.0,socket.radius*1.14,size*local[j].y)
		var top := smoothstep(.41,.93,normal.y)
		var light := (.68+.16*normal.y)*rgb[j].r*(.53+.47*neck)
		heart.normals.append(normal)
		heart.colors.append(Color(light,.75*top,1.-neck,1.))
		heart.uv.append(uv[j]*tex+Vector2(roll,socket.arc*.15))
	for j in tris.size():
		tris[j] += offset
	heart.triangles.append_array(tris)
	var radius := width*(.078 if branch==Fork.SNAG else .047 if branch==Fork.LEADER else .031)
	root.shelter(i,facing,radius*2.97,.71,.9)
	if branch==Fork.SNAG:
		return
	var tips: PackedVector3Array = FORKS.get_meta(FORKS.surface_get_name(branch))
	for k in tips.size():
		var v := tips[k]
		var bud := frame*v
		var phase := k*2.37+root.phase+roll
		var aim := (basis*Vector3(v.x,.29,v.z)+Vector3.UP*(size*.16)).normalized()
		var extent := size*(.154+.039*cos(phase+v.y))
		if branch==Fork.LEADER:
			var base := frame*bud_bases[k]
			if base.distance_squared_to(bud)>.014:
				var stem := Sweep.new([base.lerp(bud,-.047),bud.lerp(base,-.035)],[.075,.049],
						Sweep.Kind.BRANCH,phase,4,1)
				stem.bake(twigs,1,.24)
		if k%5==1:
			_branch(bud,aim,extent*.79,.067,phase,0)
		else:
			var side := aim.rotated(Vector3.UP,1.67*sin(phase))
			var elbow := bud+aim*extent*.31
			var ahead := elbow+side*extent*.29
			var twig := Sweep.new([bud,elbow],[.067,.043],
					Sweep.Kind.BRANCH,phase,3,1)
			twig.bake(twigs,1,.22)
			_tuft(bud,aim,extent,phase)
			_tuft(ahead,side,extent*.92,phase+1.7,elbow)
			if k%3!=1:
				_tuft(elbow,aim.rotated(Vector3.UP,-1.28),extent*.86,phase+3.2)


func _lateral(arm: Sweep, hand: float):
	var start := arm.rows[18]
	var end := arm.rows[-1].center
	var side := hand*Vector3.FORWARD
	var reach := (end-start.center).slide(Vector3.UP)
	var root := start.center+Vector3.DOWN*.14
	var heel := root+.087*reach+side*.28+Vector3.UP*.035
	var fork := root+.21*reach+side*.74+Vector3.DOWN*.72
	var crook := root+.29*reach-side*.34+Vector3.DOWN*1.03
	var tip := root+.39*reach-side*1.13+Vector3.DOWN*1.12
	var split := Sweep.new([root,heel,fork,crook,tip],[.59,.48,.42,.23,.054],
			Sweep.Kind.LIMB,arm.phase,arm.columns,3)
	weather(split,arm.phase)
	var along := (arm.rows[16].center.direction_to(root)+split.rows[0].tangent).normalized()
	var transverse := along.cross(Vector3.UP).normalized()
	var vertical := transverse.cross(along)
	for j in arm.columns:
		var a := TAU*j/arm.columns
		var span := start.rim[j].distance_to(root)
		var swell := 1.14+.07*cos(3.*a-.76)+.06*sin(5.*a)
		var point := root+(transverse*sin(a)+vertical*cos(a))*span*swell
		point.y += .21*minf(.0,cos(a))
		start.rim[j] = start.rim[j].lerp(point,.87)
	start.center = root
	start.arc += .72
	arm.rows.resize(19)
	for i in range(1,split.rows.size()):
		var ring := split.rows[i]
		var collar := 1.-smoothstep(.0,4.,i)
		for j in arm.columns:
			var a := TAU*j/arm.columns
			var flare := .207*collar+.071*cos(4.*a+.4*i)+.058*sin(3.*a-.8*i)
			ring.rim[j] += (ring.rim[j]-ring.center)*flare
		ring.arc = start.arc+ring.arc*3.72
		ring.phase += start.phase-arm.phase
		arm.rows.append(ring)
	for j in arm.columns:
		for i in range(18,23):
			var before := arm.rows[i-1].rim[j]
			var after := arm.rows[i+1].rim[j]
			var ring := arm.rows[i]
			var balance := ring.center.distance_to(arm.rows[i-1].center)/maxf(.001,before.distance_to(after))
			var chord := before.lerp(after,clampf(balance,.25,.8))
			ring.rim[j] = ring.rim[j].lerp(chord,.48)
	var north := hand<.0
	var heading := Vector3(.91,-.2,-.23) if north else Vector3(-.82,.11,-.53)
	_graft(arm,24,Fork.LONG_SPUR,heading,7.39 if north else 6.66,-2.37 if north else 1.93,1.37)


func _landing(arm: Sweep, tine: Sweep):
	var site := arm.rows[12].center
	var hand := signf(site.z)
	if absf(site.x)<1.:
		var rise := Vector3(-.26*hand,.71,hand*.82)
		var tilt := .84 if hand<.0 else 2.33
		_graft(arm,5,Fork.LEADER,rise,12.47,tilt,1.42)
		_collar(arm,5,rise.normalized(),1.46,1.)
		_collar(arm,5,rise.normalized(),1.46,-1.)
		_graft(arm,6,Fork.SNAG,Vector3(hand*.46,.47,-hand*.81),9.64,-hand*.56,1.76)
		_graft(arm,7,Fork.SPUR,Vector3(-hand*.14,.52,-hand*.73),6.89,hand*1.24,2.04)
		_graft(arm,14,Fork.SNAG,Vector3(hand*.63,-.16,-hand*.83),6.11,hand*2.13,1.49)
		_graft(tine,5,Fork.SPUR,Vector3(hand*.55,.91,.21*hand),3.41,-hand*1.86,1.21)
		_collar(arm,7,Vector3(-hand*.14,.52,-hand*.73).normalized(),.89,1.)
		_graft(arm,15,Fork.LEADER,Vector3(hand*.84,.34,hand*.43),14.17,-hand*2.07,1.23)
		_graft(tine,5,Fork.SPUR,Vector3(.82*hand,.16,-.18*hand),6.97,.34*hand,1.61)
	elif absf(site.z)>50.:
		_graft(arm,5,Fork.LEADER,Vector3(hand*.12,.88,hand*.63),15.31,1.24*hand,1.67)
		var rise := Vector3(-.84*hand,.52 if hand<.0 else .61,.39*hand)
		_lateral(arm,hand)
		_graft(arm,18,Fork.LEADER,rise,11.87,1.96*hand,.97)
		_shoot(arm,17,Vector3(-hand*.51,.22,hand*.68).normalized(),5.36,.33,2.94*hand,1)
		_graft(tine,5,Fork.SPUR,Vector3(hand*.68,.56,-hand*.48),7.7,.94*hand,1.57)
		_graft(arm,7,Fork.SPUR,Vector3(hand*.59,.71,-.42*hand),9.61,-1.77*hand,2.71)
		_graft(arm,11,Fork.SNAG,Vector3(hand*.73,.09,-.48*hand),8.42,hand*1.67,1.84)
		if hand<.0:
			_graft(tine,4,Fork.LEADER,Vector3(-.87,.49,-.51),9.32,2.46,1.37)
	elif absf(site.z)<2.:
		var outward := signf(site.x)
		_graft(arm,7,Fork.SPUR,Vector3(.41*outward,.68,-.52),8.4,1.61*outward,2.23)
		if outward>.0:
			_graft(arm,16,Fork.LEADER,Vector3(-.37,-.23,-.91),8.66,-.47,1.66)
			_graft(arm,17,Fork.SPUR,Vector3(-.73,.03,-.21),4.17,2.56,1.39)
			_shoot(arm,17,Vector3(-.83,.11,.31).normalized(),4.48,.314,.11,2)
			_shoot(arm,20,Vector3(.32,.49,.23).normalized(),1.71,.107,2.21,1)
		else:
			_graft(arm,15,Fork.LONG_SPUR,Vector3(-.27,.21,.96),7.17,2.41,1.92)
			_graft(arm,17,Fork.SNAG,Vector3(-.19,.21,-.84),4.36,-1.3,1.31)
			_graft(arm,18,Fork.SPUR,Vector3(-.79,.14,-.71),6.67,-1.26,1.88)
			_shoot(arm,16,Vector3(.24,-.32,.83).normalized(),5.67,.47,2.37,1)
	elif absf(site.x)>43.:
		var outward := signf(site.x)
		if outward>.0 and absf(site.z)<10.:
			_graft(arm,17,Fork.LEADER,Vector3(-.78,.51,-.37),9.73,-2.16,1.41)
			_shoot(arm,18,Vector3(.21,.39,.65).normalized(),5.57,.46,-1.79,2)
		elif outward<.0:
			_shoot(arm,18,Vector3(.97,.13,.44).normalized(),6.72,.49,.41,2)
			_shoot(arm,15,Vector3(.18,-.45,.62).normalized(),4.86,.51,-.74,1)
		_graft(arm,16,Fork.SPUR,Vector3(-.6*outward,.39,-.72*outward),10.41,1.55*outward,2.11)


func _spread(arm: Sweep, landing: bool):
	var site := arm.rows[12].center
	var angle := arm.phase
	if landing:
		if absf(site.z)<3.:
			var turn := -signf(site.x)
			_crotch(arm,4,Vector3(turn*.14,.84,-.81),7.16,1.16,angle+2.48)
		return
	if site.y<.0:
		var k := 5 if absf(site.x)>6. else 6
		var outward := arm.rows[k].center.slide(Vector3.UP).normalized()
		var lead := arm.rows[k].tangent
		var side := Vector3.UP.cross(outward)
		var phase := 1.63*angle+site.x*.7
		var hand_side := 1. if cos(phase)>.0 else -1.
		var axis := (lead*.51+Vector3.UP*.77+side*hand_side).normalized()
		_crotch(arm,k,axis,10.74+2.48*sin(phase),1.18,phase)
		_shoot(arm,9,(lead*.41+Vector3.UP*.56-side*hand_side).normalized(),7.54,.87,phase*1.83,2)
		_shoot(arm,14,(lead*.6+Vector3.UP*.36+side*hand_side).normalized(),5.47,.43,phase+2.6,1)


func _crook(parent: Sweep, tine: Sweep, right: bool):
	var socket := parent.rows.find(tine.collar)
	var side := -1. if right else 1.
	for i in range(3,19):
		var ring := parent.rows[i]
		var neck := 1.-smoothstep(.0,3.68,absf(i-socket))
		var root := (1.-smoothstep(5.,13.,i))*smoothstep(2.,6.,i)
		var crown := smoothstep(11.,16.,i)
		for j in parent.columns:
			var a := TAU*j/parent.columns
			var rib := sin(a)
			var weight := smoothstep(.56,.9,absf(rib))
			if rib>.0:
				weight *= 1.-smoothstep(11.,13.,i)
			var clock := posmod(3*j+socket+roundi(2.3*sin(.62*i)),72)
			var sample := RINGS.get_pixel(clock,i*3)
			var grain := .69*(sample.r-.502)+.74*(sample.g-.502)
			var swell := root*(.43+.17*rib)+neck*(.291-.17*rib)*(.47 if right else 1.)
			var size := swell+grain*.58-.11*crown+.07*sin(i*1.77+side)
			ring.rim[j] += (ring.rim[j]-ring.center)*size*weight
			ring.light[j] *= 1.+minf(.0,grain*weight)
	var direction := Vector3(.96,.12,-.22) if right else Vector3(-.82,.44,-.23)
	_graft(parent,9 if right else 10,Fork.SNAG,direction,6.41 if right else 4.46,1.21*side,1.66)


func _outer_fork(parent: Sweep, turn: float):
	var east := parent.rows[12].center.x>.0
	var socket := 10 if east else 8
	var lead := Vector3(-.57,.72,.51) if east else Vector3(.68,.51,-.66)
	for i in range(4,15):
		var ring := parent.rows[i]
		var neck := 1.-smoothstep(.0,2.6,absf(i-socket))
		for j in parent.columns:
			var sample := RINGS.get_pixel(posmod(j*3+socket,72),i*3)
			var grain := .77*(sample.r-.502)+.41*(sample.g-.502)
			var weight := smoothstep(1.,5.,absf(j-12))
			var swell := (.47*neck+.15*sin(i*1.61)+.61*grain)*weight
			ring.rim[j] += (ring.rim[j]-ring.center)*swell
			var lip := minf(1.,absf(i-12.)*.5)*smoothstep(.47,1.,-cos(TAU*j/24.))
			if east and i%3!=0 and i<11:
				ring.rim[j].y += lip*(.47*sin(1.02*i+socket)-.29*neck)
			ring.light[j] *= 1.+minf(.0,grain*.87)
	_graft(parent,socket,Fork.LEADER,lead,9.38 if east else 12.76,1.43 if east else -.84,2.05)
	_collar(parent,socket,lead.normalized(),1.06,turn)
	_graft(parent,socket-2,Fork.SNAG,Vector3(.81*turn,-.48,.65 if east else -.58),5.21,.72*turn,1.83)
	if not east:
		_graft(parent,5,Fork.SPUR,Vector3(.64,.11,-.93),11.52,-1.39,1.98)


func grow(parent: Sweep, tine: Sweep, landing: bool, turn: float):
	_spread(parent,landing)
	var site := parent.rows[12].center
	var edge := absf(site.x)<1.
	var high := site.y>14.
	var angle := parent.phase*2.37+site.z*.24
	var root := parent.rows[5]
	var side := root.side*turn
	var reach := 12.2+3.71*cos(angle)
	var rise := 1.28+.47*sin(angle*3.6)
	if edge:
		side = -root.side*signf(root.side.dot(site))
	if high and absf(root.center.x)>7.5 and absf(site.z)<27. and absf(site.x)<14.:
		var axis := (root.tangent*.58+side*(.67+.26*sin(angle))+Vector3.UP*rise).normalized()
		_shoot(parent,5,axis,reach,root.radius*.59,angle,2)
	if not landing and high and edge and absf(site.z)<21.:
		var axis := (parent.rows[8].tangent*.46+Vector3.UP*.83-side*.32).normalized()
		if site.z<.0:
			_graft(parent,7,Fork.LEADER,Vector3(.43,.48,-.32),10.75,-1.37,1.44)
		else:
			_shoot(parent,8,axis,6.41,.64,angle+2.1,2)
	var primary := parent.rows[18]
	var out := primary.side*turn
	var heading := (parent.rows[14].tangent*.86+out*.34+Vector3.UP*(.29 if landing else .51)).normalized()
	if primary.center.x*heading.x<.0:
		heading = heading.bounce(Vector3.RIGHT)
	if landing:
		_landing(parent,tine)
		return
	if high and edge and absf(site.z)>38.:
		var side_x := signf(site.z)
		var socket := 4 if side_x>.0 else 5
		var lead := Vector3(side_x*.19,.84,-.66*side_x)
		_graft(parent,socket,Fork.LEADER,lead,14.8+1.83*cos(angle),1.18*side_x,1.48)
		_collar(parent,socket,lead.normalized(),1.17,-1.)
		var fork := Vector3(-side_x*.58,.75,side_x*.47).normalized()
		_graft(parent,8,Fork.LEADER,fork,10.9,-1.71*side_x,1.72)
		_graft(parent,8,Fork.SPUR,Vector3(side_x*.34,.38,-.64*side_x),8.17,angle,2.17)
		_graft(parent,15,Fork.SNAG,Vector3(-side_x*.63,.46,.71*side_x),6.46,1.46,1.34)
		_shoot(parent,14,Vector3(side_x*.44,.76,side_x*.54).normalized(),6.59,.47,angle+2.,2)
		_shoot(parent,15,Vector3(-.59*side_x,.44,side_x*.67).normalized(),7.4,.46,angle-1.56,2)
	elif high and edge and site.z<.0:
		_graft(parent,6,Fork.SNAG,Vector3(.47,.62,.41),6.31,.86,1.86)
		_graft(parent,15,Fork.SPUR,Vector3(.72,.53,-.4),7.83,-1.27,1.76)
	elif high and edge:
		var sign_z := signf(site.z)
		_graft(parent,5,Fork.SPUR,Vector3(sign_z*.34,.38,.71*sign_z),6.37,-.94*sign_z,2.41)
		_graft(parent,16,Fork.SPUR,Vector3(-sign_z*.21,1.03,-.31*sign_z),4.51,1.67*sign_z,1.67)
	elif high and absf(site.x)>=24. and absf(site.z)>29.:
		_outer_fork(parent,turn)
	elif high and absf(site.x)<15. and absf(site.z)<15.:
		_crook(parent,tine,site.x>.0)
	if site.y< -5. and absf(site.x)<20. and absf(site.z)<11.:
		if site.x<.0:
			_graft(parent,17,Fork.SPUR,Vector3(.46,.28,.72),5.62,-1.08,1.74)
			_shoot(parent,18,Vector3(.12,.29,-.93).normalized(),6.48,.39,2.17,2)
		else:
			_shoot(parent,17,Vector3(-.61,.42,-.34).normalized(),6.41,.42,-1.34,2)
	if high or site.y< -11.:
		_shoot(parent,18,heading,6.84+2.04*cos(phase_for(site)),.52,angle*1.76,1)
		_shoot(parent,20,(heading-out*.91).normalized(),2.6,.128,angle+2.33,1)
	var heel := tine.rows[6]
	var aim := (heel.tangent+Vector3.UP*(.27+.51*sin(angle*1.56))).normalized()
	if high and (absf(heel.center.x)>5.2 and aim.x*heel.center.x>.0 or site.y>16.8):
		_shoot(tine,6,aim,5.8+1.43*cos(angle),heel.radius*.91,angle+3.96,1)


func fan(arm: Sweep, phase: float, crowns: Array[Transform3D]):
	var row := arm.rows[-2]
	var forward := row.tangent.slide(Vector3.UP).normalized()
	var axis := Dawn.AXIS.normalized()
	if (row.center-Dawn.POOL).slide(axis).length()<17.:
		return
	for i in 2:
		var lead := forward.rotated(Vector3.UP,.76-i*1.13+.31*sin(phase))
		var direction := (lead+Vector3.UP*(.34+.29*cos(phase*2.31+i))).normalized()
		var reach := 9.3+3.7*cos(i*3.42+phase)
		var socket := arm.rows[-2-i]
		var point := socket.center+direction*reach
		if (point-Dawn.POOL).slide(axis).length()<11.:
			continue
		_branch(socket.center,direction,reach,socket.radius*.64,phase+i*1.81,0)
		_foliage(point,reach*.41,phase+i,crowns)


static func phase_for(site: Vector3) -> float:
	return site.dot(Vector3(.38,.18,.39))


func finish(parent: Node3D, shade: ShaderMaterial):
	leaves.add_mesh(parent,"Leaflets",shade,132.,false)

func _foliage(point: Vector3, radius: float, phase: float, crowns: Array[Transform3D]):
	var angle := .6*sin(phase)+phase
	var axis := Basis(Vector3.UP,angle)
	var span := Vector3(radius,radius*.58,radius*.81)
	var pool := (point-Dawn.POOL).slide(Dawn.AXIS.normalized()).length()
	if pool>9.+radius:
		crowns.append(Transform3D(axis.scaled_local(span),point))


func _crown(root: Vector3, axis: Vector3, distance: float, width: float, phase: float,
		crowns: Array[Transform3D]):
	var lead := axis.slide(Vector3.UP).normalized()
	var side := lead.cross(Vector3.UP)
	var turn := 1. if cos(phase)>.0 else -1.
	var sway := side*turn
	var first := root+(axis*.19-sway*.054+Vector3.UP*.077)*distance
	var crotch := root+(axis*.43+sway*.034+Vector3.UP*.086*sin(3.1*phase))*distance
	var elbow := root+(axis*.72+sway*.148-Vector3.UP*.067)*distance
	var high := root+(axis-sway*.076+Vector3.UP*.14)*distance
	var growth := Sweep.new([root,first,crotch,elbow,high],[width*1.31,width*.93,width*.74,width*.46,width*.21],
			Sweep.Kind.BRANCH,phase,13,2)
	weather(growth,phase)
	for i in 3:
		var k := 4+i*2
		var from := growth.rows[k].center
		var angle := (.87 if i==0 else -.63 if i==1 else .24)*turn
		var aim := lead.rotated(Vector3.UP,angle+.27*cos(phase*3.54+i))
		var branch := (aim+Vector3.UP*(.23+.54*sin(phase+i)*sin(phase+i))).normalized()
		var span: float = distance*[.67,.58,.38][i]*(1.+.15*cos(1.23*phase+i))
		var top := from+branch*span
		var limb_size := width*(.56 if i==0 else .38 if i==1 else .21)
		_branch(from,branch,span,limb_size,phase+i*1.81,1)
		_foliage(top,span*.33,phase*1.33+i,crowns)
		if i<2:
			var half := from.lerp(top,.61)
			_foliage(half,span*.21,phase*1.33+i+.51,crowns)
		growth.shelter(k,growth.angle_at(k,branch),limb_size*1.75,.62,.78)
	growth.bake(heart,maxi(1,ceili(width*1.63)),.139)


func scaffold(stem: Sweep, slot: int, crowns: Array[Transform3D]):
	var outward := stem.rows[20].center.slide(Vector3.UP).normalized()
	for j in 3:
		var k := 29+3*j+posmod(slot*5+j,3)
		var root := stem.rows[k]
		var phase := slot*1.79+j*2.48
		var angle := (1.15 if j==0 else -1.1 if j==1 else .18)+.47*sin(phase*1.47)
		var lead := outward.rotated(Vector3.UP,angle)
		var heading := (lead+Vector3.UP*(.27+.63*absf(sin(phase+.73)))).normalized()
		var span := 21.+5.3*cos(slot+phase*3.71)+j*2.7
		var width := root.radius*(.5+.09*cos(phase*3.36))
		var start := root.center+lead*root.radius*.44
		if (start-Dawn.POOL).slide(Dawn.AXIS.normalized()).length()<14.:
			continue
		stem.shelter(k,stem.angle_at(k,heading),width*2.67,.61)
		_crown(start,heading,span,width,phase,crowns)
