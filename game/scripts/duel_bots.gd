extends RefCounted

const Arena := preload("res://scripts/duel_aim.gd")
const ACTIVE := Arena.ACTIVE
const Actor := Arena.Actor
const Brain := Arena.Brain
const Climber := Arena.Climber
const LANDING_REACH := 31.


static func _attack(game: Arena, index: int,brain: Brain):
	if brain.target==0:
		brain.rush_until = game._time+.49
	game.dashed.emit(index)


static func _unopposed_on_perch(game: Arena, i: int) -> bool:
	var hero := game.player
	if (game.nearest_pad<game._grove.start_count() or not hero.grounded or hero.dead
			or hero.position.y< -6. or hero.protection>.0):
		return false
	for j in range(1,game.actors.size()):
		if j!=i and not game.actors[j].dead and game._brains[j].target==0:
			return false
	return true


static func _quarry(game: Arena, i: int) -> int:
	if _unopposed_on_perch(game,i) or (i==1 and not game.player.dead and game.nearest_pad>=game._grove.start_count()):
		return 0
	var seeker := game.actors[i]
	var best := INF
	var picked := -1
	for j in game.actors.size():
		var target_runner := game.actors[j]
		if i==j or target_runner.dead or target_runner.position.y < -6.:
			continue
		if game.elapsed<1.5 and i>=2 and j>=2 and game._brains[i].hops==0:
			continue
		var value := seeker.position.distance_to(target_runner.position)
		if target_runner.protection>.0:
			value += 13.
		if j==0:
			value -= [0.,4.,5.5][game.difficulty]
		if game.difficulty==2:
			for k in range(1,game.actors.size()):
				if k!=i and not game.actors[k].dead and game._brains[k].flying and game._brains[k].target==j:
					value += 7.
		if game.scores[j]>game.scores[i]:
			value -= 2.
		value += game.bot_random.randf_range(-1.4,1.4)
		if value<best:
			best = value
			picked = j
	return picked


static func _choose_landing(game: Arena, i: int, brain: Brain):
	var runner := game.actors[i]
	var best := INF
	var chase := game._grove.spawn_points[0]
	if brain.target >= 0:
		var foe := game.actors[brain.target]
		chase = foe.position+foe.velocity.limit_length(12.)*.35
	var index := game._nearest(runner.position)
	var starts := game._grove.start_count()
	var count := game._grove.spawn_points.size()
	if index<starts and game._nearest(chase)<starts:
		count = starts
	for j in count:
		if j==index:
			continue
		var dest := game._grove.spawn_points[j]
		var dist := runner.position.distance_to(dest)
		if dist>LANDING_REACH:
			continue
		var short := maxf(0.,12.-dist)
		var value := dest.distance_to(chase)+dist*.19+short+game.bot_random.randf_range(.0,4.)
		if value<best:
			best = value
			brain.pad = j
	if best==INF:
		brain.pad = index
	var d := game._grove.spawn_points[brain.pad]
	brain.goal = d+(chase-d).limit_length(1.15)*Vector3(1,0,1)
	brain.goal += Vector3(game.bot_random.randf_range(-.5,.5),0,game.bot_random.randf_range(-.5,.5))


static func _jump_to(game: Arena, i: int, brain: Brain):
	var runner := game.actors[i] as Climber
	brain.hops += 1
	brain.flying = true
	brain.elapsed = 0.
	brain.interception = false
	_choose_landing(game,i,brain)
	if game._time>=game._next_intercept and brain.target>=0:
		var foe := game.actors[brain.target]
		var crossing := foe.position+foe.velocity.limit_length(17.)*.48
		if (not foe.grounded and foe.protection<.24 and runner.position.distance_to(crossing)<29.
				and game._cast_towards(runner,brain,crossing,false)):
			brain.interception = true
			game._next_intercept = game._time+2.25
			return
	game._cast_towards(runner,brain,brain.goal,false)


static func _dive(game: Arena, i: int, brain: Brain, bot: Climber, dt: float) -> bool:
	if brain.dive.is_finite():
		brain.charge = maxf(.0,brain.charge-dt)
		bot.warn = clampf(1.-brain.charge/brain.period,.01,1.)
		var goal := brain.dive-bot.position
		var strike := Vector3.ZERO
		if brain.charge<=.0 or game.actors[brain.target].dead:
			var eta := clampf(goal.length()/(bot.run_speed*2.),.03,.41)
			var lead := goal-bot.velocity.limit_length(14.)*eta
			lead.y += .5*Actor.GRAVITY*eta*eta
			var flat := Vector2(lead.x,lead.z).length()
			lead.y = clampf(lead.y,-.52*flat if not bot.grounded else .0,.51*flat)
			if not game.actors[brain.target].dead and lead.dot(goal)>.0 and goal.length()<13.:
				strike = lead.normalized()
				_attack(game,i,brain)
			brain.charge = .0
			brain.dive = Vector3.INF
			brain.last_attack = game._time
		bot.step(dt,Vector3.ZERO,false,strike,.0)
		return true
	if (not brain.flying or brain.interception or brain.elapsed<.26 or bot.grounded
			or bot.dash_cooldown>.0 or bot.protection>.34 or game._time<game._next_charge
			or game._time-brain.last_attack<1.84 or bot.velocity.y< -6.):
		return false
	var foe := game.actors[brain.target] if brain.target>=0 else null
	if not foe or foe.dead or foe.protection>.28 or not foe.grounded:
		return false
	var gap := foe.position-bot.position
	var radius := gap.length()
	if radius<6.4 or radius>14.8 or gap.dot(bot.velocity)<.0:
		return false
	var delay := .36
	var dive := foe.position+foe.velocity.limit_length(6.)*.36
	var away := dive-bot.position-bot.velocity*delay
	away.y += .5*Actor.GRAVITY*delay*delay
	if absf(away.y)>4.1 or away.length()>11.8 or game._ray(bot.chest(),foe.chest()):
		return false
	brain.charge = delay
	brain.period = delay
	brain.dive = dive
	bot.let_go()
	bot.warn = .01
	game._next_charge = game._time+.51
	if brain.target==0:
		game.warning.emit(i)
	bot.step(dt,Vector3.ZERO,false,Vector3.ZERO,.0)
	return true


static func pilot(game: Arena, i: int, dt: float) -> void:
	var bot := game.actors[i] as Climber
	var brain := game._brains[i]
	if not game._active or game.state!=ACTIVE or game._grove.practice:
		bot.step(dt,Vector3.ZERO,false,Vector3.ZERO,0.)
		return
	var wish := Vector3.ZERO
	var dash := Vector3.ZERO
	var jump := false
	var reel := 0.
	brain.elapsed += dt
	bot.warn = 0.
	if game.difficulty==2 and _dive(game,i,brain,bot,dt):
		return
	if brain.flying and bot.grounded and brain.elapsed>.26:
		bot.let_go()
		brain.flying = false
		brain.interception = false
		brain.wait = game.bot_random.randf_range(.24,.76)
		brain.elapsed = 0.
	if not brain.flying:
		brain.wait -= dt
		if brain.charge>0.:
			brain.charge = maxf(.0,brain.charge-dt)
			bot.warn = clampf(1.-brain.charge/brain.period,.01,1.)
			var line := brain.goal-bot.position
			line.y = 0.
			bot.rotation.y = lerp_angle(bot.rotation.y,atan2(-line.x,-line.z),1.-exp(-14.*dt))
			if brain.charge==.0:
				dash = line.normalized()
				_attack(game,i,brain)
				brain.last_attack = game._time
				brain.wait = .4
		elif not bot.grounded and bot.air_time>.21:
			brain.flying = true
			brain.elapsed = .0
			brain.pad = game._nearest(bot.position+bot.velocity*.43)
			brain.goal = game._grove.spawn_points[brain.pad]
		elif brain.wait<=.0 and bot.grounded:
			brain.target = _quarry(game,i)
			var within := false
			if brain.target >= 0:
				var foe := game.actors[brain.target]
				var gap := foe.position-bot.position
				within = (gap.length()<10.5 and absf(gap.y)<2.6 and foe.protection<.24 and
						game._ray(bot.chest(),foe.chest()).is_empty())
				if within and game._time-brain.last_attack>1.84 and game._time>=game._next_charge:
					brain.goal = foe.position+foe.velocity.limit_length(6.)*.155
					brain.period = [1.,.69,.46][game.difficulty]
					brain.charge = brain.period
					bot.warn = .01
					game._next_charge = game._time+.45
					if brain.target==0:
						game.warning.emit(i)
				elif within:
					brain.wait = .14
					wish = gap.cross(Vector3.UP).normalized()
			if not within and i==1 and brain.hops==0 and game.elapsed<[4.1,3.12,1.75][game.difficulty]:
				brain.wait = .073
				if brain.target>=0:
					var line := game.actors[brain.target].position-bot.position
					bot.rotation.y = lerp_angle(bot.rotation.y,atan2(-line.x,-line.z),.3)
			elif not within:
				jump = true
				_jump_to(game,i,brain)
		elif bot.grounded:
			var home := game._grove.spawn_points[game._nearest(bot.position)]
			if bot.position.distance_to(home)>2.4:
				wish = (home-bot.position).normalized()
	if brain.flying:
		if brain.interception:
			if brain.target<0 or game.actors[brain.target].dead:
				brain.target = _quarry(game,i)
			if brain.elapsed<1.56 and brain.target>=0 and bot.hooked:
				var quarry := game.actors[brain.target]
				var toward := quarry.position+quarry.velocity*.32-bot.position
				wish = (toward*Vector3(1,0,1)).normalized()
				bot.step(dt,wish,jump,Vector3.ZERO,-.12)
				return
			bot.let_go()
			brain.interception = false
			brain.pad = game._nearest(bot.position+bot.velocity*.61)
			brain.goal = game._grove.spawn_points[brain.pad]
			brain.elapsed = 0.
		var gap := (brain.goal-bot.position)*Vector3(1,0,1)
		var height := bot.position.y-brain.goal.y
		var lead := gap - bot.velocity*Vector3(.22,0,.22)
		wish = lead.limit_length(1.)
		if bot.hooked:
			reel = -1. if height<-.45 and bot.velocity.y<3. else .0
			var rise := (bot.velocity.y + sqrt(maxf(0.,bot.velocity.y**2+2.*Actor.GRAVITY*height)))/Actor.GRAVITY
			var landing := gap-bot.velocity.slide(Vector3.UP)*rise
			if ((height>.42 and (landing.length()<4.2 or gap.length()<3.6)) or
					bot.hang_time>2.18 or bot.rope_length<1.7):
				bot.let_go()
				brain.next_cast = game._time+.24
		if not bot.hooked and height<-.7 and game._time>=brain.next_cast and brain.elapsed<5.:
			game._cast_towards(bot,brain,brain.goal,true)
		if (not bot.hooked and bot.dash_cooldown==0. and brain.elapsed>.46 and
				gap.length()>5.4 and bot.velocity.y<.0 and height<1.3 and game._clear_to_dash(bot,gap.normalized())):
			dash = gap.normalized()
			game.dashed.emit(i)
	bot.step(dt,wish,jump,dash,reel)
