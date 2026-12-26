extends RefCounted
## Two-joint limbs with springs and bend limits. Local +Y runs from tip to root at rest.

const FORWARD := Vector3.FORWARD
const RIGHT := Vector3.RIGHT


class Spring:
	var angle := Vector3.ZERO
	var rate := Vector3.ZERO

	func follow(target: Vector3, frequency: float, dt: float) -> Vector3:
		# Damped angular spring integrated implicitly for hard accelerations.
		var h := frequency*dt
		rate = (rate + (target-angle)*frequency*h)/(1.0+1.35*h+h*h)
		angle += rate*dt
		return angle

	func reset():
		angle = Vector3.ZERO
		rate = Vector3.ZERO


# Rest limbs point down local Y. Use the nearest lateral frame to prevent rolls at full extension.
static func along(direction: Vector3, across: Vector3) -> Basis:
	if direction.is_zero_approx():
		return Basis.IDENTITY
	var up := -direction.normalized()
	var back := across.cross(up)
	if back.length_squared() < .001:
		back = (FORWARD if absf(up.z)<.9 else RIGHT).cross(up)
	back = back.normalized()
	return Basis(up.cross(back),up,back)


# Solve in the pole plane using bind lengths so a straight limb cannot stretch.
static func bend(offset: Vector3, pole: Vector3, first: float, second: float) -> Vector3:
	var distance := clampf(offset.length(),absf(first-second)+.001,first+second-.0004)
	var axis := Vector3.DOWN if offset.is_zero_approx() else offset.normalized()
	var along := (distance*distance+first*first-second*second)/(2*distance)
	var out := pole.slide(axis)
	if out.length_squared()<.0001:
		out = (RIGHT if absf(axis.x)<.9 else FORWARD).slide(axis)
	return axis*along+out.normalized()*sqrt(maxf(0,first*first-along*along))


static func flexion(relative: Basis, side: float) -> Basis:
	var angle := wrapf(side*atan2(relative.y.z,relative.y.y),-1.6,TAU-1.6)
	return Basis(Vector3.RIGHT,side*clampf(angle,.045,2.37))


# During a change of grip the bend pole can pass through the limb. Transport
# roll along the new arm axis first so the wrist stays on its mark. In open
# flight the entire arm can ease into the new action.
static func follow_arm(previous: Basis, target: Basis, pinned: bool, dt: float) -> Basis:
	var limit := dt*26.
	var dot := previous.x.dot(target.x)+previous.y.dot(target.y)+previous.z.dot(target.z)
	if dot>=1.+2.*cos(limit):
		return target
	if pinned:
		previous = Basis(Quaternion(previous.y,target.y))*previous
	# Composed joints can accumulate slight scale drift. Blend only the rotations.
	var start := previous.get_rotation_quaternion()
	var goal := target.get_rotation_quaternion()
	var angle := start.angle_to(goal)
	return Basis(start.slerp(goal,limit/angle)) if angle>limit else target


# The compact reach of the collision rig determines the carried momentum of a fall.
static func capsule_reach(d: Vector3, through: float, assist: float) -> Vector3:
	var rear := .71*smoothstep(.63,.98,d.z)*smoothstep(.5,.9,through)*(1.-assist)
	if d.x<.33 and (d.y>.12 or rear>0.):
		d.x = lerpf(d.x,maxf(d.x,.31-.071*d.y),maxf(smoothstep(.12,.47,d.y),rear))
		d = d.normalized()
	return d


# Keep the elbow clear of the temple. Open the shoulder above the ear on rear releases.
static func clear_temple(d: Vector3, through: float, assist: float) -> Vector3:
	var rear := .71*smoothstep(.63,.98,d.z)*smoothstep(.5,.9,through)*(1.-assist)
	# Work in the shoulder frame. If the anchor crosses behind the
	# head, circle the right arm out before bringing it back to the front.
	var lift := smoothstep(.06,.53,d.y)
	var across := smoothstep(.12,.46,-d.x)*smoothstep(-.96,-.29,d.z)
	var weight := maxf(maxf(lift,across),rear)
	if weight==0:
		return d
	var side := lerpf(.29+.22*across,.77,lift)
	d.x = lerpf(d.x,maxf(side,d.x),weight)
	return d.normalized()


# Blend wrist positions before solving the elbow to avoid flips on half turns.
static func reach(start: Basis, elbow: Basis, target: Vector3, side: float,
		weight: float, upper: float, fore: float, brace := .0, release := .0,
		guide := Vector3.ZERO) -> Array[Basis]:
	var pole := RIGHT*(.75*side)+Vector3.BACK*.51-Vector3.UP*.36
	if guide!=Vector3.ZERO:
		pole = guide
	var axis := RIGHT-Vector3.BACK*(.21*side)
	if weight<1:
		var fold := -start.y*upper
		var from := fold-(start*elbow).y*fore
		var clear := release*(1. if side>0 else .48)
		var arc := Vector3((.174+.043*clear)*side,.03,-.20+.207*clear)
		target = from.lerp(target,weight)+arc*sin(weight*PI)
		pole = fold.lerp(pole,weight)
		axis = start.x.lerp(axis,weight)
	target = target.limit_length(upper+fore-.003)
	var mid := bend(target,pole,upper,fore)
	# A sideways reach can align with the twist axis. Turn the shoulder out before
	# opening the forearm on release.
	var shoulder_axis := axis
	if brace>0:
		shoulder_axis.y += target.x*1.4*brace
		shoulder_axis.z += target.x*.95*brace
	if release>0:
		var open := sin(weight*PI)*release
		shoulder_axis.z += open*.57
		axis.z += open*.14
	return [along(mid,shoulder_axis),along(target-mid,axis)]


# Point thumbs up the line and knuckles out. Angle wrists inward to keep forearms apart.
static func handle(line: Vector3, side: float, suspended := false) -> Basis:
	if line.is_zero_approx():
		line = Vector3.UP
	# Transport the wrist from vertical to avoid rolling over a horizontal cable.
	var across := Quaternion(Vector3.UP,line)*RIGHT if suspended else RIGHT.slide(line)
	if across.length_squared()<.1:
		across = Vector3.BACK.slide(line)
	across = across.normalized()
	var axis := Basis(across,across.cross(line),-line)
	return axis*Basis.from_euler(Vector3(.54 if side>0 else .33,0,-side*.38))

static func suspended_foot(s: float, leading: bool, hold_time: float, style: float,
		flair: float, descent: float, tension: float, through: float) -> Vector3:
	# The knees draw up against the load, then extend through the low arc.
	var leg_time := hold_time*(1.+.095*style)
	var drive := smoothstep(.0,.21,leg_time)
	var float_phase := smoothstep(.20,.66,leg_time)
	var cast := Vector3(.19*s,.30,-.21) if leading else Vector3(.19*s,.34,.25)
	var reach := Vector3(.32*s,.60,-.32) if leading else Vector3(.22*s,.32,.48)
	var drift := Vector3(.20*s,.47,-.181) if leading else Vector3(.26*s,.35,.48)
	var dive := Vector3(.265*s,.53,-.28) if leading else Vector3(.18*s,.14,.24)
	var curl := Vector3(.285*s,.68,-.23) if leading else Vector3(.24*s,.47,.33)
	var extend := Vector3(.22*s,.448,-.65) if leading else Vector3(.18*s,.57,-.13)
	var rise := Vector3(.225*s,.54,.17) if leading else Vector3(.32*s,.53,-.54)
	var suspended := cast.lerp(reach,drive).lerp(drift,float_phase)
	suspended = suspended.lerp(dive,descent).lerp(curl,tension)
	suspended = suspended.lerp(extend,smoothstep(.0,.54,through))
	suspended = suspended.lerp(rise,smoothstep(.51,.98,through))
	suspended.z += .072*style*s
	suspended.y += .045*flair*s+.044*style + .061*sin(leg_time*5.8+s)
	suspended.x += .029*sin(hold_time*4.1+1.3*s)
	return suspended


static func released_foot(s: float, leading: bool, lead: int, release_time: float,
		air_time: float, alarm: float, drop: float) -> Vector3:
	var air := Vector3(.225*s,.56,-.215) if leading else Vector3(.222*s,.36,.46)
	if release_time>0:
		var glide := smoothstep(.10,.56,release_time)
		if leading:
			air = Vector3(.218*s,.50,-.556).lerp(Vector3(.202*s,.232,-.256),glide)
		else:
			air = Vector3(.236*s,.49,.439).lerp(Vector3(.172*s,.368,.203),glide)
			air.y += .171*sin(glide*PI)
			air.z += .109*sin(glide*PI)
	else:
		air.y += .086*sin(air_time*6.1+s)
		air.z += .083*sin(air_time*5.7+s)
	if lead==0:
		air.x += .074*s
	if alarm>0:
		var beat := release_time*12.2
		air = air.lerp(Vector3(.28*s,.39+.22*s*sin(beat),.04+.23*s*cos(beat)),alarm)
	if drop>0:
		var kick := .19*s*sin(air_time*9.7)
		air = air.lerp(Vector3(.25*s,.35+kick,.042+.25*s*cos(air_time*9.7)),drop)
	return air


# Guard the cheek with the rear fist. Keep the lead glove lower and elbows clear of
# ribs and belt.
static func guard(chest: Transform3D, clavicle: Basis, shoulder: Vector3,
		side: float) -> Array[Basis]:
	var aim := chest*Vector3(.173*side,.175+.035*side,-.371+.064*side)
	var offset := aim-shoulder
	var pole := chest.basis*Vector3(.51*side,-1.,.12)
	var mid := bend(offset,pole,.304,.258)
	var upper := along(mid,chest.basis.x)
	var fore := along(offset-mid,chest.basis.x)
	return [clavicle.inverse()*upper,upper.inverse()*fore]


# XYZ is ankle position. W is boot pitch, preserving planted turns at low speed.
static func stride(phase: float, s: float, speed: float, cadence: float, tilt: float,
		pace: float, warning: float) -> Vector4:
	var speed_factor := smoothstep(0,11,speed)
	var distance := maxf(.6,speed/cadence)
	# Match stance speed to forward motion. Lift heel first along a cubic arc.
	var span := minf(.52+.13*speed_factor,distance*.49)
	var stance := span/distance
	var path := Vector3(.123*s,.107,0)
	var pitch := 0.0
	if phase<stance:
		var t := phase/stance
		path.z = (t-.5)*span
		pitch = .17*(1-smoothstep(.0,.3,t))-.36*smoothstep(.64,1,t)
		path.y += maxf(pitch*.081,-pitch*.187)
	else:
		var t := (phase-stance)/(1-stance)
		path = Vector3(.123*s,.174,.5*span).bezier_interpolate(
			Vector3(.146*s,.412+.33*speed_factor,.57),
			Vector3(.139*s,.158+.26*speed_factor,-.72),
			Vector3(.123*s,.121,-.5*span),t)
		pitch = lerpf(-.36,.17,t)-1.0*sin(TAU*.72*t)*sin(PI*t)
	return Vector4(path.x,path.y,path.z,tilt+pace*pitch*(1.-warning))
