extends RefCounted

const Sweep := preload("res://scripts/forest_sweep.gd")
const Batch := preload("res://scripts/forest_mesh.gd")
const Garden := preload("res://scripts/violet_garden.gd")
const Dawn := preload("res://scripts/violet_dawn.gd")
const Limb := preload("res://scripts/violet_limb.gd")
const Giant := preload("res://scripts/violet_giant.gd")
const Oak := preload("res://scripts/forest_tree.gd")
const ANCHOR_HINT_INSET := .014

var stem: Sweep
var anchors: Array[Vector3]
var sockets := PackedVector3Array()
var garden: Garden
var rng := RandomNumberGenerator.new()
var foliage := RandomNumberGenerator.new()
var bark := Batch.new()
var twigs := Batch.new()
var slot: int
var limbs := Limb.new(bark,twigs)


func _wood(points: Array, radii: Array, kind: Sweep.Kind, sides: int, steps := 3) -> Sweep:
	var seed_angle := foliage.randf() if sides<9 else rng.randf()
	var shape := Sweep.new(points,radii,kind,seed_angle*TAU,sides,steps)
	for ring in shape.rows:
		ring.phase = shape.phase
		if kind==Sweep.Kind.LIMB:
			ring.side = ring.tangent.cross(Vector3.UP).normalized()
			var tip := 1.-smoothstep(.26,1.12,ring.radius)
			ring.up = Vector3.UP.lerp(ring.side.cross(ring.tangent),tip).normalized()
		for j in sides:
			var a := TAU*j/sides
			var seam := a+shape.phase+.059*sin(.35*ring.arc+2.*a)
			var rib := .071*cos(seam*4.)+.039*sin(7.*seam)+.021*cos(13.*seam+.27*ring.arc)
			var ray := ring.up*cos(a)+ring.side*sin(a)
			if kind==Sweep.Kind.LIMB:
				ray.y *= .69 if ray.y>.0 else .83
				rib *= 1.-.95*pow(absf(cos(a)),6.)
			ring.rim[j] = ring.center+ray*ring.radius*(1.+rib)
	return shape


func grow(index: int, spec: Vector4, undergrowth: Garden, anchor_points: Array[Vector3]):
	slot = index
	garden = undergrowth
	anchors = anchor_points
	rng.seed = 13781+index*917
	foliage.seed = 9724+index*518
	var points := []
	var radii := []
	var base := Vector3(spec.x,0,spec.z)
	for y: float in [-286.,-95.,-55.,-31.,-17.,-5.,7.,18.,29.,spec.y-8.,spec.y]:
		var low := smoothstep(11.,120.,-y)
		var high := smoothstep(14.,spec.y,y)
		var lean := Vector3(sin(.12*y+slot),0.,cos(.17*y-2.*slot))
		var bend := base.normalized()*(low*8.-high*5.+smoothstep(120.,280.,-y)*19.)
		points.append(base+Vector3.UP*y+bend+lean*(1.52+1.7*high+3.*low))
		radii.append(spec.w*(1.+.61*low-.53*high-.08*sin(y*.1+slot)))
	radii[-1] = .058
	stem = _wood(points,radii,Sweep.Kind.TRUNK,36,4)
	for i in range(11,32,4):
		var inward := -stem.rows[i].center.slide(Vector3.UP).normalized()
		var angle := stem.angle_at(i,inward)
		for side in [-1.,0.,1.]:
			_add_anchor_hint(stem,i,angle+side*1.21)
			sockets.append(anchors[-1])
	garden.trunk(stem,slot)


func _add_anchor_hint(branch: Sweep, row: int, angle: float):
	var at := branch.point(row,angle)
	anchors.append(at.move_toward(branch.rows[row].center,ANCHOR_HINT_INSET))


func _join(parent: Sweep, row: int, branch: Sweep):
	var start := parent.rows[row]
	var angle := parent.angle_at(row,branch.rows[4].center-start.center)
	var size := branch.rows[0].radius
	parent.shelter(row,angle,size*1.7,.54)
	branch.collar = start
	for k in mini(7,branch.rows.size()):
		var ring := branch.rows[k]
		for j in branch.columns:
			var gap := (ring.rim[j]-start.center).slide(start.tangent).length()
			ring.light[j] *= .5+.5*smoothstep(start.radius*.74,start.radius+size,gap)


func bough(site: Vector3, thickness := .0) -> Vector3:
	var landing := thickness>.0
	var radius := thickness if landing else rng.randf_range(1.2,1.68)
	var point := site+Vector3.UP*radius*(-.69 if landing else .83)
	var base := 0
	var rise := rng.randf_range(5.5,10.)
	for i in stem.rows.size():
		if absf(stem.rows[i].center.y-point.y+rise)<absf(stem.rows[base].center.y-point.y+rise):
			base = i
	var root := stem.rows[base].center
	var forward := (point-root).slide(Vector3.UP).normalized()
	var side := forward.cross(Vector3.UP)
	var turn := 1. if rng.randf()<.5 else -1.
	var flex := side*turn*rng.randf_range(1.65,3.04)
	var crown := rng.randf_range(.75,1.84)
	var curve := sin(.83*site.z+slot*1.6)
	var elbow := root.lerp(point,.26+.052*curve)+Vector3.UP*crown+flex
	var arch := root.lerp(point,.59+.055*curve)-flex*.43
	arch.y = point.y-rng.randf_range(.38,2.4)+1.52*curve
	var next := point+forward*4.2-flex*.36
	next.y += rng.randf_range(-.28,.52)
	var spur := next+forward*rng.randf_range(2.7,5.)-flex*1.3+Vector3.UP*crown
	var tip := spur+forward*2.8+Vector3.UP*rng.randf_range(.71,3.25)+flex*.48
	var divide := 9+posmod(roundi(site.z*5.)+slot*2,7)
	var tine_lead := forward
	if absf(site.x)<1.:
		divide = 15
	elif landing and absf(site.z)<2.:
		next = point+forward*2.56-flex*.51
		spur = next+forward*1.04-side*turn*3.16+Vector3.UP*crown
		tip = spur-forward*2.4-side*turn*3.3+Vector3.UP*1.74
		divide = 11
		tine_lead = forward.rotated(Vector3.UP,-turn*.54)
	var girth := minf(stem.rows[base].radius*.82,radius+2.2)
	var arm := _wood([root,elbow,arch,point-forward*3.45+flex*.28,point,next,spur,tip],
			[girth,lerpf(radius,girth,.64),radius*1.22,radius*1.1,radius,radius*.71,.59,.067],
			Sweep.Kind.LIMB,24)
	_join(stem,base,arm)
	_haunch(arm,base,turn)
	for k in [6,9,12,15]:
		var hint := arm.point(k,PI)
		if k==12 or absf(hint.x)>6.5:
			_add_anchor_hint(arm,k,PI)
	var tine := _fork(arm,divide,tine_lead,turn,radius*(.48+.14*absf(curve)),
			landing and absf(site.x)<1.)
	if absf(tine.point(4,PI).x)>6.5:
		_add_anchor_hint(tine,4,PI)
	if landing:
		Limb.heartwood(arm,divide,false)
		Limb.heartwood(tine,6,true)
		_crest(arm,tine)
	else:
		Limb.age(arm,divide,false)
		Limb.age(tine,6,true)
	limbs.grow(arm,tine,landing,turn)
	var draped := landing and (absf(site.z)<2. and site.x>0. or absf(site.z)>31.)
	var border := landing and absf(site.x)<1.
	_sprigs(arm,draped,border)
	_sprigs(tine,landing and slot<2,border)
	if curve<.72:
		var flank := -turn if slot==9 and site.y>10. else turn
		_offshoot(arm,5+slot%3,flank)
	if landing:
		garden.floor_cover.drape_forks(arm,tine)
	garden.bough(arm,landing)
	garden.bough(tine,false)
	arm.bake(bark,4,.12)
	tine.bake(bark,2,.17)
	return arm.point(12,.0)


func _fork(parent: Sweep, row: int, direction: Vector3, sign_x: float, r: float,
		crossing: bool) -> Sweep:
	var root := parent.rows[row].center
	var lead := direction.rotated(Vector3.UP,-sign_x*rng.randf_range(.64,1.19))
	var length := rng.randf_range(5.6,9.8)
	var fork := root+(direction*.21+lead*.17)*length+Vector3.UP*(.57+.36*sin(root.x))
	var bend := root+lead*(length*.76)+Vector3.UP*rng.randf_range(-.73,1.6)
	var tip := root+lead*length+Vector3.UP*rng.randf_range(.79,4.2)
	if crossing:
		var across := Vector3.RIGHT*signf(direction.x)
		bend += across*length*.46-Vector3.UP*.64
		tip += across*length*.72+Vector3.UP*1.21
	var limb := _wood([root,fork,bend,tip],[r,r*.74,r*.47,.052],Sweep.Kind.LIMB,14)
	_join(parent,row,limb)
	return limb


func _offshoot(parent: Sweep, row: int, side: float):
	var base := parent.rows[row]
	var socket := parent.point(row,side*1.87)
	var root := socket.lerp(base.center,.09)
	var forward := base.tangent.slide(Vector3.UP).normalized()
	var ease := base.side*side
	var bend := root+ease*1.33+forward*2.42-Vector3.UP*1.06
	var tip := bend+ease*2.04+forward*1.67+Vector3.UP*.54
	var runner := _wood([root,bend,tip],[.29,.158,.046],Sweep.Kind.BRANCH,8)
	runner.bake(twigs,1,.19)
	garden.spray(tip,ease,.56)
	for i in [2,4]:
		var origin := runner.rows[i].center
		var end := origin+ease*(1.58 if i==2 else -1.17)+forward*1.41+Vector3.UP*.41
		var blade := _wood([origin,origin.lerp(end,.61)-Vector3.UP*.32,end],
				[.096,.071,.032],Sweep.Kind.BRANCH,4,2)
		blade.bake(twigs,1,.22)
		garden.spray(end,ease,.71)


func _shoots(arm: Sweep, border: bool):
	var collar := arm.rows[-3]
	var tip := arm.rows[-1]
	var phase := collar.center.x*.92+collar.center.z*1.23
	var wear := .5+.5*sin(phase)
	if wear<.32 and not border:
		return
	var side := collar.side*(1. if cos(phase)>.0 else -1.)
	for j in (3 if wear>.78 or border else 2):
		var angle := phase+2.4*j
		var across := side if j==1 else -side
		var lead := (collar.tangent*.61+across*.93).normalized()
		var width := (.56+.53*wear) if j==0 else (1.53+.82*cos(angle))
		var foot := arm.rows[-4].center if j==1 else collar.center
		var joint := foot+lead*width*.54+Vector3.UP*(.26+.2*sin(angle))
		if j==0:
			if foot.distance_squared_to(tip.center)>9.:
				if absf(foot.x)<9. and absf(foot.z)<6.:
					joint = foot+collar.tangent*.69+across*.31-Vector3.UP*.68
				else:
					joint = foot+collar.tangent*1.17+across*1.44+Vector3.UP*.75
			else:
				joint = tip.center+across*collar.radius*.39-tip.tangent*.16
		var end := joint+lead*width*.53+Vector3.UP*(.26+.52*cos(angle))
		if absf(foot.x)<5.8 and absf(end.x)<absf(foot.x):
			end.x = foot.x
		var bend := joint.lerp(end,.52)+across*.11-Vector3.UP*.061
		var twig := Sweep.new([foot,joint,bend,end],[.127,.094,.041,.009],
				Sweep.Kind.BRANCH,angle,4,2)
		twig.bake(twigs,1,.21)
		if j==1:
			var bud := joint+collar.tangent*.68+Vector3.UP*.36-across*.17
			var branch := Sweep.new([joint,bud,end.lerp(bud,.76)+Vector3.UP*.48],
					[.073,.046,.009],Sweep.Kind.BRANCH,angle,4,2)
			branch.bake(twigs,1,.22)
			if absf(end.x)>5.3:
				garden.bud(end,lead,.66+.27*wear)


func _sprigs(parent: Sweep, trailing := false, border := false):
	_shoots(parent,border)
	for j in 4:
		var start := parent.rows[-1-j]
		var first := start.tangent.slide(Vector3.UP).normalized()
		var outward := first.rotated(Vector3.UP,(1. if j%2 else -1.)*rng.randf_range(.43,1.53))
		var size := rng.randf_range(1.62,3.54)
		var root := start.center
		var mid := root+(.25*first+.32*outward+Vector3.UP*rng.randf_range(-.15,.38))*size
		var tip := root+(outward+Vector3.UP*rng.randf_range(.09,.86))*size
		if trailing:
			var central := absf(root.z)<14.
			if central and j==0 and root.x<.0:
				mid = root+(.38*start.tangent+.14*outward-.09*Vector3.UP)*size
				tip = root+(.49*first+.46*outward-.28*Vector3.UP)*size
			elif central and j==0:
				mid = root+(.38*start.tangent-.106*outward)*size
				tip = root+(.49*first-.56*outward+.21*start.tangent)*size
			elif central and j==1 and root.x>.0:
				mid = root+(.34*start.tangent+.22*outward-.13*Vector3.UP)*size
				tip = root+(.77*outward-.27*Vector3.UP)*size
			else:
				mid.y = root.y-size*(.28+.11*cos(j*3.1))
				tip.y = root.y-size*(.72+.23*sin(j*2.4))
		if absf(root.x)>3.5 and absf(tip.x)<3.5:
			tip.x = signf(root.x)*3.5
		var diameter := .083+.029*smoothstep(1.72,3.37,size)
		var twig := _wood([root,mid,tip],[minf(.14,start.radius+.035),diameter*.89,diameter*.43],
				Sweep.Kind.BRANCH,4,2)
		twig.bake(twigs,1,.23)
		if j==0:
			var node := twig.rows[-2].center if trailing else root
			garden.bud(node,first,.54 if trailing else .84,trailing)
		if j==0 and (border or trailing and absf(root.z)>29.):
			garden.finial(root,first,trailing)
		if border and j<2:
			var socket := root+start.up*start.radius*.53
			garden.bud(socket,-first if j==0 else -outward,1.12 if j==0 else .82,j==1)
		garden.spray(tip,outward,.77 if trailing else 1.)
		garden.spray(mid,first,.29 if trailing else .91)


func finish(parent: Node3D, material: ShaderMaterial):
	_canopy()
	limbs.scaffold(stem,slot,garden.crowns)
	var elbow := Giant.new().grow(slot,stem,bark,garden.crowns,parent,material)
	_fluting(elbow)
	elbow.bake(bark,23,.12)
	stem.rows = stem.rows.slice(8)
	stem.bake(bark,9,.10)
	var body := Giant.solid(parent,"Heartwood%02d"%slot,bark,material)
	var sprays := MeshInstance3D.new()
	sprays.name = "Twigs"
	sprays.mesh = twigs.surface(garden.wood)
	sprays.visibility_range_end = 128.
	sprays.visibility_range_end_margin = 3.
	sprays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(sprays)
	var branches := StaticBody3D.new()
	branches.name = "BranchTips"
	branches.collision_layer = Oak.TWIG_LAYER
	branches.collision_mask = 0
	var twigs_shape := CollisionShape3D.new()
	var triangle_mesh := sprays.mesh.create_trimesh_shape()
	triangle_mesh.backface_collision = true
	twigs_shape.shape = triangle_mesh
	branches.add_child(twigs_shape)
	sprays.add_child(branches)
	limbs.finish(body,garden.leaflets)


func _fluting(elbow: Sweep):
	var face := -stem.rows[20].center.slide(Vector3.UP).normalized()
	var seed_angle := stem.angle_at(20,face)
	for j in 8:
		var phase := slot*1.53+j*2.4
		var bearing := seed_angle+j*TAU/8.+.36+.096*cos(phase)
		var span := 1.62+.52*sin(phase)+.38*cos(slot+j)
		var path := []
		var widths := []
		var start := 34+j%4
		for k in range(start,8,-2):
			var foot := smoothstep(9.,82.,-stem.rows[k].center.y)
			var high := smoothstep(.0,6.,start-k)
			var angle := bearing+.116*sin(phase+k*.34)+.061*cos(.86*k-phase)
			var outward := stem.rows[k].center.direction_to(stem.point(k,angle))
			var side := outward.cross(Vector3.UP)
			var distance_out := (.21+.52*sin(phase+k*.58))*span+foot*(6.+3.*cos(phase))
			if k<=12:
				distance_out *= .31
			var surface := stem.point(k,angle)+outward*distance_out+side*foot*3.7*sin(phase-k*.3)
			var notch := .0
			for socket in sockets:
				notch = maxf(notch,1.-smoothstep(.81,3.73,surface.distance_to(socket)))
			var pinch := maxf(.7*(1.-smoothstep(11.,13.,k)),(1.-high)*.48+notch*.52)
			path.append(surface.lerp(stem.rows[k].center,pinch))
			widths.append(span*(.33+.67*high+.13*sin(phase+k*.72)+1.31*foot))
			if k>12 and k<32:
				stem.shelter(k,angle,span*1.48,.58)
		var limit := 2+2*(j%3)
		for k in range(12,limit-1,-2):
			var end := smoothstep(.0,2.7,k-limit)
			var angle := bearing+.14*sin(phase+k*.72)+.06*cos(phase-.82*k)
			var surface := elbow.point(k,angle)
			var core := elbow.rows[k]
			var outward := core.center.direction_to(surface)
			var flare := span*(1.71+1.54*sin(k*.64+phase))
			var p := surface+outward*flare*.34
			var proportion := .69+.31*end
			path.append(core.center.lerp(p,proportion))
			elbow.shelter(k,angle,span*2.82,.58)
			widths.append(span*(.17+end*(1.57+.24*cos(k+phase))))
		var rib := Sweep.new(path,widths,Sweep.Kind.ROOT,phase,10,2)
		var along := stem.rows[20].up*cos(bearing)+stem.rows[20].side*sin(bearing)
		_carve(rib,along.cross(Vector3.UP),.55)
		rib.bake(bark,2,.106)
		garden.ridge(rib,along,j+slot)


func _carve(rib: Sweep, across: Vector3, width: float):
	for ring in rib.rows:
		ring.phase = rib.phase
		var narrow := across.slide(ring.tangent).normalized()
		for j in rib.columns:
			var offset := ring.rim[j]-ring.center
			var crease := .11*sin(j*TAU*3./rib.columns+.08*ring.arc)
			offset -= narrow*(offset.dot(narrow)*(1.-width-crease))
			ring.rim[j] = ring.center+offset


func _crest(arm: Sweep, tine: Sweep):
	var end := arm.rows[12].center
	if absf(end.x)>1.:
		return
	var seed_angle := arm.phase
	for j in 2:
		var path := []
		var widths := []
		for i in 10:
			var u := float(i)/9.
			var k := i+2 if j==0 else i+9
			var fork := j==1 and k>=15
			var limb := tine if fork else arm
			var row := k-14 if fork else k
			var ring := limb.rows[row]
			var angle := -1.89-.25*sin(seed_angle+i*.63) if j==0 else -2.17+.39*sin(i*.54)
			var scale := (.71+.23*sin(u*PI*1.28)) if j==0 else .45+.25*sin(i*1.23)
			if fork:
				angle = -1.91+u*.43
				scale *= .73
			var sunken := .11+.12*sin(3.6*u+seed_angle)+.43*pow(absf(2.*u-1.),6.)
			var foot := limb.point(row,angle)
			sunken += .34*(1.-smoothstep(.5,2.6,absf(ring.center.x)))
			path.append(foot.lerp(ring.center,sunken))
			widths.append(lerpf(.044,scale,smoothstep(.0,.26,minf(u,1.-u))))
			limb.shelter(row,angle,scale*1.57,.41,.45)
		var seam := Sweep.new(path,widths,Sweep.Kind.ROOT,seed_angle+j,10,2)
		_carve(seam,arm.rows[5].side,.81)
		Limb.weather(seam,seed_angle+j)
		seam.bake(bark,1,.164)


func _haunch(arm: Sweep, base: int, turn: float):
	var origin := stem.rows[base].center
	var toward := (arm.rows[5].center-origin).slide(Vector3.UP).normalized()
	var side := toward.cross(Vector3.UP)
	var bearing := stem.angle_at(base,toward)
	var width := arm.rows[0].radius
	for n: float in [turn,-turn]:
		var inset := n*(.41 if n==turn else .19)
		var low := base-(5 if n==turn else 3)
		var foot := stem.point(low,bearing+inset)-toward*1.43
		var shoulder := stem.point(base-1,bearing+inset*.94)
		var side_angle := n*(2.47 if n==turn else 2.04)
		var joint := arm.point(3.7,side_angle)
		var start := foot.lerp(shoulder,.51)+toward*.53+side*.61*n
		var knee := shoulder.lerp(joint,.46)+Vector3.DOWN*.82+toward*.36
		var last := arm.point(5.65,side_angle-.15*n).lerp(arm.rows[6].center,.25)
		var radius := width*(.47 if n==turn else .33)
		var support := Sweep.new([foot,start,shoulder,knee,joint,last],
				[.37,radius*.76,radius,radius*.91,radius*.63,.041],Sweep.Kind.ROOT,base*.81+n,10,3)
		_carve(support,side,.71)
		support.bake(bark,2,.111)
		arm.shelter(3.7,side_angle,radius*1.27,.54)


func _opening(point: Vector3, root: Vector3) -> Vector3:
	var axis := Dawn.AXIS.normalized()
	var offset := (point-Dawn.POOL).slide(axis)
	var start := (root-Dawn.POOL).slide(axis).normalized()
	var angle := start.signed_angle_to(offset,axis)
	var rim := start.rotated(axis,clampf(angle,-1.65,1.65))
	return point-offset+rim*maxf(11.,offset.length())


func _canopy():
	var high := stem.rows[-1].center
	var out := high.slide(Vector3.UP).normalized()
	_crown(high,5.8)
	for j in 4:
		var index := stem.rows.size()-3-j*2
		var root := stem.rows[index].center
		var lead := out.rotated(Vector3.UP,(j-1.5)*1.23+.33*sin(slot*1.89))
		var side := lead.cross(Vector3.UP)
		var reach := rng.randf_range(19.,31.)
		var target := _opening(high+lead*reach+Vector3.UP*rng.randf_range(-3.,13.),root)
		var middle := _opening(root.lerp(target,.46)+side*(3.8*sin(j+slot))-Vector3.UP*(2.9*cos(slot*1.7+j)),root)
		var elbow := _opening(root.lerp(target,.76)+Vector3.UP*1.33,middle)
		var trunk := _wood([root,middle,elbow,target],[2.43,1.71,.93,.06],Sweep.Kind.BRANCH,10,2)
		var tip := _opening(middle+side*16.3+lead*10.8+Vector3.UP*7.6,middle)
		var fork := _opening(middle.lerp(tip,.59)-Vector3.UP*2.7,middle)
		var split := _wood([middle,fork,tip],
				[1.28,.74,.07],Sweep.Kind.BRANCH,8,2)
		if j%3!=1:
			garden.pendant(trunk,j+slot)
		trunk.bake(bark,3,.11)
		split.bake(bark,2,.13)
		limbs.fan(trunk,slot*2.51+j,garden.crowns)
		limbs.fan(split,slot*2.67+j+1.83,garden.crowns)
		_crown(target,rng.randf_range(4.7,8.8))
		_crown(tip,rng.randf_range(3.4,6.1))
		_scion(middle,side,slot+2.4*j)
		if absf(root.z)>48.:
			_scion(fork,-lead,2.4*j-slot)
		if absf(root.z)>64.:
			_scion(trunk.rows[-2].center,-side,slot-2.1*j)
			_scion(split.rows[-2].center,lead,1.89*j+slot)
		garden.bud(trunk.rows[-2].center,elbow.direction_to(target),2.09)
		garden.bud(split.rows[-2].center,fork.direction_to(tip),1.81)


func _scion(point: Vector3, side: Vector3, angle: float):
	if point.y<33. or (point-Dawn.POOL).slide(Dawn.AXIS.normalized()).length()<19.:
		return
	var span := 2.74+.71*cos(angle)
	var stem_end := point+side*span*.41+Vector3.UP*1.45
	var top := point+side*span+Vector3.UP*span*1.06
	var bend := stem_end.lerp(top,.48)+side*.44
	var twig := Sweep.new([point,stem_end,bend,top],[.181,.132,.093,.034],
			Sweep.Kind.BRANCH,angle,4,2)
	twig.bake(twigs,1,.13)
	var mat := Basis(Vector3.UP,angle).rotated(side,.35).scaled_local(Vector3(span,span*1.26,span))
	garden.crowns.append(Transform3D(mat,stem_end))
	if absf(point.z)>46. or cos(angle)>.15:
		garden.crowns.append(Transform3D(mat.rotated(Vector3.UP,1.71).scaled(Vector3.ONE*.65),top))


func _crown(p: Vector3, radius: float):
	var local := p-Dawn.POOL
	var gap := local.slide(Dawn.AXIS.normalized()).length()
	var size := minf(radius,maxf(2.6,.58*(gap-5.45)))
	var scale_by := Vector3(size,rng.randf_range(.85,1.15)*size,size*rng.randf_range(.8,1.25))
	var direction := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(scale_by)
	garden.crowns.append(Transform3D(direction,p))
