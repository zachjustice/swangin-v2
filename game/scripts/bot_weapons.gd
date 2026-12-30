extends RefCounted

const Arena := preload("res://scripts/duel_combat.gd")
const Weapon := Arena.Arsenal.Weapon
const Phase := Arena.Arsenal.Phase
const PREFERENCE := [Weapon.RIFLE,Weapon.SWORD,Weapon.RIFLE,Weapon.LASER]
const REACTION := [.0,.31,.24,.19]
const TRACK := [.0,8.4,11.,15.]

var target := -1
var sight := Vector3.FORWARD
var ready := .0
var burst := .0
var rest := .0
var search := .0
var retreat_until := .0
var hide_until := .0
var cover_spot := Vector3.INF
var peek_until := .0
var firing_spot := Vector3.INF


func _visible(game: Arena,i: int) -> int:
	var bot := game.actors[i]
	var pick := -1
	var best := INF
	for j in game.actors.size():
		var foe := game.actors[j]
		if i==j or foe.dead or foe.protection>.0:
			continue
		var weight := bot.chest().distance_to(foe.chest())
		if j==target:
			weight *= .74
		if j==game._brains[i].target:
			weight *= .87
		if weight>=best or game.cover(bot.chest()+Vector3.UP*.3,foe.chest()):
			continue
		pick = j
		best = weight
	return pick


func _shelter(game: Arena, bot: Arena.Climber, foe: Arena.Actor, concealed := false) -> Vector3:
	var best := -INF
	var pick := Vector3.INF if concealed else bot.position
	for n in 12:
		var point := bot.position+Vector3.FORWARD.rotated(Vector3.UP,n*TAU/12.)*(2.7 if n%2 else 1.65)
		var floor_hit := game._ray(point+Vector3.UP*.48,point-Vector3.UP*.6)
		if not floor_hit or floor_hit.normal.y<.79:
			continue
		var chest: Vector3 = floor_hit.position+Arena.Actor.CHEST_OFFSET
		if game.cover(bot.chest(),chest):
			continue
		var score := foe.chest().distance_to(chest)
		if concealed:
			var eye := foe.chest()+Vector3.UP*.32
			if not game.cover(eye,chest) or not game.cover(eye,chest+Vector3.UP*.52):
				continue
			score = -bot.chest().distance_to(chest)
		elif game.cover(foe.chest(),chest):
			score += 9.
		if score>best:
			best = score
			pick = floor_hit.position
	return pick


func _weapon(i: int, kit: Arena.Arsenal, distance: float, grounded: bool, pass_gap: float) -> int:
	if distance<2.45 or (kit.weapon==Weapon.SWORD and distance<3.7):
		return Weapon.SWORD
	if i==1 and (distance<13. or pass_gap<3. or (kit.weapon==Weapon.SWORD and distance<15.)):
		return Weapon.SWORD
	if i==3 and not kit.locked and (distance>7. or kit.weapon==Weapon.LASER):
		return Weapon.LASER
	if not kit.loaded and (not kit.reserve or not grounded):
		return Weapon.SWORD if kit.locked else Weapon.LASER
	if i==2 and not kit.locked and ((distance>34. and kit.charge>.65) or (
			kit.weapon==Weapon.LASER and distance>28. and kit.charge>.25)):
		return Weapon.LASER
	return Weapon.RIFLE


func update(game: Arena,i: int,dt: float):
	var bot := game.actors[i] as Arena.Climber
	var kit := bot.kit
	var brain := game._brains[i]
	if not game._active or not kit.enabled or game._grove.practice or brain.wait>10.:
		kit.release_inputs()
		return
	var now := game._time
	var skill := game.difficulty
	if now>=search or (target>=0 and game.actors[target].dead):
		search = now+.095
		var pick := _visible(game,i)
		if pick!=target:
			target = pick
			ready = now+(.8 if target<0 else REACTION[i]*[1.6,1.,.69][skill])
			burst = .0
			rest = .0
			kit.trigger(false)
	if target<0:
		kit.trigger(false)
		kit.aim(false)
		if kit.weapon==Weapon.RIFLE and kit.loaded<15 and bot.grounded and kit.reserve>0:
			kit.reload()
		elif now>=ready and kit.reload_left<=.0 and kit.switch_left<=.0 and i!=1 and kit.pending!=PREFERENCE[i]:
			var available := not kit.locked if i==3 else kit.loaded>0 or (bot.grounded and kit.reserve>0)
			if available:
				kit.select(PREFERENCE[i])
		return
	var foe := game.actors[target]
	var eye := bot.chest()+Vector3.UP*.32
	var line := foe.chest()+Vector3.UP*.14-eye
	var distance := line.length()
	if distance<.01 or game.cover(eye,foe.chest()):
		kit.trigger(false)
		return
	var supported := bot.grounded and not bot.hooked and not brain.flying
	var needs_ammo := kit.weapon==Weapon.RIFLE and kit.loaded==0 and kit.reserve>0
	if supported and (needs_ammo or (kit.hp<27. and distance<8.)) and now>=retreat_until and now>=hide_until:
		cover_spot = _shelter(game,bot,foe)
		retreat_until = now+.57
		peek_until = .0
		hide_until = now+3.6
	if supported and distance>3. and (needs_ammo or kit.reload_left>.0):
		kit.trigger(false)
		kit.reload()
		return
	if now<ready:
		kit.trigger(false)
		return
	var motion := (foe.velocity-bot.velocity).limit_length(25.)
	var pass_gap := (line+motion*(Arena.Arsenal.SWITCH_TIME+.2)).length()
	var wanted := _weapon(i,kit,distance,supported,pass_gap)
	if kit.pending!=wanted and kit.switch_left<=.0 and kit.sword_phase==Phase.IDLE:
		kit.trigger(false)
		kit.select(wanted)
	if kit.switch_left>.0 and kit.pending!=Weapon.SWORD:
		return
	var tracker: float = TRACK[i]*[.73,1.,1.32][skill]
	var drift: float = [.029,.014,.005][skill]
	var offset := Vector3(sin(now*3.8+i),sin(now*2.7+i*3.)*.6,cos(now*2.3))*drift
	var lead: float = [.29,.52,.71][skill]
	var aim := (line+motion*(lead/tracker)+offset*distance).normalized()
	if sight.dot(aim)<-.99999:
		sight = sight.rotated(Vector3.UP,tracker*dt)
	elif sight.dot(aim)>.99999:
		sight = aim
	else:
		sight = sight.slerp(aim,1.-exp(-tracker*dt)).normalized()
	if kit.switch_left>.0:
		return
	var aligned := sight.dot(line.normalized())
	if kit.weapon==Weapon.SWORD:
		var gap := (line+motion*.205).length()
		var strike := (gap<2.2 or (distance<2.4 and gap<3.)) and aligned>.52
		kit.aim(not strike and distance<4.1)
		if kit.sword_phase==Phase.READY:
			kit.trigger(i==1 and motion.length()<3. and distance<2.15)
		else:
			kit.trigger(strike and kit.sword_phase==Phase.IDLE)
		return
	kit.aim(true)
	if now>=rest:
		burst = now+(.32+.065*skill if kit.weapon==Weapon.RIFLE else 1.35+.42*skill)
		rest = burst+[.71,.44,.27][skill]
	elif i==2 and supported and kit.weapon==Weapon.RIFLE and distance>6. and now>=hide_until and (
			now>=burst and now-burst<dt and kit.shot_age<.15):
		var shelter := _shelter(game,bot,foe,true)
		if shelter.is_finite():
			cover_spot = shelter
			firing_spot = bot.position
			retreat_until = now+.48
			peek_until = retreat_until+.48
			rest = peek_until
			hide_until = peek_until+1.1
	kit.trigger(now<burst and aligned>.993 and (kit.weapon!=Weapon.LASER or not kit.locked))


func _walkable(game: Arena, bot: Arena.Climber, foe: Arena.Actor) -> bool:
	var gap := foe.position-bot.position
	if absf(gap.y)>=1. or gap.length()>=13. or game.cover(bot.chest(),foe.chest()):
		return false
	if gap.length()<3.:
		return true
	if not foe.grounded:
		return false
	var steps := ceili(gap.length()/1.15)
	for index in range(1,steps):
		var point := bot.position.lerp(foe.position,float(index)/steps)
		var floor_hit := game._ray(point+Vector3.UP*.48,point-Vector3.UP*.6)
		if not floor_hit or floor_hit.normal.y<.79:
			return false
	return true


func hold(game: Arena,i: int,dt: float) -> bool:
	var bot := game.actors[i] as Arena.Climber
	var brain := game._brains[i]
	if not bot.grounded or bot.hooked or brain.flying or brain.charge>.0 or brain.wait>10.:
		return false
	var movement := Vector3.ZERO
	if game._time<retreat_until:
		movement = (cover_spot-bot.position).slide(Vector3.UP).limit_length(1.)
	elif game._time<peek_until and bot.kit.reload_left<=.0:
		movement = (firing_spot-bot.position).slide(Vector3.UP).limit_length(1.)
	elif bot.kit.reload_left<=.0:
		if target<0 or game._time<ready:
			return false
		var foe := game.actors[target]
		var gap := foe.position-bot.position
		if i==1 and _walkable(game,bot,foe):
			var pursuit := (gap+foe.velocity.limit_length(9.)*.12).slide(Vector3.UP)
			movement = (pursuit-pursuit.normalized()*1.61).limit_length(1.)
			brain.target = target
		elif i==2 and game._time<burst and gap.length()>6. and brain.hops>0 and brain.elapsed<1.85:
			movement = gap.cross(Vector3.UP).normalized()*.28*sin(game._time*5.)
		else:
			return false
	if movement!=Vector3.ZERO:
		var probe := bot.position+movement.normalized()*1.05
		if not game._ray(probe+Vector3.UP*.42,probe-Vector3.UP*.7):
			if i==1 and game._time>=retreat_until:
				return false
			movement = Vector3.ZERO
	bot.step(dt,movement,false,Vector3.ZERO,.0)
	return true
