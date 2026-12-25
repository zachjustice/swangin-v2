extends RefCounted
## Pose the strike at the predicted contact. The match owns collisions and scoring.

const Actor := preload("res://scripts/actor.gd")
const Climber := preload("res://scripts/climber.gd")
const IK := preload("res://scripts/explorer_ik.gd")
const OVERHEAD_HEIGHT := 1.69

var weight := 0.
var knee := 0.
var side := 1.
var target := Vector3.ZERO
var extension := 0.
var pelvis := Vector3.ZERO
var twist := 0.
var roll := 0.
var pitch := 0.
var gaze := Vector3.ZERO
var parry := false
var brace_side := 1.
var _probe := PhysicsRayQueryParameters3D.new()
var _elapsed := INF
var _eta := INF
var _overhead := false
var _air_guard := false
var _tuck := .0


func reset():
	parry = false
	_overhead = false
	_air_guard = false
	_tuck = .0
	weight = 0.
	knee = 0.
	_elapsed = INF
	_eta = INF
	extension = 0.
	pelvis = Vector3.ZERO
	pitch = 0.
	twist = 0.
	roll = 0.


# Guard with the free forearm during close passes with no predicted winner.
func _crossing(actor: Actor, nearby: Array[Actor]) -> Vector3:
	var air := not actor.hooked
	var soon := .34 if air else .285
	var goal := Vector3.INF
	var origin := actor.chest()
	for other in nearby:
		if other==actor or other.dead or not other.visible or other.protection>.08:
			continue
		var gap := other.chest()-origin
		var distance_sq := gap.length_squared()
		if distance_sq>33.:
			continue
		if air:
			if other.grounded or gap.y<.46:
				continue
			var danger := maxf(64.,actor.velocity.length_squared()+9.)
			if other.velocity.length_squared()<danger:
				continue
		var closing := actor.velocity-other.velocity
		var speed := closing.length_squared()
		if speed<49.:
			continue
		var eta := gap.dot(closing)/speed
		if eta<.0 or eta>soon:
			continue
		var miss := gap-eta*closing
		if air:
			# Feet can reach a face even when the chest paths miss.
			miss.y = move_toward(miss.y,.0,.78)
		if miss.length_squared()>3.84:
			continue
		# Allow three more frames to raise a hand against an overhead pass.
		var contact := origin+gap-.48*closing*eta
		var high := contact.y-actor.global_position.y>=OVERHEAD_HEIGHT
		if not high and (air or eta>.241 or distance_sq>25.):
			continue
		_probe.from = origin
		_probe.to = other.chest()
		_probe.collision_mask = 1
		if not actor.get_world_3d().direct_space_state.intersect_ray(_probe).is_empty():
			continue
		soon = eta
		# Watch the attacker over the original shoulder even if their boot crosses centre.
		goal = Vector3(_probe.to.x,contact.y,_probe.to.z) if air else contact
	if goal.is_finite():
		_eta = soon
	return goal


func follow(actor: Actor, frame: Transform3D, nearby: Array[Actor], dt: float):
	if actor.dead or not actor is Climber:
		reset()
		return
	var cue: Vector3 = actor.strike_point if is_finite(actor.strike_eta) else Vector3.INF
	var exposed: bool = not actor.grounded and actor.warn<.06 and actor.protection<.08
	exposed = exposed and actor.dash_cooldown<Actor.DASH_PERIOD-.38
	exposed = exposed and (_air_guard or (weight<.025 and actor.velocity.length_squared()<100.))
	var bracing := (actor.hooked or exposed) and not cue.is_finite()
	if bracing:
		cue = _crossing(actor,nearby)
	if cue.is_finite():
		var point := frame.affine_inverse()*cue
		if bracing and not parry:
			brace_side = 1. if point.x>=0. else -1.
			_overhead = point.y>=OVERHEAD_HEIGHT
		_air_guard = bracing and not actor.hooked
		parry = bracing
		if weight<.025:
			# Use the free arm on a rope. Keep the chosen limb as the target crosses centre.
			side = -1. if actor.hooked or point.x<-.24 else 1.
			target = point
		_elapsed = .0
		if not bracing:
			_eta = actor.strike_eta
		target = target.lerp(point,1.-exp(-39.*dt))
	elif weight>0:
		_elapsed += dt
		_eta = maxf(0.,_eta-dt)
	else:
		return
	# Follow through at impact. Recover immediately if the prediction vanishes early.
	var through := 1.-smoothstep(.073,.201,_elapsed)
	var load := (1.-smoothstep(.078,.287,_eta))*through
	if _air_guard:
		load = (1.-smoothstep(.124,.34,_eta))*through
	elif parry and _overhead:
		load = (1.-smoothstep(.135,.285,_eta))*through
	if _elapsed>0 and _eta>.1:
		load = 0.
	weight = move_toward(weight,load,dt*(7.5 if _air_guard else 12.))
	if weight<=0:
		reset()
		return
	var low := 1.-smoothstep(.40,.72,target.y) if not (actor.grounded or parry) else 0.
	knee = move_toward(knee,low,dt*9.4)
	extension = 1.-smoothstep(.062,.187,_eta)
	_tuck = 1.-smoothstep(.0,.37,target.y) if knee>0 and not actor.hooked else .0
	if _air_guard:
		# Guard the temple and look over the nearer shoulder. Hold that side through a crossing.
		var yaw := clampf(atan2(-target.x,-target.z),-1.78,1.78)
		yaw = lerpf(yaw,-1.78*brace_side,smoothstep(-.28,.39,target.z))
		twist = yaw*.57*weight
		pitch = .12*weight
		roll = -.11*brace_side*weight
		pelvis = Vector3(-.065*brace_side,-.078,.045)*weight
		gaze = Vector3(clampf(target.y-1.42,.24,.61),yaw,.08*brace_side)
		return
	var high := smoothstep(1.32,2.14,target.y)
	pelvis = Vector3(.128*target.x,-.043*knee,-.045-.106*knee)*weight
	pelvis.x = clampf(pelvis.x,-.145,.145)
	twist = weight*(side*(.17-.31*knee)-.39*clampf(target.x,-1,1))
	roll = weight*(-.14*side*knee-.22*clampf(target.x,-1,1))
	pitch = weight*(.17*knee+.36*high-.12)
	# Absorb the glancing hit into the leading shoulder and hips.
	var recoil := smoothstep(.0,.076,_elapsed)*weight if _eta<.1 else .0
	pitch += .19*recoil
	twist -= .14*side*recoil
	pelvis.z += .056*recoil
	var downward := _tuck*knee*weight
	pitch -= .17*downward
	roll -= .16*side*downward
	if parry and _overhead:
		# Slip under the incoming boot, then recover as the wrist sweeps out.
		var dip := smoothstep(1.57,2.06,target.y)*weight
		pelvis.y -= .101*dip
		pelvis.x += .087*dip
		pitch -= .182*dip
		roll -= .199*dip
		var duck := (1.-smoothstep(.045,.143,_eta))*(1.-smoothstep(.023,.147,_elapsed))*dip
		pelvis += Vector3(.054,-.213,.011)*duck
		roll -= .33*duck
		pitch -= .144*duck
	gaze = Vector3(clampf((target.y-1.47)*.61,-.56,.43),clampf(-target.x,-.7,.7),0.)


func foot(s: float) -> Vector3:
	if s!=side:
		return Vector3(.26*s,.47,.61).lerp(Vector3(.28*s,.742,.128),_tuck)
	var cocked := Vector3(.211*s,.59,-.134)
	var spot := Vector3(clampf(target.x*.58,-.3,.3)+s*.084,
			clampf(target.y+.274,.28,.55),clampf(target.z-.129,-.79,-.57))
	return cocked.lerp(spot,extension)


func aim(s: float, shoulder: Vector3, clavicle: Basis, upper: Basis, fore: Basis,
		chest: Basis, physical: bool) -> Array[Basis]:
	if _air_guard:
		var around := smoothstep(-.20,.81,target.z)
		var aim_at := Vector3((.173-.076*extension)*s,1.68+.071*extension,-.245+.321*around)
		if s!=brace_side:
			aim_at = Vector3(.364*s,1.01,-.303)
		var guard := IK.reach(clavicle*upper,fore,aim_at-shoulder,s,weight,.304,.258)
		# Align the elbow hinge with the bend plane so the wrist keeps its pose into the fall.
		var bend := guard[0].y.cross(guard[1].y)
		if bend.length_squared()>.001:
			for i in 2:
				var bone := IK.along(-guard[i].y,bend.normalized())
				guard[i] = guard[i].slerp(bone,smoothstep(.15,.85,weight))
		return [clavicle.inverse()*guard[0],guard[0].inverse()*guard[1]]
	if parry and _overhead and s<0.:
		return _deflect(clavicle,upper,fore)
	var lead := (s==side)
	var block := Vector3(.324*s,1.22,-.506)
	var aim_at := block
	if lead:
		# Follow target height. Keep the elbow bent for glancing hits and extend for reach.
		var point := Vector3(clampf(target.x,-.89,.89),clampf(target.y+.176,.66,2.03),
				minf(-.41,target.z+.022))
		if parry:
			point = Vector3(clampf(target.x,-.52,.16),clampf(target.y+.24,1.42,2.14),-.44)
			block = Vector3(-.36,1.45,-.37)
		var hit := block.lerp(point,extension)
		aim_at = hit.lerp(Vector3(.313*s,1.19,-.562),knee)
	else:
		aim_at = Vector3(.43*s,1.02,.225)
	var offset := (aim_at-shoulder).limit_length(.557)
	if physical:
		# Preserve the forearm's angular velocity at impact.
		var mid := IK.bend(offset,Vector3(.82*s,-.75,.42),.304,.258)
		var axis := Vector3(1.,.0,-.155*s)
		var a := IK.along(mid,axis)
		var b := IK.along(offset-mid,axis)
		return [upper.slerp(clavicle.inverse()*a,weight),fore.slerp(a.inverse()*b,weight)]
	if lead:
		# A crossing can carry the opponent behind the turned shoulder.
		# Send the fist past the muzzle, even as the torso follows through.
		var local := chest.inverse()*offset
		var high := smoothstep(.02,.22,local.y)*smoothstep(-.40,-.16,local.z)
		var crossing := smoothstep(.06,.29,-local.x*s)
		local.z = lerpf(local.z,minf(local.z,-.47),high*crossing)
		local.x = s*lerpf(local.x*s,maxf(local.x*s,.29-.19*crossing),high)
		offset = chest*local.limit_length(.557)
	# Blend the wrist path before solving the elbow. Rotating directly
	# between opposite poses can flip the free arm on a passing strike.
	var drive := weight*weight*(2.-weight)
	var arm := IK.reach(clavicle*upper,fore,offset,s,drive,.304,.258)
	return [clavicle.inverse()*arm[0],arm[0].inverse()*arm[1]]


# Move the rear hand from the waist before solving the elbow to avoid shoulder flips.
func _deflect(clavicle: Basis, upper: Basis, fore: Basis) -> Array[Basis]:
	var a := clavicle*upper
	var b := a*fore
	var old_elbow := -a.y*.304
	var old_hand := old_elbow-b.y*.258
	var lift := smoothstep(1.27,2.05,target.y)
	var intercept := 1.-smoothstep(.068,.205,_eta)
	var through := smoothstep(.009,.141,_elapsed)
	var block := Vector3(-.314,.159,-.302)
	var hit := Vector3(clampf(target.x,-.36,-.095),.112+.283*lift,-.39)
	var fling := Vector3(-.495,.24,-.135)
	var aim := block.lerp(hit,intercept).lerp(fling,through)
	var arc := Vector3(-.193,.183,-.055)*sin(weight*PI)
	var hand := (old_hand.lerp(aim,weight)+arc).limit_length(.557)
	var pole := old_elbow.normalized().lerp(Vector3(-1.,-.57,.24),weight)
	var elbow := IK.bend(hand,pole,.304,.258)
	var first := Basis(Quaternion(-a.y,elbow.normalized()))*a
	var second := Basis(Quaternion(-b.y,(hand-elbow).normalized()))*b
	return [clavicle.inverse()*first,first.inverse()*second]
