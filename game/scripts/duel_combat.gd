extends "res://scripts/duel_aim.gd"

const Arsenal := Climber.Arsenal
const Hurtboxes := preload("res://scripts/hurtboxes.gd")
const COVER := 1 | Grove.Forest.Oak.LENS_LAYER | Grove.Forest.Oak.TWIG_LAYER
const MAX_RANGE := 260.
const MULTIPLIER := {"head":2.,"torso":1.,"arm":.8,"leg":.8}
signal rammed(winner: Actor, victim: Actor)
signal cue(index: int, kind: String, at: Vector3, direction: Vector3)

var falls: Array[int] = [0,0,0,0]
var assists: Array[int] = [0,0,0,0]
var damage: Array[float] = [.0,.0,.0,.0]
var best: Array[int] = [0,0,0,0]
var rigs: Array = []
var _history := [[],[],[],[]]
var _splash := [.0,.0,.0,.0]
var _boxes: Array[Hurtboxes] = [Hurtboxes.new(),Hurtboxes.new(),Hurtboxes.new(),Hurtboxes.new()]
var _paths: Array[Path] = [Path.new(),Path.new(),Path.new(),Path.new()]
var _supported := [false,false,false,false]
var _shield := [.0,.0,.0,.0]
var _events: Array[Contact] = []
var _before: Array[Vector3] = []
var _edges: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),
		PackedVector3Array(),PackedVector3Array()]
var _step := .0
var _at := INF
var _ram_speeds := Vector2.ZERO
var _moving := false


class Path:
	var start: Vector3
	var end: Vector3
	var corner: Vector3
	var split: float
	var incoming: Vector3
	var outgoing: Vector3

	func sample(a: Climber, previous: Vector3, dt: float):
		start = previous
		end = a.chest()
		split = 1.
		incoming = a.velocity
		outgoing = incoming
		if dt<=.0 or a.get_slide_collision_count()==0:
			return
		var travel := Vector3.ZERO
		var velocity := a._sweep_velocity
		for n in a.get_slide_collision_count():
			var collision := a.get_slide_collision(n)
			travel += collision.get_travel()
			var speed := velocity.length()
			if speed<.001:
				break
			var fraction := travel.dot(velocity)/(speed*speed*dt)
			if fraction>=1.:
				break
			if fraction>.001:
				split = fraction
				incoming = velocity
				corner = start+travel
				break
			velocity = velocity.slide(collision.get_normal())

	func at(f: float) -> Vector3:
		if split==1.:
			return start.lerp(end,f)
		if f<=split:
			return start.lerp(corner,f/split)
		return corner.lerp(end,(f-split)/(1.-split))

	func velocity_at(f: float) -> Vector3:
		return incoming if f<=split else outgoing


class Wound:
	var time: float
	var attacker: int
	var amount: float
	var life: int

	func _init(t: float, w: int, hp: float, generation: int):
		time = t
		attacker = w
		amount = hp
		life = generation


class Contact:
	var attacker: int
	var victim: int
	var time: float
	var sort_time: int
	var amount: float
	var direction: Vector3
	var point: Vector3
	var zone: String
	var kind: String
	var sound := ""
	var side := 1.
	var push := Vector3.ZERO
	var speeds := Vector2.ZERO

	func _init(w: int,v: int,t: float,hp: float,dir: Vector3,at: Vector3,area: String,source: String):
		attacker = w
		victim = v
		time = t
		sort_time = roundi(t*1e10)
		amount = hp
		direction = dir
		point = at
		zone = area
		kind = source


func _kit(i: int) -> Arsenal:
	return (actors[i] as Climber).kit


func _clear_combat():
	_step = .0
	_events.clear()
	_before = []
	assists.fill(0)
	damage.fill(.0)
	best.fill(0)
	for i in actors.size():
		_reset_life(i)


func _reset_life(i: int):
	_history[i].clear()
	_splash[i] = .0
	_edges[i] = PackedVector3Array()
	for pair: Vector2i in _next_contact.keys():
		if pair.x==i or pair.y==i:
			_next_contact.erase(pair)


func cover(origin: Vector3, end: Vector3) -> Dictionary:
	if origin.distance_squared_to(end)<.00000001:
		return {}
	var query := PhysicsRayQueryParameters3D.create(origin,end,COVER)
	query.hit_from_inside = true
	query.hit_back_faces = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func slowdown() -> float:
	var kit := _kit(0)
	if not aim_help or player.dead or state!=ACTIVE or kit.weapon==Arsenal.Weapon.SWORD:
		return 1.
	if not kit.aiming and not kit.wants_fire():
		return 1.
	var eye := _camera.global_position
	var result := 1.
	for i in range(1,actors.size()):
		var foe := actors[i]
		if foe.dead:
			continue
		var span := foe.chest()-eye
		var dot := -_camera.global_basis.z.dot(span.normalized())
		if dot<.994 or cover(eye,foe.chest()) or cover(player.chest(),foe.chest()):
			continue
		result = minf(result,1.-.27*smoothstep(.994,.9996,dot))
	return result


func _physics_process(dt: float):
	_step = dt
	_moving = true
	for i in actors.size():
		var runner := actors[i]
		if runner.dead and runner.death_left<=dt+Arsenal.EPS:
			runner.death_left = .0
		_supported[i] = runner.grounded and not runner.hooked and not runner.dead
		_shield[i] = runner.protection
	super(dt)
	_moving = false


func _queue_reload(after: float, sound: String, i: int):
	var time := clampf(after/_step,.0,1.)
	var event := Contact.new(i,i,time,.0,Vector3.ZERO,actors[i].chest(),"","reload")
	event.sound = sound
	_events.append(event)


func _contacts(previous: Array[Vector3]):
	if _grove.solo:
		_events.clear()
		return
	_before = previous
	for i in actors.size():
		var a := actors[i] as Climber
		if a.dead:
			continue
		if _moving:
			var supported: bool = _supported[i] and a.grounded and not a.hooked and (i!=0 or not _jump)
			a.kit.advance(_step,supported and a.grip.mode==Climber.SurfaceGrip.Mode.FREE,_queue_reload.bind(i))
			if i>0 and a.kit.recoil!=Vector2.ZERO:
				var axis := a.kit.aim_dir
				var frame := Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.9999 else Vector3.BACK)
				a.kit.aim_dir = -(frame*Basis.from_euler(Vector3(a.kit.recoil.y,a.kit.recoil.x,.0))).z
		else:
			_shield[i] = a.protection
		if a.kit.attacking:
			_shield[i] = minf(_shield[i],a.kit.active_from)
			a.protection = .0
	if rigs.is_empty() or not _moving:
		_moving = false
		resolve_combat()


func _protected(i: int, f: float) -> bool:
	if _before.is_empty():
		return actors[i].protection>.0
	return _shield[i]>_step*f+Arsenal.EPS


func resolve_combat():
	if _before.is_empty() or state!=ACTIVE:
		return
	for i in actors.size():
		if not actors[i].dead:
			_paths[i].sample(actors[i] as Climber,_before[i],_step)
			_boxes[i].sample(null if rigs.is_empty() else rigs[i],actors[i].chest())
	for i in actors.size():
		if actors[i].dead:
			continue
		var kit := _kit(i)
		if kit.weapon!=Arsenal.Weapon.SWORD and kit.switch_left==.0:
			if i==0 or kit.fired or kit.beam_time>.0:
				_shoot(i,kit)
		elif kit.sweep_start<INF and not kit.stopped:
			_sweep(i,kit)
		_edges[i] = kit.blade
		_emit_cues(i)
		for j in range(i+1,actors.size()):
			if not actors[j].dead:
				_ram(i,j)
	_apply_contacts()
	for i in rigs.size():
		if not actors[i].dead and _kit(i).weapon==Arsenal.Weapon.SWORD:
			var guard := _guard_ahead(i)
			rigs[i].present_clash(rigs[guard] if guard>=0 else null)
	_before = []


func _guard_ahead(i: int) -> int:
	var kit := _kit(i)
	if kit.sword_phase!=Arsenal.Phase.ACTIVE or kit.stopped or not kit.struck.is_empty():
		return -1
	var from := actors[i].chest()
	var hit := _trace(i,from,from+kit.aim_dir*Arsenal.REACH,1.)
	if not hit.has("victim") or _protected(hit.victim,1.):
		return -1
	var span := actors[hit.victim].chest()-from
	return hit.victim if _kit(hit.victim).faces_cut(span) and span.length()<=Arsenal.REACH else -1


func _emit_cues(i: int):
	var kit := _kit(i)
	var origin := kit.muzzle if kit.muzzle.is_finite() else actors[i].chest()
	for sound in kit.cues:
		cue.emit(i,sound,origin,kit.aim_dir)
	kit.cues.clear()


func _surface(i: int, hit: Dictionary, laser: bool):
	var kind := "metal" if hit.collider.is_in_group("metal") else "wood"
	cue.emit(i,"scorch" if laser else kind,hit.position,hit.normal)


func _trace(i: int, origin: Vector3, end: Vector3, f: float) -> Dictionary:
	var hit := cover(origin,end)
	var limit := origin.distance_to(hit.get("position",end))
	var ray := origin.direction_to(end)
	for j in actors.size():
		if j==i or actors[j].dead:
			continue
		var boxes := _boxes[j]
		var offset := boxes.center-_paths[j].at(f)
		var t := boxes.trace(origin+offset,ray,limit)
		if t<limit:
			limit = t
			hit = {"victim":j,"position":origin+ray*t,"zone":boxes.zone,"side":boxes.side}
	return hit


func _shoot(i: int, kit: Arsenal):
	var a := actors[i]
	var origin := a.chest()
	var eye := _camera.global_position if i==0 else origin+Vector3.UP*.32
	var ray := -_camera.global_basis.z if i==0 else kit.aim_dir
	if kit.fired:
		var spread := kit.spread()
		var frame := Basis.looking_at(ray,Vector3.UP if absf(ray.y)<.9999 else Vector3.BACK)
		ray = (ray+frame.x*spread.x+frame.y*spread.y).normalized()
	var muzzle := kit.muzzle
	if not muzzle.is_finite():
		muzzle = origin+Vector3.UP*.3+ray*.75
	if kit.beam_time>.0:
		var duration := maxf(_step,kit.beam_time)
		var count := maxi(1,roundi(kit.beam_time*960.))
		var carry := kit.last_eye.is_finite() and not kit.attacking
		var before := _before[i]
		var p := kit.last_eye if carry else eye+before-origin
		var q := kit.last_muzzle if carry else muzzle+before-origin
		var heading := kit.last_ray if carry else ray
		for sample in count:
			var f := (kit.active_from+kit.beam_time*(sample+.5)/count)/duration
			var axis := heading.lerp(ray,f).normalized()
			var center := _paths[i].at(f)
			var slide := center-before.lerp(origin,f)
			var hit := _line(i,center,p.lerp(eye,f)+slide,q.lerp(muzzle,f)+slide,axis,f,false)
			if hit.has("victim"):
				_gun_contact(i,hit,axis,50.*kit.beam_time/count,"laser",f)
	var moment := kit.active_from/maxf(_step,.000001) if kit.fired else 1.
	var travel := _paths[i].at(moment)-origin
	var impact := _line(i,origin+travel,eye+travel,muzzle+travel,ray,moment,true)
	if kit.fired and impact.has("victim"):
		_gun_contact(i,impact,ray,6.,"rifle",moment)
	elif impact.has("collider") and (kit.fired or kit.beam_time>.0):
		_surface(i,impact,not kit.fired)
	kit.last_eye = eye
	kit.last_ray = ray
	kit.last_muzzle = muzzle


func _gun_contact(i: int, hit: Dictionary, ray: Vector3, base: float, kind: String, time: float):
	var amount: float = base*MULTIPLIER[hit.zone]
	var event := Contact.new(i,hit.victim,time,amount,ray,hit.position,hit.zone,kind)
	event.side = hit.side
	_events.append(event)


func _line(i: int, origin: Vector3, eye: Vector3, muzzle: Vector3, ray: Vector3, f: float, present: bool) -> Dictionary:
	var distant := eye+ray*MAX_RANGE
	var near := eye+ray*maxf(.0,(origin-eye).dot(ray))
	var sight := _trace(i,near,distant,f)
	var goal: Vector3 = sight.get("position",distant)
	var hit := _trace(i,origin,muzzle,f)
	var blocked := not hit.is_empty()
	if not blocked:
		if (goal-muzzle).dot(ray)<=.0:
			hit = _trace(i,origin,goal+origin.direction_to(goal)*.02,f)
			blocked = true
		else:
			hit = _trace(i,muzzle,goal+muzzle.direction_to(goal)*.025,f)
	if present:
		var kit := _kit(i)
		kit.contact = not hit.is_empty()
		kit.barrel_blocked = blocked
		kit.impact = hit.get("position",goal)
		kit.obstructed = hit.has("collider") and (blocked or kit.impact.distance_to(goal)>.05 or muzzle.distance_to(goal)<1.)
	return hit


func _sweep(i: int, kit: Arsenal):
	var origin := actors[i].chest()
	var blade := kit.blade
	if blade.is_empty():
		blade = PackedVector3Array([origin+kit.aim_dir*.48,origin+kit.aim_dir*Arsenal.REACH])
	var last := _edges[i]
	if last.size()!=blade.size():
		last = Transform3D(Basis.IDENTITY,_before[i]-origin)*blade
	var travel := maxf(last[0].distance_to(blade[0]),last[-1].distance_to(blade[-1]))
	var steps := maxi(1,ceili((travel+_step*Actor.SPEED_LIMIT)/.055))
	var prior := last[-1]
	for sample in range(steps+1):
		var f := lerpf(kit.sweep_start,kit.sweep_end,float(sample)/steps)
		var center := _paths[i].at(f)
		var pivot := _before[i].lerp(origin,f)
		var start := center+(last[0].lerp(blade[0],f)-pivot).limit_length(Arsenal.REACH)
		var wall := cover(center,start)
		for k in range(1,blade.size()):
			if wall:
				break
			var end := center+(last[k].lerp(blade[k],f)-pivot).limit_length(Arsenal.REACH)
			wall = cover(start,end)
			if k==blade.size()-1:
				if not wall and sample>0:
					wall = cover(prior,end)
				prior = end
			if wall:
				end = Geometry3D.get_closest_point_to_segment(wall.position,start,end)
			_cut_segment(i,kit,center,start,end,f)
			start = end
		if wall:
			kit.stopped = true
			kit.check_left = .075
			_surface(i,wall,false)
			return


func _cut_segment(i: int, kit: Arsenal, center: Vector3, start: Vector3, end: Vector3, f: float):
	var limit := start.distance_to(end)
	var ray := start.direction_to(end)
	for j in actors.size():
		if j==i or actors[j].dead or kit.struck.has(j):
			continue
		var location := _paths[j].at(f)
		var offset := actors[j].chest()-location
		var boxes := _boxes[j]
		var t := boxes.trace(start+offset,ray,limit,.038)
		if t==INF:
			continue
		var point := start+ray*t
		if cover(center,point):
			continue
		kit.struck[j] = true
		var dir := center.direction_to(location)
		var event := Contact.new(i,j,f,70. if kit.heavy else 40.,dir,point,boxes.zone,"sword")
		event.side = boxes.side
		_events.append(event)


static func ram_damage(speed: float) -> float:
	if speed<10.:
		return .0
	if speed<20.:
		return 15.+2.*(speed-10.)
	if speed<30.:
		return 35.+2.5*(speed-20.)
	return minf(90.,60.+3.*(speed-30.))


func _touch(a: Path, b: Path, axis: Vector3) -> float:
	var start := a.start-b.start
	var from := .0
	for to: float in [minf(a.split,b.split),maxf(a.split,b.split),1.]:
		if to<=from:
			continue
		var end := a.at(to)-b.at(to)
		var travel := end-start
		var distance := travel.length()
		var t := Hurtboxes.capsule(start,travel.normalized(),-axis,axis,1.08)
		if t<=distance:
			return lerpf(from,to,t/maxf(.000001,distance))
		from = to
		start = end
	return INF


func _ram(i: int,j: int):
	var a := actors[i]
	var b := actors[j]
	var pair := Vector2i(i,j)
	var finish := a.chest()-b.chest()
	var axis := Vector3.UP*.82
	var touching := (finish-axis*clampf(finish.y/.82,-1.,1.)).length_squared()<=1.08*1.08
	var held := _next_contact.has(pair)
	if not touching:
		_next_contact.erase(pair)
	if held:
		return
	var f := _touch(_paths[i],_paths[j],axis)
	if f==INF:
		return
	var point := _paths[i].at(f)
	var other := _paths[j].at(f)
	if cover(point,other):
		return
	if touching:
		_next_contact[pair] = INF
	var normal := (point-other).normalized()
	if normal==Vector3.ZERO:
		normal = Vector3.RIGHT
	var contact := Contact.new(i,j,f,.0,-normal,(point+other)*.5,"torso","ram")
	_measure_ram(contact)
	_events.append(contact)


func _measure_ram(event: Contact):
	var i := event.attacker
	var j := event.victim
	var f := event.time
	var a := _paths[i].velocity_at(f)
	var b := _paths[j].velocity_at(f)
	var first := a.length()
	var second := b.length()
	if second>first or (second==first and j<i):
		event.attacker = j
		event.victim = i
		event.direction = -event.direction
	var speed := maxf(first,second)
	var protected := _protected(i,f) or _protected(j,f)
	event.amount = ram_damage(speed) if absf(first-second)>TIE_SPEED and not protected else .0
	event.speeds = Vector2(speed,minf(first,second))
	var approach := (a-b).dot(event.direction) if event.attacker==i else (b-a).dot(event.direction)
	event.push = -event.direction*clampf(approach*.75,4.,18.)


func _redirect(event: Contact, i: int, velocity: Vector3) -> Vector3:
	if event.amount<=.0:
		return velocity+Vector3.UP*2.5+(event.push if i==event.attacker else -event.push)
	if i==event.attacker:
		return velocity*Vector3(.79,1.,.79)*.84
	var separation := actors[i].position-actors[event.attacker].position
	return deflect(velocity-event.push+Vector3.UP*4.,separation)


func _bounce(event: Contact):
	var w := event.attacker
	var v := event.victim
	for i: int in [w,v]:
		var path := _paths[i]
		if event.time<=path.split:
			path.incoming = _redirect(event,i,path.incoming)
		path.outgoing = _redirect(event,i,path.outgoing)
		actors[i].velocity = path.outgoing
	if event.amount>.0:
		(actors[w] as Climber).confirm_hit()
		rammed.emit(actors[w],actors[v])
	else:
		deflected.emit(actors[w],actors[v])
	var reorder := false
	for later in _events:
		if later.kind=="ram" and (later.attacker in [w,v] or later.victim in [w,v]):
			var attacker := later.attacker
			_measure_ram(later)
			reorder = reorder or later.attacker!=attacker
	if reorder:
		_events.sort_custom(_later)


static func _later(a: Contact,b: Contact) -> bool:
	if a.sort_time!=b.sort_time:
		return a.sort_time>b.sort_time
	if a.kind=="reload" or b.kind=="reload":
		return a.kind=="reload" and b.kind!="reload"
	return a.attacker>b.attacker


func _apply_contacts():
	_events.sort_custom(_later)
	while not _events.is_empty():
		var event: Contact = _events.pop_back()
		var w := event.attacker
		var v := event.victim
		if state!=ACTIVE or actors[v].dead:
			continue
		_at = _time if _before.is_empty() else _time-(1.-event.time)*_step
		if event.kind=="reload":
			_kit(v).reload_contact(event.sound)
			_emit_cues(v)
			continue
		if event.kind=="fall":
			_eliminate(actors[v],_last_attacker(v))
			continue
		if actors[w].dead:
			continue
		if event.kind=="ram":
			_bounce(event)
		if event.amount<=.0 or _protected(v,event.time):
			continue
		_hurt(event)
	_at = INF


func _hurt(event: Contact):
	var v := event.victim
	var w := event.attacker
	var kit := _kit(v)
	var source := _kit(w)
	if event.kind=="sword":
		source.check_left = .075
		if kit.faces_cut(event.direction) and kit.guard_from<=_step*event.time+Arsenal.EPS:
			var at := event.point
			if not rigs.is_empty():
				at = rigs[v].parry(rigs[w],event.direction)
			cue.emit(w,"guard",at,event.direction)
			return
	var removed := minf(event.amount,kit.hp)
	kit.hp -= removed
	damage[w] += removed
	var history: Array = _history[v]
	var moment := minf(_at,_time)
	while not history.is_empty() and moment-history.front().time>10.+Arsenal.EPS:
		history.pop_front()
	if not history.is_empty() and history.back().time==moment and history.back().attacker==w and history.back().life==falls[w]:
		history.back().amount += removed
	else:
		history.append(Wound.new(moment,w,removed,falls[w]))
	kit.hit_at = event.point
	if not _before.is_empty():
		kit.hit_at += _paths[v].end-_paths[v].at(event.time)
	kit.hit_dir = event.direction
	kit.hit_zone = event.zone
	kit.hit_kind = event.kind
	kit.hit_side = event.side
	kit.hit_left = Arsenal.HIT_TIME
	kit.hit_power = clampf(.22+removed/88.,.22,1.)
	source.confirmed_left = .18
	source.headshot = event.zone=="head" and event.kind in ["rifle","laser"]
	if event.kind!="laser" or _time>=_splash[v] or kit.hp<=.00001:
		cue.emit(v,"head" if source.headshot else "flesh",event.point,event.direction)
		_splash[v] = _time+.11
	if kit.hp<=.00001:
		kit.hp = .0
		_ram_speeds = event.speeds
		_eliminate(actors[v],actors[w])
		_ram_speeds = Vector2.ZERO


func _last_attacker(v: int) -> Actor:
	if _history[v].is_empty():
		return null
	var last: Wound = _history[v].back()
	return actors[last.attacker] if minf(_at,_time)-last.time<=5.+Arsenal.EPS else null


func _current_life(v: int, w: int) -> bool:
	if actors[w].dead:
		return false
	if _history[v].is_empty():
		return true
	var last: Wound = _history[v].back()
	return last.attacker!=w or last.life==falls[w]


func _award_assists(v: int,w: int):
	var totals := [.0,.0,.0,.0]
	for entry: Wound in _history[v]:
		if minf(_at,_time)-entry.time<=10.+Arsenal.EPS:
			totals[entry.attacker] += entry.amount
	for i in actors.size():
		if i!=w and totals[i]>=20.-.00001:
			assists[i] += 1


static func deflect(impulse: Vector3, separation: Vector3) -> Vector3:
	var flat := Vector3(impulse.x,.0,impulse.z)
	var normal := Vector3(separation.x,.0,separation.z)
	if normal.length_squared()<.04 or normal.dot(flat)<=.0:
		return impulse
	var angle := clampf(flat.signed_angle_to(normal,Vector3.UP),-.62,.62)
	return impulse.rotated(Vector3.UP,angle*.79)
