extends RefCounted

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const Mode := Climber.SurfaceGrip.Mode
const IK := preload("res://scripts/explorer_ik.gd")
const STRIDE := 1.42
const MAX_CADENCE := 2.55
const TOE := Vector3(0,-.079,-.212)

var weight := .0
var grip_load := .0
var brace := .0
var _leave := .0
var _along_edge := false
var _replant := .0
var _short_step := .0
var _perch := .0
var _floor_load := Vector2.ZERO
var shift := Vector3.ZERO
var balance := .0
var hip := Vector3.ZERO
var lean := .0
var twist := .0
var roll := .0
var look := Vector3.ZERO
var mantle := .0
var _ledge := .0
var _hang := preload("res://scripts/explorer_ledge.gd").new()
var _suspended := .0
var dangle := .0
var phase := .0
var _stride := STRIDE
var _travel := Vector2.ZERO
var _slope := .0
var _corner := Vector2.ZERO
var _mark: Array[Vector3] = [Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
var _drift: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var _wrists: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _ankles: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _boots: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _brace: Array[float] = [.0,.0]
var _push := -1
var _plant := Vector3.ZERO
var _wood: TriangleMesh
var _grip: Climber.SurfaceGrip
var _frame := Transform3D.IDENTITY
var _wall_normal := Vector3.ZERO
var _crease := Vector2.ZERO
var _probe := PhysicsRayQueryParameters3D.new()
var _contact := KinematicCollision3D.new()


func reset():
	_replant = .0
	_short_step = .0
	_perch = .0
	_floor_load = Vector2.ZERO
	_wood = null
	weight = .0
	grip_load = .0
	brace = .0
	_leave = .0
	_along_edge = false
	_ledge = .0
	_hang.reset()
	_suspended = .0
	dangle = .0
	mantle = .0
	_travel = Vector2.ZERO
	_slope = .0
	_corner = Vector2.ZERO
	_crease = Vector2.ZERO
	_mark.fill(Vector3.INF)
	_drift.fill(Vector3.ZERO)
	phase = .0
	_stride = STRIDE
	_brace.fill(.0)
	_push = -1


func push_off(rig: Node3D) -> float:
	if weight<.4 or _ledge>.0:
		return .0
	_push = int(_ankles[1].y<_ankles[0].y)
	if _mark[2].is_finite()!=_mark[3].is_finite():
		_push = int(_mark[3].is_finite())
	_plant = rig.to_global(_ankles[_push])
	return 2.*_push-1.


func _dash_away(actor: Actor, rig: Node3D, yaw: float, dt: float):
	var elapsed := Actor.DASH_PERIOD-actor.dash_cooldown
	if elapsed==.0:
		_along_edge = weight>.0 and absf(actor.velocity.dot(rig.global_basis.x))>10.
	if not _along_edge:
		return
	var travel := actor.velocity.slide(Vector3.UP)
	if actor.hooked or actor.grounded or travel.length_squared()<64. or elapsed>=.47:
		_along_edge = false
		return
	var bearing := atan2(-travel.x,-travel.z)
	var turn := angle_difference(yaw,lerp_angle(bearing,actor.rotation.y,smoothstep(.24,.47,elapsed)))
	rig.rotation.y = angle_difference(actor.rotation.y,yaw+clampf(turn,-16.*dt,16.*dt))


func _anticipate(actor: Actor, rig: Node3D) -> bool:
	if actor.velocity.dot(rig.global_basis.z)>-2.:
		return false
	var ahead := .11+.075*smoothstep(13.,26.,actor.velocity.length())
	if not actor.test_move(actor.global_transform,actor.velocity*ahead,_contact):
		return false
	var face := _contact.get_normal()
	var out := face.slide(Vector3.UP).normalized()
	if out.dot(rig.global_basis.z)<.74 or absf(face.y)>.72:
		return false
	_probe.from = _contact.get_position()-out*.12
	_probe.from.y = actor.global_position.y+1.98
	_probe.to = _probe.from-Vector3.UP*1.83
	_probe.collision_mask = 1
	var rim := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if not rim or rim.normal.y<.54 or not rim.collider.has_meta(&"bark"):
		if not _contact.get_collider().has_meta(&"bark") or _contact.get_collider_shape_index()!=0:
			return false
		if grip_load==.0:
			reset()
		_ledge = .0
		var incline := smoothstep(.18,.62,face.y)
		_slope = clampf(face.y/maxf(.65,face.dot(out)),.0,.8)
		for i in 2:
			var s := 2.*i-1.
			_wrist(i,s,Vector3(.246*s,1.52+.14*s-.32*incline,-.655-.37*incline),PI*.5)
		return true
	if grip_load==.0:
		reset()
	_ledge = 1.
	var lip := rig.to_local(rim.position+out*.12)
	var over := Vector3(0,maxf(lip.y+.07,1.13),maxf(lip.z,-.63))
	for i in 2:
		_hand(rig,i,2.*i-1.,over,Vector3.ZERO)
	return true


func follow(actor: Actor, rig: Node3D, yaw: float, delta: Vector3, incoming: Vector3, clock: float, dt: float):
	_leave = .0
	_replant = move_toward(_replant,.0,dt*4.)
	if not actor is Climber or actor.grip.mode==Mode.FREE or actor.dead:
		if _grip:
			_grip = null
			_mark.fill(Vector3.INF)
			_drift.fill(Vector3.ZERO)
		if weight>.0 and _ledge>.0:
			_hang.reset()
		if actor.hooked or actor.grounded or actor.dead or actor.velocity.y>=.0 or actor.dash_cooldown==Actor.DASH_PERIOD:
			dangle = .0
		else:
			dangle = move_toward(dangle,.0,dt*3.25)
		_dash_away(actor,rig,yaw,dt)
		weight = move_toward(weight,.0,dt*(11. if actor.hooked else 7.))
		if _suspended>.0 and weight>.0 and not actor.hooked:
			_leave = 1.-weight
		if _push>=0:
			if weight==.0 or actor.hooked or actor.grounded:
				_push = -1
			else:
				_ankles[_push] = rig.to_local(_plant)
		var ready := false
		if actor.hooked or actor.grounded or actor.velocity.y>.0 or actor.dash_cooldown>Actor.DASH_PERIOD-.45:
			grip_load = weight
		else:
			ready = actor is Climber and not actor.dead and weight==.0 and _anticipate(actor,rig)
			grip_load = move_toward(grip_load,.94 if ready else weight,dt*8.)
		if _leave>.0:
			grip_load = 1.-smoothstep(.33,1.,_leave)
		if ready:
			brace = smoothstep(.12,.56,_slope)*grip_load*(1.-_ledge)
			if _ledge==.0:
				var face := _contact.get_normal()
				var turn := angle_difference(yaw,atan2(face.x,face.z))*(1.-exp(-21.*grip_load*dt))
				rig.rotation.y = angle_difference(actor.rotation.y,yaw+clampf(turn,-5.*dt,5.*dt))
		else:
			brace = move_toward(brace,.0,dt*9.)
		return
	var climber := actor as Climber
	var grip := climber.grip
	_grip = grip
	_along_edge = false
	_push = -1
	var gap := angle_difference(yaw,atan2(grip.normal.x,grip.normal.z))
	var turn := clampf(gap,-15.*dt,15.*dt)
	rig.rotation.y = angle_difference(actor.rotation.y,yaw+turn)
	var rim := grip.mode!=Mode.WALL and (not grip.braced or grip.progress>.0)
	if mantle>.0 and grip.low_step(actor):
		var load := weight
		reset()
		_replant = load
	elif weight==.0:
		if grip_load==.0 or _ledge!=float(rim):
			reset()
		_ledge = float(rim)
	mantle = grip.progress if grip.mode==Mode.MANTLE else .0
	_wood = grip.hold.bark() if mantle>.0 else null
	if _wood:
		_frame = rig.global_transform
		_frame.origin -= grip.hold.body.global_position
	if grip.braced:
		_ledge = smoothstep(.0,.25,mantle)
	else:
		_ledge = move_toward(_ledge,float(rim),dt*7.)
	var facing := smoothstep(-.18,.84,rig.global_basis.z.dot(grip.normal))
	weight = move_toward(weight,facing,dt*8.)
	grip_load = move_toward(grip_load,facing,dt*10.)
	brace = minf(brace,1.-weight)
	var step := Vector2(delta.dot(Vector3.UP.cross(grip.normal)),delta.y)
	_suspended = _ledge*(1.-smoothstep(.0,.28,mantle))
	dangle = _suspended*weight
	if rim and _suspended>.0:
		var across := step.x-Climber.SurfaceGrip.GAP*sin(turn)
		_hang.follow(across if absf(grip.motion.x)>.001 and mantle==.0 else .0,rig.global_basis.inverse()*incoming,dt)
	var direction := grip.motion.normalized() if mantle==.0 else Vector2.ZERO
	if rim:
		direction.y = .0
	var distance := maxf(.0,step.dot(direction))
	var stride := lerpf(STRIDE,.91,absf(direction.x))
	var cadence := lerpf(MAX_CADENCE,3.0,_ledge)
	_stride = maxf(stride,distance/(dt*cadence))
	phase = fposmod(phase+distance/_stride,1.)
	var drive := direction*smoothstep(.0,.92,distance/dt)
	_travel = _travel.lerp(drive,1.-exp(-22.*dt))
	var gait := -cos(TAU*(phase-.085))*_travel.length()
	var lift := -cos(2.*TAU*(phase-.027))*_travel.length()
	var pull := absf(_travel.y)
	var breath := sin(2.91*clock)
	var fold := smoothstep(.03,.50,mantle)*(1.-smoothstep(.60,1.,mantle))
	balance = .071*gait-.066*fold
	shift = Vector3(balance,-.029+.009*breath+.026*lift,
		-.057-.034*pull-.076*fold-.021*lift)
	hip = Vector3(-.095-.44*fold,-.16*gait+.18*fold,-.071*gait-.102*fold)
	lean = -.215-.11*pull-.55*fold-.044*lift
	if not rim:
		var depth := _depth(rig,Vector3(0,1.55,0))
		var face := _depth(rig,Vector3(.11*_travel.x,1.64,0))
		shift.z += .086*smoothstep(-.58,-.39,face)
		var slope := clampf(-depth-.54,-.22,.875)
		var steepen := smoothstep(.02,.24,_slope-slope)
		_slope = lerpf(_slope,slope,1.-exp(-(23.+37.*steepen)*dt))
	var incline := (1.-_ledge)*minf(.57 if climber.solo else .454,_slope)
	shift.y += .059*_ledge*(1.-fold)
	shift.z -= .415*incline+.17*(1.-_ledge)*maxf(.0,_slope-.36)
	if climber.solo:
		shift.z -= (1.-_ledge)*.165*smoothstep(.49,.87,_slope)
	hip.x -= .61*incline
	lean -= (.35+.70*smoothstep(.46,.72,_slope))*incline
	for i in 2:
		var side := float(2*i-1)
		var tuck := .0
		if not rim:
			tuck = maxf(_side(rig,side,.75),_side(rig,side,1.2))
		if tuck>_corner[i]:
			_corner[i] = move_toward(_corner[i],tuck,dt*15.)
		else:
			_corner[i] = lerpf(_corner[i],tuck,1.-exp(-9.*dt))
	shift.x += .24*(_corner.x-_corner.y)
	shift.z += lerpf(.11,-.09,smoothstep(.71,.87,_slope))*sqrt(maxf(_corner.x,_corner.y))
	var stroke := sin(TAU*(phase-.062))*_travel.y*(1.-_ledge)
	roll = .167*stroke
	twist = .30*gait-.35*fold-.10*stroke
	look = Vector3(.27+.24*_travel.y-.53*fold,-.46*_travel.x-.12*gait,.069*gait)
	if _ledge<1.:
		var on_wall := 1.-_ledge
		var rest := 1.-minf(1.,_travel.length())
		balance += .042*rest*on_wall
		var steep := smoothstep(.22,.43,_slope)
		shift += Vector3(.042*rest,.011*stroke,.112-.046*rest+.047*steep)*on_wall
		hip += Vector3(-.069+.062*steep,.12*rest,.083*stroke)*on_wall
		lean -= .066*on_wall
		twist += (.19*rest-.13*stroke)*on_wall
		roll += .1*rest*on_wall
	if _suspended>.0:
		var sway := _hang.sway
		var lateral := .51*sway.x+.032*_hang.load+.016*sin(clock*2.33)
		var sink := -.205+.008*breath+_hang.lift
		balance = lerpf(balance,lateral,_suspended)
		shift = shift.lerp(Vector3(lateral,sink,-.18+.52*sway.y),_suspended)
		hip = hip.lerp(Vector3(-.065-.43*sway.y,-.11*_hang.load,.72*sway.x),_suspended)
		lean = lerpf(lean,-.15-.33*sway.y+.018*breath,_suspended)
		roll = lerpf(roll,.119*_hang.load-.35*sway.x,_suspended)
		twist = lerpf(twist,.23*_hang.load+.29*sway.x,_suspended)
		look.y -= .18*_travel.x*_suspended
	var lip := rig.to_local(grip.lip) if rim else Vector3(0,1.80,-.54)
	var crown := lip
	var press := .0
	if mantle>0.:
		crown = lip+Vector3.UP*(grip.landing.y-grip.lip.y)*smoothstep(.34,.91,mantle)
		var height := lerpf(-.875,.275,smoothstep(.0,.51,mantle))
		height += .644*smoothstep(.47,1.,mantle)
		var load := smoothstep(.0,.27,mantle)
		if climber.solo:
			var rise := grip.pull_height()
			_short_step = 1.-smoothstep(.38,1.1,rise)
			var push := rise*(1.-smoothstep(.17,.97,mantle))
			height = maxf(height,.84-.04*fold-push)
			lean += .26*fold*_short_step
			load = lerpf(load,1.,_short_step)
			press = (1.-smoothstep(.45,.87,rise))*(1.-smoothstep(.44,.65,mantle))
			if grip.braced:
				var reach := maxf(.0,-lip.z-Climber.SurfaceGrip.GAP)
				var transfer := smoothstep(.22,.52,mantle)*smoothstep(1.1,1.65,rise)
				shift.z -= .7*reach*_ledge*(1.-transfer)
		shift.y = lerpf(shift.y,crown.y+height-.953,load)
		if _wood:
			shift += Vector3(0,-.136,-.086)*fold
			lean -= .109*fold
	var underfoot := grip.low_step(actor)
	var step_load := smoothstep(.54,.8,_slope)*(1.-smoothstep(.26,.51,grip.lip.y-actor.position.y)) if underfoot else .0
	_perch = move_toward(_perch,step_load,dt*6.)
	if _perch>.0:
		shift = shift.lerp(Vector3(balance,-.18+.03*lift,-.235),_perch)
		hip.x = lerpf(hip.x,-.24,_perch)
		lean = lerpf(lean,-.54,_perch)
	var roof := .0
	if climber.solo and grip.mode==Mode.WALL:
		var plane := _overhead(rig,.0)
		roof = smoothstep(1.62,1.84,plane.y)*smoothstep(.38,.68,-plane.w)
		shift = shift.lerp(Vector3(balance,.01,-.14),roof)
		hip = hip.lerp(Vector3(-.09,.0,-.071*gait),roof)
		lean = lerpf(lean,-.12,roof)
	var step_height := .715+.175*maxf(.0,_travel.y)
	for i in 2:
		var s := float(2*i-1)
		var reach := _step(.5*i,.625)
		if _suspended>.0:
			var load := 1.-smoothstep(.0,.194,mantle) if _wood else _suspended
			reach = reach.lerp(_hang.hand(i),load)
		var hold := _wrists[i].origin
		_hand(rig,i,s,lip,reach,dt,roof)
		if grip.braced and grip.mode!=Mode.WALL and mantle<.17 and weight==1.:
			var load := (1.-smoothstep(.0,.17,mantle))*exp(-36.*dt)
			hold -= rig.global_basis.inverse()*delta
			_wrists[i].origin = _wrists[i].origin.lerp(hold,load)
		var stride_step := _step(.5*(1-i)-.218,step_height)
		var back := _ankles[i]
		var tilt := _boots[i]
		_foot(rig,i,s,crown,stride_step,breath,dt)
		var floor_contact := grip.mode==Mode.WALL and grip.footing.body!=null
		if floor_contact:
			var point := rig.to_local(grip.footing.point)
			if point.x*s>=.0 and point.y<.32:
				_floor_load[i] = move_toward(_floor_load[i],1.,dt*13.)
				var face := rig.global_basis.inverse()*grip.footing.normal
				var angles := Vector3(atan2(face.z,face.y),-.13*s,-asin(face.x))
				var plant := point+face*.015-Basis.from_euler(angles)*TOE
				_ankles[i] = _ankles[i].lerp(plant,_floor_load[i])
				_boots[i] = _boots[i].lerp(angles,_floor_load[i])
				continue
		_floor_load[i] = .0
		if not underfoot and (press==.0 or not _wood):
			continue
		if underfoot and _brace[i]<1.:
			_plant_foot(rig,i,Vector3.ZERO,1.-_brace[i],stride_step)
		elif not underfoot and i==1:
			_plant_foot(rig,i,rig.to_local(grip.pull_start),press,Vector3.ZERO)
		if mantle<.29 and weight==1.:
			var load := (1.-smoothstep(.0,.29,mantle))*exp((-54. if underfoot else -12.)*dt)
			back -= rig.global_basis.inverse()*delta
			_ankles[i] = _ankles[i].lerp(back,load)
			_boots[i] = _boots[i].lerp(tilt,load)
	if underfoot:
		var spread := maxf(.0,.19-(_ankles[1].x-_ankles[0].x))*.5
		_ankles[0].x -= spread
		_ankles[1].x += spread


func _plant_foot(rig: Node3D, i: int, start: Vector3, press: float, step: Vector3):
	var s := float(2*i-1)
	var x := s*clampf(.18+s*step.x,.09,.4)
	for depth: float in [.21,.30,.39,.48,.57,.66,.75]:
		var narrow := smoothstep(.51,.75,depth)
		var mark := rig.to_global(start+Vector3(x*(1.-narrow),0,-depth))
		_probe.from = mark+Vector3.UP*maxf(.46,depth)
		_probe.to = mark-Vector3.UP*.46
		_probe.collision_mask = 1
		var support := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
		if not _grip.footing.matches(support) or support.normal.y<.38 or support.position.y<mark.y-.024:
			continue
		var n: Vector3 = rig.global_basis.inverse()*support.normal
		var pitch := clampf(atan2(n.z,n.y),-.5,.32)-.43*smoothstep(.22,.51,mantle)
		var angles := Vector3(pitch,-.13*s,-asin(n.x))
		var contact := rig.to_local(support.position)+n*(.012+.34*step.z)
		var ankle := contact-Basis.from_euler(angles)*TOE
		_ankles[i] = _ankles[i].lerp(ankle,press)
		_boots[i] = _boots[i].lerp(angles,press)
		return


func _step(offset: float, length: float) -> Vector3:
	var t := fposmod(phase+offset,1.)
	var span := minf(lerpf(length,.461,absf(_travel.x)),.5*_stride)
	var contact := span/_stride
	var move := maxf(.0,(t-contact)/(1.-contact))
	var along := .5*span-t*_stride
	if move>.0:
		along = span*(smoothstep(.0,1.,move)-.5)-.047*sin(TAU*move)
	var reach := _travel*along
	return Vector3(reach.x,reach.y,.161*sin(PI*move)*_travel.length())


func _depth(rig: Node3D, point: Vector3, hand := false) -> float:
	if _wood:
		var from := _frame*Vector3(point.x,point.y,.08)
		var bark := _wood.intersect_segment(from,from-_frame.basis.z*1.52)
		return (_frame.inverse()*bark.position).z if bark else -INF
	_probe.from = rig.to_global(Vector3(point.x,point.y,.08))
	_probe.to = _probe.from-rig.global_basis.z*1.52
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if hand and _grip and _grip.hold.body and not _grip.hold.matches(hit):
		return -INF
	if hand and hit:
		_wall_normal = rig.global_basis.inverse()*hit.normal
	return rig.to_local(hit.position).z if hit else -INF


func _side(rig: Node3D, side: float, height: float) -> float:
	_probe.from = rig.to_global(Vector3(0,height,shift.z))
	_probe.to = _probe.from+rig.global_basis*Vector3(.70*side,0,-.31)
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if not hit:
		return .0
	return 1.-smoothstep(.44,.69,absf(rig.to_local(hit.position).x))


func _pin(rig: Node3D, i: int, point: Vector3, loaded: bool) -> Vector3:
	var planted := _mark[i].is_finite()
	if loaded and (planted or _travel.length_squared()>.32) and mantle==.0 and weight>.9:
		if not planted:
			_mark[i] = rig.to_global(point)
		var offset := rig.to_local(_mark[i])-point
		if i<2 and _ledge==.0:
			_drift[i] = offset
			return point+offset
		if offset.length_squared()<.04 or (i<2 and _ledge==1.):
			_drift[i] = offset.limit_length(.2)
			return point+_drift[i]
	_mark[i] = Vector3.INF
	_drift[i] = _drift[i].move_toward(Vector3.ZERO,.047)
	return point+_drift[i]


func shoulder(i: int) -> Vector3:
	var s := i*2.-1.
	var wrist := _wrists[i].origin
	var reach := smoothstep(1.47,1.82,wrist.y)*weight
	var across := smoothstep(.285,.51,absf(wrist.x))*smoothstep(.32,.58,_slope)*(1.-_ledge)*weight
	var tuck := smoothstep(.0,.19,.325-s*wrist.x)*absf(_travel.x)*(1.-_ledge)*weight
	var lift := Vector3(.026*s,.052,-.041)*reach+Vector3(.058*s,-.029,-.086)*across
	return lift+Vector3(-.104*s,.0,.093)*tuck


func extend(i: int, shoulder: Vector3, span: float) -> Vector3:
	var offset := _wrists[i].origin-shoulder
	var deep := _suspended*smoothstep(.54,.68,-_wrists[i].origin.z)
	var lift := .076+.04*_suspended+.016*deep
	var stretch := offset-offset.limit_length(span-.032*deep)
	return stretch.limit_length(lift)*weight*(1.-smoothstep(.0,.18,mantle))


func _palm_turn(i: int) -> float:
	return smoothstep(.264,.499,mantle) if _wood and i==1 else .0


func _overhead(rig: Node3D, x: float) -> Vector4:
	_probe.from = rig.to_global(Vector3(x,1.15,-.1))
	_probe.to = rig.to_global(Vector3(x,2.18,-.53))
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if not hit or not hit.collider.has_meta(&"bark") or hit.normal.y>=.0:
		return Vector4.ZERO
	var point := rig.to_local(hit.position+hit.normal*.012)
	return Vector4(point.x,point.y,point.z,hit.normal.y)


func _hand(rig: Node3D, i: int, s: float, lip: Vector3, step: Vector3, dt := .0, roof := .0):
	var rest := 1.-minf(1.,_travel.length())
	var spread := .217+.054*absf(_travel.x)
	var wall := Vector3(spread*s,1.54+(.026+.142*rest)*s+.102*rest*i,0)+step
	wall -= Vector3(.135*s+.55*step.x,.085,0)*_corner[i]
	wall.y -= .78*maxf(.0,_slope-.34)+.50*smoothstep(.29,.6,_slope)*step.y
	if _ledge==.0 and weight==1. and _stride>2.*STRIDE and not is_zero_approx(step.z):
		wall.y = move_toward(_wrists[i].origin.y+.08,wall.y,.12)
	var depth := _depth(rig,wall,true) if _ledge<1. else -INF
	var minimum := .073+.037*_suspended
	if _ledge==.0 and rest>.7 and depth<-.89-maxf(.0,_slope):
		var inside := Vector3(.042*s,wall.y,0)
		var face := _wall_normal
		var alternate := _depth(rig,inside,true)
		if alternate>depth and alternate<-.25:
			depth = alternate
			wall = inside
			minimum = .042
		else:
			_wall_normal = face
	_crease[i] = smoothstep(.32,.68,-s*_wall_normal.x) if _ledge==.0 and is_finite(depth) else .0
	wall.z += clampf(depth,-1.375,-.31) if is_finite(depth) else -.54-_slope
	if _ledge==.0 and weight==1. and is_finite(depth) and _wall_normal.z<.75:
		var previous := _wrists[i].origin.z-.024
		var diff := Vector3.BACK*(move_toward(previous,wall.z,.12)-wall.z)
		var clearance := .054*(1.-smoothstep(.0,.36,_wall_normal.z))
		wall += diff.slide(_wall_normal)+_wall_normal*clearance
	var angle := PI*.5
	if _perch>.0:
		var poised := Vector3(.46*s,.86+.064*s,-.72+.11*s)+.45*step
		wall = wall.lerp(poised,_perch)
		angle = lerpf(angle,.44,_perch)
	if roof>.0:
		var hold := _overhead(rig,.24*s+step.x)
		if hold.w<.0:
			wall = wall.lerp(Vector3(hold.x,hold.y-step.z,hold.z),roof)
			angle = lerpf(angle,acos(hold.w),roof)
	if _ledge>.0:
		var rim := _rim(rig,s,lip,step)
		wall = wall.lerp(Vector3(rim.x,rim.y,rim.z),_ledge)
		angle = lerpf(angle,rim.w,_ledge)
	var passing := _suspended==1. and angle>.0 and _mark[i].is_finite() and step.z<.023
	var loaded := passing or is_zero_approx(step.z) or (_ledge==1. and angle>.0 and step.z<.009)
	var palm := _pin(rig,i,wall,loaded)
	if passing:
		minimum = .03*(1.-smoothstep(.64,.755,-palm.z))
	palm.x = s*clampf(s*palm.x,minimum,.566)
	if weight==1. and mantle<.1 and (_ledge==1. or _perch>.0):
		if _ledge==1.:
			var axis := _wrists[i].basis.y
			var old := atan2(-axis.y,axis.z)
			angle = old if _mark[i].is_finite() and _drift[i]!=Vector3.ZERO else move_toward(old,angle,26.*dt)
		palm = _seat_palm(rig,palm,angle)
	_wrist(i,s,palm,angle)


func _seat_palm(rig: Node3D, palm: Vector3, angle: float) -> Vector3:
	var reach := Vector3(0,sin(angle),-cos(angle))*.08
	var normal := (rig.global_basis.z+Vector3.UP).normalized()
	var from := rig.to_global(palm)
	_probe.from = from+normal*.42
	_probe.to = from-normal*.11
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if not _grip.hold.matches(hit) or hit.shape!=0:
		return palm
	var face: Vector3 = rig.global_basis.inverse()*hit.normal
	var distance := face.dot(rig.to_local(hit.position)-palm)
	var offset := distance+.012-minf(.0,face.dot(reach))
	return palm+face*maxf(.0,offset)


func _rim(rig: Node3D, s: float, lip: Vector3, step: Vector3) -> Vector4:
	var hold := lip+Vector3(.286*s+step.x,.009,-.032)
	var high := hold+Vector3(0,.65,.41)*step.z
	var angle := .0
	if weight>.0 and mantle<.1:
		var point := rig.to_global(hold)
		_probe.from = point+rig.global_basis*Vector3(-.28*s,.67,1.)*.68
		_probe.to = point
		_probe.collision_mask = 1
		var space := rig.get_world_3d().direct_space_state
		var hit := space.intersect_ray(_probe)
		if not hit:
			_probe.from = point
			_probe.to = point-rig.global_basis*Vector3(.42*s,1.,1.)*.48
			hit = space.intersect_ray(_probe)
		if hit and hit.shape==0 and (_grip.hold.matches(hit) if _grip else hit.collider.has_meta(&"bark")):
			var normal: Vector3 = rig.global_basis.inverse()*hit.normal
			var contact: Vector3 = rig.to_local(hit.position)+normal*.014
			high += (contact-hold).limit_length(.4)
			angle = clampf(atan2(normal.z,normal.y),.0,1.98)
	if _wood and mantle<.83:
		var axis := Vector3.UP+rig.global_basis.z
		var mark := _frame*(high+Vector3(0,.031,-.114))
		var surface := _wood.intersect_segment(mark+axis*.185,mark-axis*.185)
		if surface:
			var normal: Vector3 = _frame.basis.inverse()*surface.normal
			var press := smoothstep(.0,.1,mantle)
			high = high.lerp(_frame.inverse()*surface.position+normal*.013,press)
			angle = lerpf(angle,clampf(atan2(normal.z,normal.y),-.25,1.05),press)
	return Vector4(high.x,high.y,high.z,angle)


func _wrist(i: int, s: float, palm: Vector3, angle: float):
	var axis := Basis(Vector3.UP*s,Vector3.BACK,Vector3.RIGHT*s)
	var wrist := Basis(Vector3.RIGHT,angle)*axis
	var turn := _palm_turn(i)
	if turn>.0:
		wrist *= Basis(Vector3.RIGHT,-PI*.5*turn)
	_wrists[i] = Transform3D(wrist,palm-wrist*Vector3(-.024*s,-.08,0))


func arm(i: int, shoulder: Vector3, clavicle: Basis, start: Basis, elbow: Basis,
		palm: Basis, upper: float, fore: float) -> Array[Basis]:
	var wrist := _wrists[i]
	var s := float(2*i-1)
	var release := smoothstep(.23,.49,mantle) if i==0 else smoothstep(.45,.74,mantle)
	if _wood:
		release = smoothstep(.31,.60,mantle) if i==0 else smoothstep(.5,.83,mantle)
	if release>.0:
		var reach := 1.-smoothstep(.53,1.,mantle)
		var lift := lerpf(PI,2.45,_short_step) if _wood else 1.76
		var swing := Vector3(-.19+reach*(lift if i==0 else -.31),.07*s,s*(.31+.37*reach))
		start = start.slerp(Basis.from_euler(swing),weight)
		elbow = elbow.slerp(Basis.from_euler(Vector3(.48+.48*reach,0,-.18*s)),weight)
	var load := grip_load*(1.-release)
	if load==.0:
		return [start,elbow,palm]
	var contact_depth := wrist.origin.z-.08*wrist.basis.y.z
	if _leave>.0:
		var pull := smoothstep(.0,.47,_leave)
		wrist.origin += Vector3(.072*s*pull,.087*sin(PI*minf(1.,_leave*1.78)),.325*pull)
	if _wood and i==0:
		wrist.origin += Vector3(-.046,.30,-.083)*sin(PI*release)
	else:
		wrist.origin.y += .12*sin(PI*release)
	var pole := Vector3(.99*s,-.32,.28).lerp(Vector3(-.22,-.32,1.),_palm_turn(i))
	var target := (wrist.origin-shoulder).limit_length(upper+fore-.003)
	if _ledge<1.:
		var guide := Vector3(.49*s,-.87,.65).lerp(Vector3(.27*s,-.92,.98),smoothstep(-.27,-.08,target.z))
		pole = guide.lerp(pole,_ledge)
	pole.z += 1.85*_suspended*smoothstep(-.51,-.325,contact_depth)
	var deep := _suspended*smoothstep(.46,.717,-contact_depth)*smoothstep(.0,.13,-wrist.basis.y.y)
	pole = pole.lerp(Vector3(.38*s,.5,1.),deep)
	if _wood and i==1:
		pole += Vector3(.0,.42,1.32)*smoothstep(.03,.15,mantle)*(1.-smoothstep(.26,.48,mantle))
	pole = pole.lerp(Vector3(-.20*s,-.94,.96),_corner[i])
	pole = pole.lerp(Vector3(-.08*s,-1.,.36),_crease[i])
	var mid := IK.bend(target,pole,upper,fore)
	var axis := pole.cross(target)
	var arm := IK.along(mid,axis)
	var lower := IK.along(target-mid,axis)
	var upper_pose := start.slerp(clavicle.inverse()*arm,load)
	var elbow_pose := elbow.slerp(arm.inverse()*lower,load)
	if _wood and i==0 and release>.0:
		var sweep := sin(PI*release)
		elbow_pose = elbow_pose.rotated(Vector3.RIGHT,1.1*sweep*_short_step)
		upper_pose = upper_pose.rotated(clavicle.inverse()*Vector3.RIGHT,.31*sweep*(1.-_short_step))
	if _wood and i==1 and release>.0:
		var outward := (clavicle.inverse()*Vector3(1,3,3)).normalized()
		upper_pose = upper_pose.rotated(outward,.932*sin(PI*release))
	return [upper_pose,elbow_pose,palm.slerp(lower.inverse()*wrist.basis,load)]


func on_wall() -> bool:
	return weight==1. and _ledge<1.


func clear_glove(rig: Node3D, i: int, shoulder: Vector3, arm: Basis, fore: Basis,
		hand: Basis, upper: float, lower: float) -> Array[Basis]:
	var s := 2.*i-1.
	var offset := -arm.y*upper-fore.y*lower
	var wrist := shoulder+offset
	var planted := _ledge==.0 and weight==1. and wrist.distance_squared_to(_wrists[i].origin)<.000625
	if planted and _crease[i]==.0:
		return []
	var palm := hand*Vector3(-.024*s,-.08,0)
	var target := rig.to_global(wrist+palm)
	var normal: Vector3 = rig.global_basis.z if weight==1. else rig.actor.grip.normal
	if _ledge>.0:
		normal = (normal+Vector3.UP*_ledge).normalized()
	_probe.from = target+normal*.51
	_probe.to = target-normal*.15
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if not hit or not hit.collider.has_meta(&"bark") or (hit.shape!=0 and _ledge>.0):
		return []
	var face: Vector3 = rig.global_basis.inverse()*hit.normal
	var surface := rig.to_local(hit.position)
	var edge := face.dot(palm)
	if not planted:
		edge = minf(-.032,minf(edge-.018,face.dot(palm-.083*hand.y)-.008))
	var amount := maxf(.0,face.dot(surface-wrist)-edge)
	var elbow := smoothstep(-.085,.035,face.dot(surface-shoulder+arm.y*upper))*_crease[i]
	if amount==.0 and elbow==.0:
		return []
	offset += face*amount
	var pole := -arm.y+Vector3(.18*s,-.29,.15)*smoothstep(.0,.13,amount)+face*.52*elbow
	var bend := IK.bend(offset,pole,upper,lower)
	arm = Basis(Quaternion(-arm.y,bend.normalized()))*arm
	fore = Basis(Quaternion(-fore.y,(offset-bend).normalized()))*fore
	return [arm,fore,fore.inverse()*hand]


func _foot(rig: Node3D, i: int, s: float, lip: Vector3, step: Vector3, breath: float, dt: float):
	var rest := 1.-minf(1.,_travel.length())
	var wall := Vector3((.156+.063*absf(_travel.x))*s,.514-(.015+.195*rest)*s,.0)
	var toe := wall.lerp(Vector3(.283*s,.56-.012*s,.0),_ledge)+step
	toe -= Vector3(.121*s,.16,0)*_corner[i]
	var depth := _depth(rig,toe) if mantle<.55 else -INF
	var reach := -.73-.236*smoothstep(.28,.59,_slope)
	var planted := is_finite(depth) and depth>reach and depth<-.27 and _suspended<.5
	_brace[i] = move_toward(_brace[i],float(planted),dt*8.)
	if planted and i==1:
		_brace[i] = maxf(_brace[i],brace)
	toe.z += .029+(clampf(depth,reach,-.27) if is_finite(depth) else -.54)
	var was_pinned := _mark[i+2].is_finite()
	toe = _pin(rig,i+2,toe,planted and is_zero_approx(step.z))
	var boot := Vector3(lerpf(.67,.84,_ledge),-.12*s,.055*s)
	var loose := Vector3(.191*s,.261-.069*s+.024*breath,.056*s)+step*.53
	var pitch := -.65
	if _suspended>.0:
		var label: String = rig.LABEL[i]
		var joint: Vector3 = rig._rest[rig._bones.Hip]+shift+Basis.from_euler(hip)*rig._rest[rig._bones["Thigh"+label]]
		var length: float = -rig._rest[rig._bones["Knee"+label]].y-rig._rest[rig._bones["Boot"+label]].y
		var free := joint+_hang.foot(s,breath,length)
		var near := _depth(rig,free)
		if is_finite(near):
			free.z = maxf(free.z,near+.176)
		loose = loose.lerp(free,_suspended)
		pitch = lerpf(pitch,_hang.pitch(s),_suspended)
	var ankle := loose.lerp(toe-Basis.from_euler(boot)*TOE,_brace[i])
	if _ledge==.0 and _brace[i]==1. and was_pinned and not _mark[i+2].is_finite():
		ankle = _ankles[i].move_toward(ankle,12.*dt)
	boot = Vector3(pitch,-.16*s,.12*s).lerp(boot,_brace[i])
	var lift := smoothstep(.08+.13*i,.36+.19*i,mantle)
	if _wood and i==1:
		lift = smoothstep(.12,.52,mantle)
	var place := smoothstep(.326+.264*i,.621+.19*i,mantle)
	var tuck := Vector3(-.12,.292,-.106)
	if i==1:
		tuck = Vector3(.29,-.25+.475*smoothstep(.50,.69,mantle),.10)
	tuck.y = minf(tuck.y,(.65 if i==0 else .82)+shift.y)
	var step_up := Vector3(-.14 if i==0 else .202,lip.y+.114,lip.z-.19)
	var stand := smoothstep(.625 if _wood else .68,.99,mantle)
	if stand>.0:
		var landing := rig.to_local(_grip.landing)
		step_up.x += landing.x*stand
		step_up.z = lerpf(step_up.z,landing.z-.066+.136*s,stand)
		step_up.y = lerpf(step_up.y,landing.y+.107,stand)
	step_up.y += .085*sin(PI*place)+.09*i*sin(PI*stand)
	var sole := Vector3(0,-.13*s,0)
	if place>.0:
		var floor_mesh := _grip.footing.bark()
		var normal := rig.global_basis.inverse()*_grip.footing.normal
		var support := rig.to_local(_grip.footing.point)
		if floor_mesh:
			var origin := _grip.footing.body.global_position
			var mark := rig.to_global(step_up+Vector3.FORWARD*.12)-origin
			var surface := floor_mesh.intersect_segment(mark+Vector3.UP*.28,mark-Vector3.UP*.72)
			if surface and surface.normal.y>.38 and absf(_grip.footing.normal.dot(
					surface.position+origin-_grip.footing.point))<.25:
				normal = rig.global_basis.inverse()*surface.normal
				support = rig.to_local(surface.position+origin)
		if normal.y>.38 and (floor_mesh or stand>.0):
			sole.x = clampf(atan2(normal.z,normal.y),-.8,.8)
			sole.z = clampf(-asin(normal.x),-.45,.45)
			var toe_at := Basis.from_euler(sole)*TOE
			var correction := normal.dot(support-step_up-toe_at)/normal.y+.015
			step_up.y += clampf(correction,-.28,.28)*(1. if floor_mesh else stand)
	_ankles[i] = ankle.lerp(tuck,lift).lerp(step_up,place)
	var angles := boot.lerp(Vector3(-.34-.54*i,-.16*s,.0),lift).lerp(sole,place)
	_boots[i] = _boots[i].move_toward(angles,dt*27.) if _wood and place>.0 else angles


func _support(i: int) -> float:
	if i==_push:
		return smoothstep(.08,.86,weight)
	var support := maxf(weight,smoothstep(.0,.95,dangle))
	if i==1:
		support += brace*_brace[i]
	return minf(1.,support+_replant)


func foot(i: int, ankle: Vector3) -> Vector3:
	return ankle.lerp(_ankles[i],_support(i))


func boot(i: int, angles: Vector3) -> Vector3:
	return angles.lerp(_boots[i],_support(i))


func knee(i: int, s: float, pole: Vector3) -> Vector3:
	var spread := lerpf(.34,.93,_brace[i])*(1.-smoothstep(.23,.51,mantle))
	var bend := Vector3(s*spread,.55,-1.+spread)
	var swing := smoothstep(.05,.24,_ankles[i].z+.37)
	var guide := Vector3(s*(.19+.21*swing),.37,-1.)
	bend = guide.lerp(bend,_ledge)
	bend = bend.lerp(Vector3(.12*s,.27,-1.),_suspended*(1.-_brace[i]))
	var up := Vector3(s*.53,.31,-.85)
	if i==0:
		up = Vector3(-.98,.09,-.39).lerp(up,smoothstep(.42,.71,mantle))
	bend = bend.lerp(up,smoothstep(.18,.37,mantle))
	return pole.lerp(bend,weight)
