extends RefCounted
## Alternate the supporting hand and opposite foot as the body traverses bark.
## Keep targets in rig space through the final blend back to flight or a cast.

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const Mode := Climber.SurfaceGrip.Mode
const IK := preload("res://scripts/explorer_ik.gd")
const STRIDE := 1.42
const MAX_CADENCE := 2.55
const TOE := Vector3(0,-.079,-.212)

var weight := .0
var grip_load := .0
var shift := Vector3.ZERO
var balance := .0
var hip := Vector3.ZERO
var lean := .0
var twist := .0
var roll := .0
var look := Vector3.ZERO
var mantle := .0
var _ledge := .0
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
var _wood: TriangleMesh
var _bark_lip := Vector3.ZERO
var _frame := Transform3D.IDENTITY
var _wall_normal := Vector3.ZERO
var _probe := PhysicsRayQueryParameters3D.new()
var _contact := KinematicCollision3D.new()


func reset():
	_wood = null
	weight = .0
	grip_load = .0
	_ledge = .0
	mantle = .0
	_travel = Vector2.ZERO
	_slope = .0
	_corner = Vector2.ZERO
	_mark.fill(Vector3.INF)
	_drift.fill(Vector3.ZERO)
	phase = .0
	_stride = STRIDE
	_brace.fill(.0)


# Reach for a low lip before the capsule hits it. The hips and feet
# keep falling until the catch, then swing in under the planted palms.
func _anticipate(actor: Actor, rig: Node3D) -> bool:
	if actor.velocity.dot(rig.global_basis.z)>-2.:
		return false
	if not actor.test_move(actor.global_transform,actor.velocity*.11,_contact):
		return false
	var face := _contact.get_normal()
	if face.dot(rig.global_basis.z)<.76 or absf(face.y)>.5:
		return false
	_probe.from = _contact.get_position()-face*.12
	_probe.from.y = actor.global_position.y+1.98
	_probe.to = _probe.from-Vector3.UP*1.83
	_probe.collision_mask = 1
	var rim := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if not rim or rim.normal.y<.54 or not rim.collider.has_meta(&"bark"):
		return false
	if grip_load==.0:
		reset()
	_ledge = 1.
	var lip := rig.to_local(rim.position+face*.12)
	# Sweep over the edge, then press down as it comes within reach.
	var over := Vector3(0,maxf(lip.y+.07,1.13),maxf(lip.z,-.63))
	for i in 2:
		_hand(rig,i,2.*i-1.,over,Vector3.ZERO)
	return true


func follow(actor: Actor, rig: Node3D, yaw: float, delta: Vector3, clock: float, dt: float):
	if not actor is Climber or actor.grip.mode==Mode.FREE or actor.dead:
		weight = move_toward(weight,.0,dt*(11. if actor.hooked else 7.))
		if actor.hooked or actor.grounded or actor.velocity.y>.0 or actor.dash_cooldown>Actor.DASH_PERIOD-.45:
			grip_load = weight
		else:
			var ready := actor is Climber and not actor.dead and weight==.0 and _anticipate(actor,rig)
			grip_load = move_toward(grip_load,.86 if ready else weight,dt*9.)
		return
	var grip := (actor as Climber).grip
	# Turn the shoulders straight toward the contact even on a glancing approach.
	var gap := angle_difference(yaw,atan2(grip.normal.x,grip.normal.z))
	rig.rotation.y = angle_difference(actor.rotation.y,yaw+clampf(gap,-15.*dt,15.*dt))
	var rim := grip.mode!=Mode.WALL
	if weight==.0:
		if grip_load==.0 or not rim:
			reset()
		_ledge = float(rim)
	if grip.mode!=Mode.MANTLE or grip.progress==.0:
		_wood = null
	elif mantle==.0:
		_find_bough(rig,grip)
	mantle = grip.progress if grip.mode==Mode.MANTLE else .0
	_ledge = move_toward(_ledge,float(rim),dt*7.)
	# Face the surface before placing both hands to avoid reaching behind the head.
	var facing := smoothstep(-.18,.84,rig.global_basis.z.dot(grip.normal))
	weight = move_toward(weight,facing,dt*8.)
	grip_load = move_toward(grip_load,facing,dt*10.) if rim else weight
	var step := Vector2(delta.dot(Vector3.UP.cross(grip.normal)),delta.y)
	var direction := grip.motion.normalized() if mantle==.0 else Vector2.ZERO
	if rim:
		direction.y = .0
	var distance := maxf(.0,step.dot(direction))
	# At sprint speed use a shorter contact to keep the same reach
	# and cadence while each loaded hand moves with the bark.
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
	# Fold over the leading knee as the capsule clears the rim, then stand up.
	var fold := smoothstep(.03,.50,mantle)*(1.-smoothstep(.60,1.,mantle))
	# Keep the tail on the rhythm of the climb as the hips avoid a side branch.
	balance = .071*gait-.066*fold
	shift = Vector3(balance,-.029+.009*breath+.026*lift,
		-.057-.034*pull-.076*fold-.021*lift)
	hip = Vector3(-.095-.44*fold,-.16*gait+.18*fold,-.071*gait-.102*fold)
	lean = -.215-.11*pull-.55*fold-.044*lift
	# On leaning trunks the toes touch before the chest. Settle the
	# shoulders into reach so a high hand doesn't skate above the bark.
	if not rim:
		var depth := _depth(rig,Vector3(0,1.55,0))
		# Pull back sooner when the trunk straightens in front of the muzzle.
		var face := _depth(rig,Vector3(.11*_travel.x,1.64,0))
		shift.z += .086*smoothstep(-.58,-.39,face)
		var slope := clampf(-depth-.54,-.22,.875)
		var steepen := smoothstep(.02,.24,_slope-slope)
		_slope = lerpf(_slope,slope,1.-exp(-(23.+37.*steepen)*dt))
	var incline := (1.-_ledge)*minf(.454,_slope)
	shift.y += .059*_ledge*(1.-fold)
	shift.z -= .415*incline+.17*(1.-_ledge)*maxf(.0,_slope-.36)
	hip.x -= .61*incline
	# Leave space for the muzzle on the straight climb. Fold farther
	# forward only when the face recedes above the supporting boot.
	lean -= (.35+.70*smoothstep(.46,.72,_slope))*incline
	# A second face beside the climber can pinch an elbow or a raised knee.
	# Step away from it quickly and settle back as the bough passes.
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
	# Stay within reach of the trunk even when it recedes behind a limb.
	shift.z += lerpf(.11,-.09,smoothstep(.71,.87,_slope))*sqrt(maxf(_corner.x,_corner.y))
	# As a palm passes below the shoulder, reach up on the other
	# side. Follow the actual distance on the bark so a stop holds.
	var stroke := sin(TAU*(phase-.062))*_travel.y*(1.-_ledge)
	roll = .167*stroke
	twist = .30*gait-.35*fold-.10*stroke
	look = Vector3(.27+.24*_travel.y-.53*fold,-.46*_travel.x-.12*gait,.069*gait)
	var lip := rig.to_local(grip.lip) if rim else Vector3(0,1.80,-.54)
	var crown := lip
	if mantle>0.:
		if _wood:
			_frame = Transform3D(rig.global_basis,_bark_lip-rig.global_basis*lip)
		# Branches curve up from the handhold. Transfer the weight toward
		# the crown as the grip gives way to the planted boot.
		crown = lip+Vector3.UP*(grip.top.y-grip.lip.y)*smoothstep(.34,.91,mantle)
		# The upright collider rises before it can cross the lip. Tuck the
		# hips below its centre so a palm stays loaded until the first step.
		var height := lerpf(-.875,.275,smoothstep(.0,.51,mantle))
		height += .644*smoothstep(.47,1.,mantle)
		var load := smoothstep(.0,.27,mantle)
		shift.y = lerpf(shift.y,crown.y+height-.953,load)
		if _wood:
			shift += Vector3(0,-.136,-.086)*fold
			lean -= .109*fold
	for i in 2:
		var s := float(2*i-1)
		_hand(rig,i,s,lip,_step(.5*i,.625))
		# Drive off the opposite boot after each glove takes the load.
		_foot(rig,i,s,crown,_step(.5*(1-i)-.218,.715),breath,dt)


# A straight loaded stroke, then a curved return with room for the elbow or knee.
func _step(offset: float, length: float) -> Vector3:
	var t := fposmod(phase+offset,1.)
	var span := minf(lerpf(length,.461,absf(_travel.x)),.5*_stride)
	var contact := span/_stride
	var move := maxf(.0,(t-contact)/(1.-contact))
	var along := .5*span-t*_stride
	if move>.0:
		along = span*(smoothstep(.0,1.,move)-.5)-.047*sin(TAU*move)
	var reach := _travel*along
	if _ledge==1.:
		# One glove stays down as the other lifts along a shallow arc.
		move = clampf((t-.47)/.50,.0,1.)
	return Vector3(reach.x,reach.y,.161*sin(PI*move)*_travel.length())


# Only shape zero is living bark. The porch shares its collider.
# Use the lip as a fixed origin for both palms and the uphill step.
func _find_bough(rig: Node3D, grip: Climber.SurfaceGrip):
	_probe.from = grip.top+Vector3.UP*.25
	_probe.to = grip.top-Vector3.UP*.25
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	if hit and hit.shape==0 and hit.collider.has_meta(&"bark"):
		_wood = hit.collider.get_meta(&"bark")
		_bark_lip = grip.lip-hit.collider.global_position


func _depth(rig: Node3D, point: Vector3, hand := false) -> float:
	if _wood:
		var from := _frame*Vector3(point.x,point.y,.08)
		var bark := _wood.intersect_segment(from,from-_frame.basis.z*1.52)
		return (_frame.inverse()*bark.position).z if bark else -INF
	_probe.from = rig.to_global(Vector3(point.x,point.y,.08))
	_probe.to = _probe.from-rig.global_basis.z*1.52
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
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


# The trunk turns under a planted glove. Keep the contact in world space,
# easing out the remaining correction at lift-off or on a change of course.
func _pin(rig: Node3D, i: int, point: Vector3, loaded: bool) -> Vector3:
	if loaded and _travel.length_squared()>.32 and mantle==.0 and weight>.9:
		if not _mark[i].is_finite():
			_mark[i] = rig.to_global(point)
		var offset := rig.to_local(_mark[i])-point
		if offset.length_squared()<.04:
			_drift[i] = offset
			return point+offset
	_mark[i] = Vector3.INF
	_drift[i] = _drift[i].move_toward(Vector3.ZERO,.047)
	return point+_drift[i]


func shoulder(i: int) -> Vector3:
	var s := i*2.-1.
	var wrist := _wrists[i].origin
	var reach := smoothstep(1.47,1.82,wrist.y)*weight
	var across := smoothstep(.285,.51,absf(wrist.x))*smoothstep(.32,.58,_slope)*(1.-_ledge)*weight
	# Roll the shoulder back over the loaded glove on a lateral reach.
	var tuck := smoothstep(.0,.19,.325-s*wrist.x)*absf(_travel.x)*(1.-_ledge)*weight
	var lift := Vector3(.026*s,.052,-.041)*reach+Vector3(.058*s,-.029,-.086)*across
	return lift+Vector3(-.104*s,.0,.093)*tuck


# As the shoulder passes over the trailing hand, tuck the elbow back
# and pivot the fingers outward around the loaded palm on the slope.
func _palm_turn(i: int) -> float:
	return smoothstep(.135,.45,mantle) if _wood and i==1 else .0


func _hand(rig: Node3D, i: int, s: float, lip: Vector3, step: Vector3):
	var wall := Vector3(.271*s,1.525+.038*s,0)+step
	wall -= Vector3(.135*s+.55*step.x,.085,0)*_corner[i]
	# At the root of a bough the trunk can slope away by more than
	# an arm's length. Take the next hold lower on the same face.
	wall.y -= .78*maxf(.0,_slope-.34)+.50*smoothstep(.29,.6,_slope)*step.y
	# A long stride can carry the free glove across two faces at the fork.
	# Ease its lift before casting, leaving planted palms on their marks.
	if _ledge==.0 and weight==1. and _stride>2.*STRIDE and not is_zero_approx(step.z):
		wall.y = move_toward(_wrists[i].origin.y+.08,wall.y,.12)
	var depth := _depth(rig,wall,true) if _ledge<1. else -INF
	wall.z += clampf(depth,-1.375,-.31) if is_finite(depth) else -.54-_slope
	# A grazing ray can skip from a branch to the trunk behind it.
	# Slide the new hold along the face and leave room for the fingers.
	if _ledge==.0 and weight==1. and is_finite(depth) and _wall_normal.z<.75:
		var previous := _wrists[i].origin.z-.024
		var diff := Vector3.BACK*(move_toward(previous,wall.z,.12)-wall.z)
		var clearance := .054*(1.-smoothstep(.0,.36,_wall_normal.z))
		wall += diff.slide(_wall_normal)+_wall_normal*clearance
	var high := lip+Vector3(.286*s+step.x,.009+.65*step.z,-.032+step.z*.41)
	var angle := (1.-_ledge)*PI*.5
	if _wood and mantle<.83:
		# Cast across the rounded edge and curl the fingers up its slope.
		var axis := Vector3.UP+rig.global_basis.z
		var mark := _frame*(high+Vector3(0,.031,-.114))
		var surface := _wood.intersect_segment(mark+axis*.185,mark-axis*.185)
		if surface:
			var normal: Vector3 = _frame.basis.inverse()*surface.normal
			var press := smoothstep(.0,.1,mantle)
			high = high.lerp(_frame.inverse()*surface.position+normal*.013,press)
			angle = lerpf(angle,clampf(atan2(normal.z,normal.y),-.25,1.05),press)
	var palm := _pin(rig,i,wall.lerp(high,_ledge),is_zero_approx(step.z))
	palm.x = s*clampf(s*palm.x,.073,.566)
	# Rotate from the vertical face of the bark to the top of the ledge.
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
	# Open the lead arm before its knee crests the rim, then push off the trailing palm.
	var release := smoothstep(.23,.49,mantle) if i==0 else smoothstep(.45,.74,mantle)
	if _wood:
		release = smoothstep(.31,.60,mantle) if i==0 else smoothstep(.5,.83,mantle)
	if release>.0:
		var reach := 1.-smoothstep(.53,1.,mantle)
		var lift := PI if _wood else 1.57
		var swing := Vector3(-.19+reach*(lift if i==0 else -.31),.07*s,s*(.31+.37*reach))
		start = start.slerp(Basis.from_euler(swing),weight)
		elbow = elbow.slerp(Basis.from_euler(Vector3(.48+.48*reach,0,-.18*s)),weight)
	var load := grip_load*(1.-release)
	if load==.0:
		return [start,elbow,palm]
	if _wood and i==0:
		wrist.origin += Vector3(-.046,.30,-.083)*sin(PI*release)
	else:
		wrist.origin.y += .12*sin(PI*release)
	# The pole and hand define one hinge plane. A fixed shoulder axis
	# would roll over when the elbows spread at the top of a pull-up.
	var pole := Vector3(.99*s,-.32,.28).lerp(Vector3(-.22,-.32,1.),_palm_turn(i))
	var target := (wrist.origin-shoulder).limit_length(upper+fore-.003)
	# Fold the elbow down as the wrist draws level with the shoulder.
	if _ledge==.0:
		pole = pole.lerp(Vector3(.29*s,-.83,.96),smoothstep(-.27,-.08,target.z))
	pole = pole.lerp(Vector3(-.20*s,-.94,.96),_corner[i])
	var mid := IK.bend(target,pole,upper,fore)
	var axis := pole.cross(target)
	var arm := IK.along(mid,axis)
	var lower := IK.along(target-mid,axis)
	var upper_pose := start.slerp(clavicle.inverse()*arm,load)
	if _wood and i==1 and release>.0:
		# Sweep the glove around the rising shin as the loaded palm lifts off.
		var outward := (clavicle.inverse()*Vector3(1,3,3)).normalized()
		upper_pose = upper_pose.rotated(outward,.81*sin(PI*release))
	return [upper_pose,elbow.slerp(arm.inverse()*lower,load),
			palm.slerp(lower.inverse()*wrist.basis,load)]


func _foot(rig: Node3D, i: int, s: float, lip: Vector3, step: Vector3, breath: float, dt: float):
	var toe := Vector3(.283*s,.56-.012*s,.0)+step
	toe -= Vector3(.121*s,.16,0)*_corner[i]
	var depth := _depth(rig,toe) if mantle<.55 else -INF
	# Keep the last reachable depth while the boot unloads off a steep face.
	var reach := -.73-.236*smoothstep(.28,.59,_slope)
	var planted := is_finite(depth) and depth>reach and depth<-.27
	_brace[i] = move_toward(_brace[i],float(planted),dt*8.)
	toe.z += .029+(clampf(depth,reach,-.27) if is_finite(depth) else -.54)
	var was_pinned := _mark[i+2].is_finite()
	toe = _pin(rig,i+2,toe,planted and is_zero_approx(step.z))
	var boot := Vector3(.84,-.12*s,.055*s)
	var loose := Vector3(.191*s,.261-.069*s+.024*breath,.056*s)+step*.53
	var ankle := loose.lerp(toe-Basis.from_euler(boot)*TOE,_brace[i])
	# A sudden stop can shorten the stride enough to break a plant.
	# Limit the drop on release without moving a planted toe.
	if _ledge==.0 and _brace[i]==1. and was_pinned and not _mark[i+2].is_finite():
		ankle = _ankles[i].move_toward(ankle,12.*dt)
	boot = Vector3(-.65,-.16*s,.12*s).lerp(boot,_brace[i])
	# The lead foot clears the deck while the trailing knee is still below it.
	var lift := smoothstep(.08+.13*i,.36+.19*i,mantle)
	if _wood and i==1:
		lift = smoothstep(.12,.52,mantle)
	var place := smoothstep(.326+.264*i,.621+.19*i,mantle)
	var tuck := Vector3(-.12,.292,-.106)
	if i==1:
		tuck = Vector3(.29,-.25+.475*smoothstep(.50,.69,mantle),.10)
	# Keep the ankle below the hip, including deep crouches on round branches.
	tuck.y = minf(tuck.y,(.65 if i==0 else .82)+shift.y)
	var step_up := Vector3(-.14 if i==0 else .202,lip.y+.114,lip.z-.19)
	var stand := smoothstep(.625 if _wood else .68,.99,mantle)
	step_up.z = lerpf(step_up.z,-.066+.136*s,stand)
	step_up.y += .085*sin(PI*place)+.09*i*sin(PI*stand)
	var sole := Vector3(0,-.13*s,0)
	if _wood and place>.0:
		# Fit the sole to the tangent under the ball of the foot, then
		# lift the ankle until the uphill toe clears the same plane.
		var mark := _frame*(step_up+Vector3.FORWARD*.12)
		var surface := _wood.intersect_segment(mark+Vector3.UP*.28,mark-Vector3.UP*.72)
		if surface and surface.normal.y>.38:
			var normal: Vector3 = _frame.basis.inverse()*surface.normal
			sole.x = clampf(atan2(normal.z,normal.y),-.8,.8)
			sole.z = clampf(-asin(normal.x),-.45,.45)
			var toe_at := Basis.from_euler(sole)*TOE
			var support: Vector3 = _frame.inverse()*surface.position
			step_up.y += normal.dot(support-step_up-toe_at)/normal.y+.015
	_ankles[i] = ankle.lerp(tuck,lift).lerp(step_up,place)
	var pitch := boot.lerp(Vector3(-.34-.54*i,-.16*s,.0),lift).lerp(sole,place)
	_boots[i] = _boots[i].move_toward(pitch,dt*27.) if _wood and place>.0 else pitch


func foot(i: int, ankle: Vector3) -> Vector3:
	return ankle.lerp(_ankles[i],weight)


func boot(i: int, angles: Vector3) -> Vector3:
	return angles.lerp(_boots[i],weight)


func knee(i: int, s: float, pole: Vector3) -> Vector3:
	var spread := lerpf(.34,.93,_brace[i])*(1.-smoothstep(.23,.51,mantle))
	var bend := Vector3(s*spread,.55,-1.+spread)
	var up := Vector3(s*.53,.31,-.85)
	if i==0:
		# Open the leading knee to the side as the boot passes under the hip.
		up = Vector3(-.98,.09,-.39).lerp(up,smoothstep(.42,.71,mantle))
	bend = bend.lerp(up,smoothstep(.18,.37,mantle))
	return pole.lerp(bend,weight)
