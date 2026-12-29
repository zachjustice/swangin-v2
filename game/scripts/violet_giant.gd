extends RefCounted

const Sweep := preload("res://scripts/forest_sweep.gd")
const Batch := preload("res://scripts/forest_mesh.gd")
const Dawn := preload("res://scripts/violet_dawn.gd")
const RINGS := preload("res://assets/forest/reach/sections.tres")
const PARENTS := [
	Vector3(-131.,54.,-23.), Vector3(-98.,61.,107.),
	Vector3(120.,51.,66.), Vector3(167.,64.,-66.)
]
const ORIGINS := [1,3,0,2,0,2,0,1,0,3]
const LEADERS := [2,0,3,1]
const DROPS := [-121.,-88.,-101.,-128.,-136.,-93.,-113.,-92.,-82.,-129.]
var base: Vector3
var size: float
var phase: float
var crowns: Array[Transform3D]
var trunk := Batch.new()


static func solid(parent: Node3D, label: String, bark: Batch,
		surface: ShaderMaterial, shadows := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	parent.add_child(body)
	var wood := bark.add_mesh(body,"Bark",surface,.0,false)
	if shadows:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bark.points
		arrays[Mesh.ARRAY_INDEX] = bark._reduced(3)
		var shade := MeshInstance3D.new()
		shade.name = "Shade"
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		shade.mesh = shape
		body.add_child(shade)
	var collider := CollisionShape3D.new()
	collider.shape = wood.mesh.create_trimesh_shape()
	body.add_child(collider)
	body.set_meta(&"bark",wood.mesh.generate_triangle_mesh())
	return body


func grow(slot: int, stem: Sweep, bark: Batch, leaves: Array[Transform3D],
		forest: Node3D, surface: ShaderMaterial) -> Sweep:
	var number: int = ORIGINS[slot]
	var spec: Vector3 = PARENTS[number]
	base = spec.slide(Vector3.UP)
	size = spec.y
	phase = number*2.79+1.38
	crowns = leaves
	if slot==LEADERS[number]:
		_giant()
		solid(forest,"Giant%02d"%number,trunk,surface,false)
	return _elbow(slot,stem)


func _center(y: float) -> Vector3:
	var twist := phase+y*.011
	var drift := Vector3(sin(twist)+.33*sin(3.62*twist),.0,cos(1.4*twist)+.31*cos(twist*3.67))
	return base+Vector3.UP*y+drift*6.2+base.normalized()*maxf(.0,y-82.)*.098


func _wood(path: Array, widths: Array, sections: int, steps: int,
		seed_angle: float, shape := Sweep.Kind.ROOT) -> Sweep:
	var limb := Sweep.new(path,widths,shape,seed_angle,sections,steps)
	for row in limb.rows:
		var t := row.arc*.021+seed_angle
		row.phase = seed_angle
		for j in sections:
			var a := j*TAU/sections
			var s := a+seed_angle+.16*sin(t*.84)+.091*sin(2.*a+1.6*t)
			var relief := .073*cos(4.*s)+.066*sin(7.*s+.63*t)+.046*cos(11.*s-.3*t)
			if sections>=28:
				relief += .032*sin(16.*s+1.1*t)
			if sections==56:
				var x := posmod(roundi(a*72./TAU+phase*9.+2.81*sin(.54*t)),72)
				var y := clampi(roundi((row.center.y+430.)*.088),0,63)
				var sample := RINGS.get_pixel(x,y)
				var tooth := .36*(sample.r-.502)+.17*(sample.g-.502)
				relief = .72*relief+tooth+.044*sin(2.*a+phase+.33*t)
			var spoke := row.up*cos(a)+row.side*sin(a)
			row.rim[j] = row.center+spoke*row.radius*(1.+relief)
			row.light[j] = clampf(.86+relief*2.1,.42,1.)
	return limb


func _elbow(slot: int, stem: Sweep) -> Sweep:
	var foot := stem.rows[8]
	var root := _center(DROPS[slot])
	var lead := (foot.center-root).slide(Vector3.UP).normalized()
	var side := lead.cross(Vector3.UP)
	var join := root+lead*size*.57
	var curl := side*(8.*cos(1.83*slot)+3.*sin(3.4*slot))
	var bay := join.lerp(foot.center,.29)+curl+Vector3.UP*9.
	var crook := join.lerp(foot.center,.61)-curl*.34
	crook.y = foot.center.y-19.-5.*sin(slot*2.76)
	var knee := foot.center.lerp(crook,.33)-Vector3.UP*5.4
	var arm := _wood([join,bay,crook,knee,foot.center],
			[size*.52,21.+3.*cos(slot*2.46),15.8,10.6,foot.radius],36,3,1.4*slot)
	var last := arm.rows[-1]
	var angle := last.up.signed_angle_to(foot.up.slide(last.tangent).normalized(),last.tangent)
	for row in arm.rows:
		for j in arm.columns:
			row.rim[j] = row.center+(row.rim[j]-row.center).rotated(row.tangent,angle)
	last.rim = foot.rim
	return arm


func _giant():
	var heights := [-571.,-421.,-318.,-244.,-168.,-114.,-72.,-38.,-12.,31.,67.,114.,166.,234.,296.,371.,431.,495.]
	var widths := [1.71,1.42,1.31,1.18,1.13,1.12,1.06,1.02,.98,1.,.91,.94,.84,.78,.65,.54,.38,.046]
	var path := []
	var radii := []
	for i in heights.size():
		path.append(_center(heights[i]))
		radii.append(widths[i]*size)
	var bole := _wood(path,radii,56,2,phase,Sweep.Kind.TRUNK)
	for i in 11:
		_buttress(bole,i)
	for i in 5:
		_lower_bough(bole,i)
	bole.bake(trunk,roundi(TAU*size/4.),.12)
	for i in 11:
		var root := bole.rows[19+i].center
		var bearing := phase+2.4*i
		var extent := size*(1.78+.71*sin(phase+i*1.14)+.062*i)
		var reach := Vector3.FORWARD.rotated(Vector3.UP,bearing)*extent
		var peak := root+reach+Vector3.UP*(48.+9.*i+17.*cos(3.54*phase+i))
		_fan(root,peak,bearing)
	_crown(path[-1],48.,phase)


func _lower_bough(bole: Sweep, index: int):
	var seed_angle := phase*1.83+index*2.4
	var row := 12+index*2
	var inward := -base.normalized()
	var face := inward.rotated(Vector3.UP,.81*sin(seed_angle))
	var side := face.cross(Vector3.UP)*signf(cos(1.36*seed_angle))
	var turn := bole.angle_at(row,face)
	var foot := bole.point(row,turn)
	var reach := 11.+4.3*cos(seed_angle)
	var root := foot-face*6.4-Vector3.UP*3.4
	var knuckle := foot+face*reach*.39+side*2.38+Vector3.UP*2.86
	var pitch := 9.48+5.11*sin(2.75*seed_angle)
	var elbow := foot+face*reach*.72+side*reach*.58+Vector3.UP*pitch
	var point := elbow+face*5.2+side*7.3+Vector3.UP*3.01
	if point.slide(Vector3.UP).length()<68. or knuckle.slide(Vector3.UP).length()<68.:
		return
	var tip := knuckle+face*7.04-side*(5.57+4.6*sin(seed_angle))+Vector3.UP*6.1
	var shoot := _wood([root,knuckle,elbow,point],[3.54,2.31,1.21,.2],8,2,seed_angle)
	var branch := _wood([knuckle,knuckle.lerp(tip,.61)-Vector3.UP*2.11,tip],[1.62,.78,.16],7,2,seed_angle+.73)
	shoot.bake(trunk,3,.16)
	branch.bake(trunk,2,.16)
	bole.shelter(row,turn,14.,.67)
	_crown(point,6.4+2.6*cos(seed_angle),seed_angle)
	_crown(elbow,3.54,seed_angle+1.37)
	_crown(tip,5.3+1.71*sin(seed_angle),-seed_angle)
	_crown(knuckle,2.81,1.33-seed_angle)


func _buttress(bole: Sweep, index: int):
	var turn := phase+index*2.4
	var origin := phase+index*TAU/11.
	var start := 27+index%6
	var path := []
	var widths := []
	for k in range(start,-1,-1):
		var row := bole.rows[k]
		var low := smoothstep(10.,324.,-row.center.y)
		var angle := origin+.142*sin(turn+k*.48)+.062*cos(.83*k-turn)
		var point := bole.point(k,angle)
		var normal := row.center.direction_to(point)
		var fin := 8.5+3.3*sin(turn+k*.72)+low*7.3
		var flare := low*(12.+8.*sin(turn))+1.68*sin(turn*2.37+k*.57)-1.4
		var toe := point+normal*flare
		toe.y -= 3.*low
		path.append(row.center.lerp(toe,smoothstep(-.57,3.1,start-k)))
		widths.append(fin)
		bole.shelter(k,angle,fin*2.27,.58)
	var rib := _wood(path,widths,12,1,turn)
	if index==9 and base==PARENTS[0].slide(Vector3.UP):
		_western_fork(rib)
	rib.bake(trunk,14,.12)
	var row := start-17-posmod(index+roundi(phase)+2,5)
	var face := base.direction_to(rib.rows[row].center.slide(Vector3.UP))
	if face.dot(-base.normalized())>.29:
		var edge := rib.angle_at(row,face)
		var radius := 8.84+2.31*sin(turn)
		_crown(rib.point(row,edge),radius,turn)
		_crown(rib.point(row+.22,edge+.71),radius*.57,turn*2.4)
		_crown(rib.point(row-.27,edge-.46),radius*.69,turn+1.9)
		_crown(rib.point(row-.46,edge-.73),radius*.35,turn-1.4)


func _western_fork(rib: Sweep):
	var heel := rib.rows[13].center
	var joint := rib.point(12.32,.81)
	var flare := rib.point(11.92,1.31)+Vector3(.71,.0,2.48)
	var crook := rib.point(11.68,1.75)+Vector3(-2.82,-1.53,3.84)
	var crown := rib.point(11.21,2.06)+Vector3(-5.53,1.82,3.23)
	var spur := _wood([heel,joint,flare,crook,crown],[2.84,2.33,1.72,1.28,.16],12,3,2.87)
	var knee := joint.lerp(flare,.76)+Vector3(3.8,1.58,-1.04)
	var bend := knee.lerp(crown,.42)+Vector3(2.13,2.07,-.83)
	var tip := rib.point(11.36,.41)+Vector3(1.31,1.59,2.25)
	var shoot := _wood([joint,knee,bend,tip],[1.46,1.17,.68,.083],9,3,.76)
	spur.bake(trunk,3,.12)
	shoot.bake(trunk,2,.12)
	rib.shelter(12.32,.81,5.76,.62)
	_crown(crown,5.18,1.58)
	_crown(crook,2.46,3.23)
	_crown(tip,3.06,-1.12)
	_crown(knee,1.86,-.77)


func _fan(root: Vector3, tip: Vector3, seed_angle: float):
	var normal := (tip-root).slide(Vector3.UP).normalized()
	var side := normal.cross(Vector3.UP)
	var knee := root.lerp(tip,.4)+side*13.+Vector3.UP*14.
	var bend := root.lerp(tip,.72)-side*7.
	var axis := Dawn.AXIS.normalized()
	for point in [knee,bend,tip]:
		if (point-Dawn.POOL).slide(axis).length()<42.:
			return
	var arm := _wood([root,knee,bend,tip],[19.,13.,7.,1.3],12,3,seed_angle)
	arm.bake(trunk,19,.12)
	_crown(tip,27.,seed_angle)
	for j in 3:
		var fork := arm.rows[3+2*j].center
		var angle := (.61+.52*cos(j*2.81))*(-1. if j==1 else 1.)
		var lead := normal.rotated(Vector3.UP,angle)
		var top := fork+lead*(44.+11.*sin(seed_angle+j))+Vector3.UP*(31.+j*7.)
		var joint := fork.lerp(top,.42)+side*8.64
		var limb := _wood([fork,joint,top],[8.,4.6,.74],9,2,angle)
		limb.bake(trunk,8,.12)
		_crown(top,23.+7.*cos(seed_angle+2.73*j),angle)


func _crown(at: Vector3, radius: float, bearing: float):
	var span := (at-Dawn.POOL).slide(Dawn.AXIS.normalized()).length()
	var r := minf(radius,maxf(1.,(span-9.)*.53))
	var basis := Basis(Vector3.UP,bearing)
	if radius<13.:
		basis = basis.rotated(basis.x,.26*sin(1.79*bearing))
	basis = basis.scaled_local(Vector3(r,r*(.96 if radius<13. else .74),r*1.27))
	crowns.append(Transform3D(basis,at))
