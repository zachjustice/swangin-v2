extends RefCounted
## Alternate the supporting hand and opposite foot as the body traverses bark.
## Keep targets in rig space through the final blend back to flight or a cast.

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const Mode := Climber.SurfaceGrip.Mode
const IK := preload("res://scripts/explorer_ik.gd")
const STRIDE := .66
const MAX_CADENCE := 3.5
const TOE := Vector3(0,-.079,-.212)

var weight := .0
var shift := Vector3.ZERO
var hip := Vector3.ZERO
var lean := .0
var twist := .0
var look := Vector3.ZERO
var mantle := .0
var _ledge := .0
var _phase := .0
var _travel := Vector2.ZERO
var _wrists: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _ankles: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _boots: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _brace: Array[float] = [.0,.0]
var _probe := PhysicsRayQueryParameters3D.new()


func reset():
	weight = .0
	_ledge = .0
	mantle = .0
	_travel = Vector2.ZERO
	_phase = .0
	_brace.fill(.0)


func follow(actor: Actor, rig: Node3D, yaw: float, delta: Vector3, clock: float, dt: float):
	if not actor is Climber or actor.grip.mode==Mode.FREE or actor.dead:
		weight = move_toward(weight,.0,dt*(11. if actor.hooked else 7.))
		return
	var grip := (actor as Climber).grip
	# Turn the shoulders straight toward the contact even on a glancing approach.
	var gap := angle_difference(yaw,atan2(grip.normal.x,grip.normal.z))
	rig.rotation.y = angle_difference(actor.rotation.y,yaw+clampf(gap,-15.*dt,15.*dt))
	var rim := grip.mode!=Mode.WALL
	if weight==.0:
		reset()
		_ledge = float(rim)
	mantle = grip.progress if grip.mode==Mode.MANTLE else .0
	_ledge = move_toward(_ledge,float(rim),dt*7.)
	# Face the surface before placing both hands to avoid reaching behind the head.
	var facing := smoothstep(-.18,.84,rig.global_basis.z.dot(grip.normal))
	weight = move_toward(weight,facing,dt*8.)
	var step := Vector2(delta.dot(Vector3.UP.cross(grip.normal)),delta.y)
	var direction := grip.motion.normalized() if mantle==.0 else Vector2.ZERO
	# Keep each hand transfer legible when climbing at several times normal speed.
	var distance := clampf(step.dot(direction),.0,dt*STRIDE*MAX_CADENCE)
	_phase = fposmod(_phase+distance/STRIDE,1.)
	_travel = _travel.lerp(direction*smoothstep(.0,.46,distance/dt),1.-exp(-20.*dt))
	var gait := sin(TAU*_phase)*_travel.length()
	var breath := sin(2.91*clock)
	# Fold over the leading knee as the capsule clears the rim, then stand up.
	var fold := smoothstep(.03,.53,mantle)*(1.-smoothstep(.58,.98,mantle))
	shift = Vector3(.038*gait,-.018+.009*breath-.30*fold,-.041-.087*fold)
	hip = Vector3(-.095-.44*fold,-.13*gait,.042*gait)
	lean = -.22-.52*fold
	twist = .22*gait
	look = Vector3(.28+.24*_travel.y-.53*fold,-.46*_travel.x,.041*gait)
	var lip := rig.to_local(grip.lip) if rim else Vector3(0,1.80,-.54)
	if mantle>0.:
		# Bone targets update in physics, but the capsule is drawn between ticks.
		if rig.is_physics_interpolated_and_enabled():
			lip += rig.global_basis.inverse()*delta*(1.-Engine.get_physics_interpolation_fraction())
		# Branches curve up from the handhold. Transfer the weight toward
		# the crown as the grip gives way to the planted boot.
		lip.y += (grip.top.y-grip.lip.y)*smoothstep(.34,.91,mantle)
		# The upright collider rises before it can cross the lip. Tuck the
		# hips below its centre so a palm stays loaded until the first step.
		var load := smoothstep(.28,.44,mantle)*(1.-smoothstep(.54,.76,mantle))
		var shoulder := .953+.17*cos(hip.x)+.192*cos(hip.x+.58*lean)+.15*cos(hip.x+lean)
		shift.y = lerpf(shift.y,minf(shift.y,lip.y+.574-shoulder),load)
	for i in 2:
		var s := float(2*i-1)
		_hand(rig,i,s,lip,_step(.5*i))
		_foot(rig,i,s,lip,_step(.5*(1-i)),breath,dt)


# For the first half of a stride the contact stays planted. Lift the limb
# away from the wall and ease it into the next hold during the second half.
func _step(offset: float) -> Vector3:
	var t := fposmod(_phase+offset,1.)
	var move := smoothstep(.5,1.,t)
	var reach := _travel*((.25-t+move)*STRIDE)
	return Vector3(reach.x,reach.y,.105*sin(PI*move)*_travel.length())


func _depth(rig: Node3D, point: Vector3) -> float:
	_probe.from = rig.to_global(Vector3(point.x,point.y,.08))
	_probe.to = _probe.from-rig.global_basis.z*1.11
	_probe.collision_mask = 1
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(_probe)
	return rig.to_local(hit.position).z if hit else -INF


func _hand(rig: Node3D, i: int, s: float, lip: Vector3, step: Vector3):
	var wall := Vector3(.273*s,1.602+.073*s,0)+step
	var depth := _depth(rig,wall) if _ledge<1. else -INF
	wall.z += clampf(depth,-.71,-.31) if is_finite(depth) else -.54
	var high := lip+Vector3(.269*s+step.x,.009+step.z,-.032+step.z*.41)
	var palm := wall.lerp(high,_ledge)
	# Rotate from the vertical face of the bark to the top of the ledge.
	var axis := Basis(Vector3.UP*s,Vector3.BACK,Vector3.RIGHT*s)
	var wrist := Basis(Vector3.RIGHT,(1.-_ledge)*PI*.5)*axis
	_wrists[i] = Transform3D(wrist,palm-wrist*Vector3(-.024*s,-.08,0))


func arm(i: int, shoulder: Vector3, clavicle: Basis, start: Basis, elbow: Basis,
		palm: Basis, upper: float, fore: float) -> Array[Basis]:
	var wrist := _wrists[i]
	var s := float(2*i-1)
	# Open the lead arm before its knee crests the rim, then push off the trailing palm.
	var release := smoothstep(.26,.41,mantle) if i==0 else smoothstep(.54,.72,mantle)
	var load := weight*(1.-release)
	if load==.0:
		return [start,elbow,palm]
	wrist.origin.y += .22*sin(PI*release)
	var bones := IK.reach(clavicle*start,elbow,wrist.origin-shoulder,s,load,upper,fore,load)
	return [clavicle.inverse()*bones[0],bones[0].inverse()*bones[1],
			palm.slerp(bones[1].inverse()*wrist.basis,load)]


func _foot(rig: Node3D, i: int, s: float, lip: Vector3, step: Vector3, breath: float, dt: float):
	var toe := Vector3(.283*s,.531-.111*s,.0)+step
	var depth := _depth(rig,toe)
	var planted := is_finite(depth) and depth>-.73 and depth<-.27
	_brace[i] = move_toward(_brace[i],float(planted),dt*8.)
	toe.z += .029+(depth if planted else -.54)
	var boot := Vector3(.84,-.12*s,.055*s)
	var loose := Vector3(.191*s,.261-.069*s+.024*breath,.056*s)+step*.53
	var ankle := loose.lerp(toe-Basis.from_euler(boot)*TOE,_brace[i])
	boot = Vector3(-.65,-.16*s,.12*s).lerp(boot,_brace[i])
	# The lead foot clears the deck while the trailing knee is still below it.
	var lift := smoothstep(.08+.13*i,.36+.19*i,mantle)
	var place := smoothstep(.36+.23*i,.57+.24*i,mantle)
	var tuck := Vector3(-.12,.366,.06)
	if i==1:
		tuck = Vector3(.29,-.25+.475*smoothstep(.50,.69,mantle),.10)
	# Keep the ankle below the hip, including deep crouches on round branches.
	tuck.y = minf(tuck.y,.82+shift.y)
	var step_up := Vector3(-.14 if i==0 else .202,lip.y+.114,lip.z-.19)
	var stand := smoothstep(.68,.99,mantle)
	step_up.z = lerpf(step_up.z,-.066+.136*s,stand)
	step_up.y += .085*sin(PI*place)+.09*i*sin(PI*stand)
	_ankles[i] = ankle.lerp(tuck,lift).lerp(step_up,place)
	_boots[i] = boot.lerp(Vector3(-.34-.54*i,-.16*s,.0),lift).lerp(Vector3(0,-.13*s,0),place)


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
		up = Vector3(-.98,.09,-.39).lerp(up,smoothstep(.47,.62,mantle))
	bend = bend.lerp(up,smoothstep(.18,.37,mantle))
	return pole.lerp(bend,weight)
