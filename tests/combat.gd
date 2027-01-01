extends SceneTree

const Canopy := preload("res://scripts/canopy.gd")
const Duel := Canopy.Duel
const Kit := Duel.Arsenal
const Weapon := Kit.Weapon
const Phase := Kit.Phase
const Cut := preload("res://scripts/explorer_cut.gd")
const DT := 1./60.
const START := Vector3(65,75,65)
var world: Canopy
var duel: Duel
var checks := 0
var failures := 0


func _initialize():
	_play.call_deferred()


func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _load(loaded: int) -> Kit:
	var kit := Kit.new()
	kit.loaded = loaded
	kit.reserve = 10
	kit.reload()
	return kit


func reloads():
	for loaded in [0,7]:
		var frames := 138 if loaded==0 else 108
		for frame in [1,19,32,49,61,80,94,frames-1]:
			for action in ["jump","leave","grapple","switch","fire","death"]:
				var kit := _load(loaded)
				for n in frame:
					kit.advance(DT,true)
				expect(kit.reload_left>.0 and kit.loaded==loaded and kit.reserve==10,"no early ammo transfer")
				match action:
					"switch": kit.select(1)
					"fire":
						kit.trigger(true)
						kit.trigger(false)
					"death": kit.stop()
					"grapple": kit.cancel_reload()
				kit.advance(DT,action not in ["jump","leave"])
				expect(kit.reload_left==.0 and kit.reserve==10,"cancel "+action+" on frame "+str(frame))
				var remaining := maxi(0,loaded-int(action=="fire"))
				for n in 145:
					kit.advance(DT,true)
				expect(kit.loaded==remaining and kit.reserve==10,"no auto resume "+action)
		var complete := _load(loaded)
		for n in frames:
			complete.advance(DT,true)
		expect(complete.loaded==loaded+10 and complete.reserve==0,"reload completes with retained rounds")
		expect(complete.cues.size()==(4 if loaded==0 else 3),"magazine and bolt contact sounds")
		complete.reload()
		complete.advance(DT,true)
		expect(complete.reload_left==.0,"no reserve")
	var full := Kit.new()
	full.reload()
	full.advance(DT,true)
	expect(full.reload_left==.0,"full magazine")
	var air := _load(7)
	air.advance(DT,false)
	air.advance(DT,true)
	expect(air.reload_left==.0,"airborne input not buffered")


func weapons():
	for hz in [30,60,120]:
		var dt: float = 1./hz
		var kit := Kit.new()
		kit.trigger(true)
		var torso := 100.
		for tick in hz*4:
			kit.advance(dt,false)
			if kit.fired:
				torso -= 6.
				if kit.rounds==17:
					expect(torso==-2. and is_equal_approx(tick*dt,1.6),"17 rounds at 600 RPM")
		expect(kit.loaded==0 and kit.rounds==30 and kit.cues.count("empty")==1,"exactly one magazine")
		kit.trigger(false)
		for n in hz:
			kit.advance(dt,true)
		expect(kit.recoil==Vector2.ZERO,"recoil recovery")
		kit.select(1)
		for n in roundi(hz*.4):
			kit.advance(dt,false)
		expect(kit.weapon==Weapon.LASER and kit.loaded==0,"switch preserves ammo")
		kit.trigger(true)
		var contact := .0
		for tick in hz*4:
			kit.advance(dt,false)
			contact += kit.beam_time
			if tick==hz*2-1:
				expect(is_equal_approx(50.*contact,100.),"two seconds torso laser at "+str(hz))
			expect(kit.recoil==Vector2.ZERO,"laser zero kick")
		expect(is_equal_approx(contact,4.) and kit.locked and not kit.beam,"depleted cell")
		for tick in hz*5:
			if tick==hz:
				kit.select(2)
			if tick==hz*4:
				kit.select(1)
			kit.advance(dt,false)
			if tick<hz*5-1:
				expect(kit.locked and kit.beam_time==.0,"lockout until full")
		expect(kit.charge==1. and not kit.locked and not kit.beam,"wait for trigger reset")
		kit.trigger(false)
		kit.trigger(true)
		kit.advance(dt,true)
		expect(kit.beam and kit.charge<1.,"fresh press")
		kit.trigger(false)
		kit.advance(dt,true)
		expect(not kit.beam,"immediate stop")
		kit.trigger(true)
		kit.advance(dt,false)
		expect(kit.beam,"partial restart")
	var sword := Kit.new()
	sword.select(2)
	for n in 24:
		sword.advance(DT,false)
	for signum in [1.,-1.]:
		sword.trigger(true)
		sword.trigger(false)
		sword.advance(.12,false)
		expect(sword.sword_phase==Phase.ACTIVE and sword.cut_sign==signum and not sword.heavy,"light windup")
		sword.advance(.14,false)
		expect(sword.sword_phase==Phase.RECOVERY,"light cut duration")
		sword.advance(.24,false)
		expect(sword.sword_phase==Phase.IDLE,"light recovery")
	sword.trigger(true)
	sword.advance(.349,false)
	expect(sword.sword_phase==Phase.READY,"lift before commitment")
	sword.advance(.001,false)
	expect(sword.heavy and sword.sword_phase==Phase.ACTIVE,"heavy threshold")
	sword.advance(.2,false)
	expect(sword.sword_phase==Phase.RECOVERY,"heavy active interval")
	sword.advance(.45,false)
	expect(sword.sword_phase==Phase.IDLE,"heavy recovery")


func _place():
	duel.begin(0,1,true,false)
	for i in 4:
		var a := duel.actors[i]
		a.position = START+Vector3.FORWARD*float(i*6)
		a.velocity = Vector3.ZERO
		a.protection = .0
	world.camera.position = duel.player.chest()+Vector3.BACK*2.
	world.camera.basis = Basis.IDENTITY
	duel.rigs = []


func _positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for a in duel.actors:
		result.append(a.chest())
	return result


func _hit(w: int,v: int,amount: float,time := .0,kind := "rifle",dir := Vector3.FORWARD):
	duel._events.append(Duel.Contact.new(w,v,time,amount,dir,duel.actors[v].chest(),"torso",kind))


func _move_shot(kit: Kit,dt: float):
	kit.advance(dt,false)
	duel._contacts(_positions())


func reload_order():
	var heard: Array[String] = []
	var sound := func(i: int,kind: String,_at: Vector3,_dir: Vector3):
		if i==0 and kind in Kit.RELOAD_CUES:
			heard.append(kind)
	duel.cue.connect(sound)
	for loaded in [7,0]:
		var duration := 1.8 if loaded else 2.3
		var contacts := Kit.RELOAD_TIMES.slice(0,3 if loaded else 4)
		contacts.append(duration)
		for index in contacts.size():
			for fraction in [.0,.25,.49999999,.5,.50000001,.75]:
				_place()
				var kit := duel._kit(0)
				kit.loaded = loaded
				kit.reserve = 10
				kit.reload()
				if fraction==.0:
					for tick in ceili(contacts[index]/DT)-1:
						kit.advance(DT,true)
				else:
					kit.advance(contacts[index]-DT*.5,true)
				kit.cues.clear()
				heard.clear()
				duel.player.grounded = true
				duel._supported[0] = true
				duel._step = DT
				duel._moving = true
				duel._shield.fill(.0)
				_hit(1,0,100.,fraction)
				duel._contacts(_positions())
				var completed: bool = fraction>.5 and index==contacts.size()-1
				var sound_due: bool = fraction>.5 and index<contacts.size()-1
				var label := "%d/10 at %.2f s, hit fraction %.8f"%[loaded,contacts[index],fraction]
				expect(duel.player.dead and kit.reload_left==.0,"lethal reload interruption "+label)
				expect(kit.loaded==loaded+int(completed)*10 and kit.reserve==int(not completed)*10,"ammo follows contact order "+label)
				expect(heard==([Kit.RELOAD_CUES[index]] if sound_due else []),"sound follows contact order "+label)
	duel.cue.disconnect(sound)


func delayed_score():
	for respawn in [false,true]:
		_place()
		_hit(0,1,22.,.01)
		_hit(2,0,100.,.1)
		duel._apply_contacts()
		duel._time += 3.2 if respawn else .25
		if respawn:
			duel._respawn(0)
		duel._events.append(Duel.Contact.new(4,1,.8,.0,Vector3.ZERO,duel.actors[1].chest(),"","fall"))
		duel._apply_contacts()
		expect(duel.scores[0]==1 and duel.chains[0]==0 and duel.best[0]==0,"credit a previous life's fall without starting a streak")
		if not respawn:
			duel._respawn(0)
		_hit(0,2,100.)
		duel._apply_contacts()
		expect(duel.scores[0]==2 and duel.chains[0]==1 and duel.best[0]==1,"first KO in a fresh life starts at one")


func scoring():
	_place()
	var runner := duel.actors[1] as Duel.Climber
	runner.hooked = true
	runner.swing_pivot = runner.chest()+Vector3.UP*7.
	runner.velocity = Vector3.RIGHT*18.
	runner.kit.trigger(true)
	duel.player.velocity = Vector3.FORWARD*30.
	_hit(2,1,100.,.6)
	_hit(3,1,24.8,.1)
	_hit(0,1,100.,.6)
	duel._apply_contacts()
	expect(duel.scores==[1,0,0,0] and duel.falls[1]==1 and duel.assists[3]==1,"stable order and assist")
	expect(is_equal_approx(duel.damage[0],75.2) and duel.damage[2]==.0,"actual hp only")
	expect(not runner.hooked and not runner.kit.wants_fire() and runner.velocity.x==18.,"death carries momentum and cancels actions")
	expect(duel.player.velocity==Vector3.FORWARD*30.,"weapon kill preserves attacker speed")
	expect(runner.death_left==3. and duel.chains[0]==1,"streak and respawn delay")
	duel._respawn(1)
	expect(runner.kit.hp==100. and runner.kit.loaded==30 and runner.kit.reserve==90 and runner.kit.charge==1. and runner.protection==2.,"respawn inventory")
	_hit(2,1,100.)
	duel._apply_contacts()
	expect(runner.kit.hp==100.,"spawn shield")
	_hit(1,0,20.)
	duel._apply_contacts()
	duel._time += 5.
	duel._eliminate(duel.player,duel._last_attacker(0))
	expect(duel.scores[1]==1 and duel.chains[0]==0 and duel.best[0]==1,"fall credit at five seconds")
	_place()
	_hit(2,1,19.99)
	_hit(0,1,25.)
	duel._apply_contacts()
	duel._time += 5.001
	duel._eliminate(runner,duel._last_attacker(1))
	expect(duel.scores==[0,0,0,0] and duel.assists==[1,0,0,0],"uncredited fall and assist threshold")
	_place()
	_hit(2,1,28.)
	duel._apply_contacts()
	for f in 3600:
		runner.kit.advance(DT,true)
		duel._time += DT
	expect(runner.kit.hp==72.,"no regeneration in sixty seconds")
	_hit(0,1,85.)
	duel._apply_contacts()
	expect(duel.assists[2]==0,"old damage expires")
	_place()
	_hit(1,0,100.)
	_hit(0,1,100.)
	duel._apply_contacts()
	expect(not duel.player.dead and runner.dead,"simultaneous lethal hits use stable ID")
	_place()
	duel._time = 7241.399396
	_hit(3,1,19.875)
	_hit(3,1,.125)
	duel._apply_contacts()
	duel._time += 5.
	expect(duel._last_attacker(1)==duel.actors[3],"retain five-second credit late in unlimited rounds")
	duel._time += 5.
	_hit(0,1,80.)
	duel._apply_contacts()
	expect(duel.assists[3]==1,"retain fractional damage at the ten-second boundary")


func limits():
	expect(Duel.DEFAULT_TARGET==20 and Duel.ROUND_TARGETS==[5,10,20,100,0],"default and available KO targets")
	for goal in Duel.ROUND_TARGETS:
		_place()
		duel.target = goal
		var finish: int = goal if goal>0 else 101
		duel.scores[2] = finish-2
		_hit(2,1,100.)
		duel._apply_contacts()
		expect(duel.state==Duel.ACTIVE and duel.winner<0,"stay in play before %d KOs"%finish)
		var laser := duel._kit(2)
		laser.select(Weapon.LASER)
		laser.advance(Kit.SWITCH_TIME,false)
		laser.trigger(true)
		laser.advance(DT,false)
		duel._emit_cues(2)
		_hit(2,3,100.,.1)
		_hit(2,0,100.,.2)
		duel._apply_contacts()
		if goal:
			expect(duel.state==Duel.SETTLE and duel.winner==2 and duel.scores[2]==goal and not duel.player.dead,
					"end on the decisive hit at %d KOs"%goal)
			expect(not laser.beam and laser.cues.is_empty(),"resolve final shutdown sound before the podium")
		else:
			expect(duel.state==Duel.ACTIVE and duel.winner<0 and duel.scores[2]==102 and laser.beam,"unlimited continues beyond 100")


func collisions():
	for row in [[9.99,.0],[10.,15.],[15.,25.],[20.,35.],[25.,47.5],[30.,60.],[35.,75.],[40.,90.],[42.,90.]]:
		expect(Duel.ram_damage(row[0])==row[1],"ram curve "+str(row[0]))
	for protected in [false,true]:
		_place()
		var a := duel.player
		var b := duel.actors[1]
		b.position = a.position+Vector3.FORWARD
		a.velocity = Vector3.FORWARD*30.
		a.protection = 1. if protected else .0
		duel._contacts(_positions())
		var remaining := 100. if protected else 40.
		expect(duel._kit(1).hp==remaining and b.velocity.z<.0,"contact and deflection")
		duel._time += 1.
		a.velocity = Vector3.FORWARD*30.
		b.velocity = Vector3.ZERO
		duel._contacts(_positions())
		expect(duel._kit(1).hp==remaining,"no repeat while overlapping")
		b.position.z -= 2.
		duel._contacts(_positions())
		b.position.z += 2.
		a.protection = .0
		a.velocity = Vector3.FORWARD*30.
		b.velocity = Vector3.FORWARD*29.5
		duel._contacts(_positions())
		expect(duel._kit(1).hp==remaining,"strict half metre advantage")
		b.position.z -= 2.
		duel._contacts(_positions())
		b.position.z += 2.
		a.velocity = Vector3.FORWARD*20.
		b.velocity = Vector3.ZERO
		duel._contacts(_positions())
		expect(duel._kit(1).hp==remaining-35.,"new ram after separation")
	_place()
	duel._step = DT
	duel.actors[1].position = START+Vector3(-.6,0,-1.1)
	duel.actors[2].position = START+Vector3(.6,0,-1.22)
	duel._kit(2).hp = 40.
	var previous := _positions()
	duel.player.velocity = Vector3.FORWARD*30.
	duel.player.position += duel.player.velocity*DT
	duel._contacts(previous)
	expect(duel._kit(1).hp==40. and absf(duel._kit(2).hp-5.184)<.001,"second ram uses the speed left after the first deflection")


func tracking():
	for hz in [30,60,120]:
		_place()
		var kit := duel._kit(0)
		kit.select(1)
		kit.advance(.4,false)
		kit.trigger(true)
		for tick in 2*hz:
			duel.actors[1].position.x = START.x+sin(float(tick)/hz)*4.
			world.camera.look_at(duel.actors[1].chest())
			_move_shot(kit,1./hz)
			if tick<2*hz-1:
				expect(not duel.actors[1].dead,"laser cannot kill early")
		expect(duel.actors[1].dead and duel.scores[0]==1 and is_equal_approx(duel.damage[0],100.),"moving beam timing "+str(hz))
	_place()
	var gun := duel._kit(0)
	gun.trigger(true)
	for f in 97:
		_move_shot(gun,DT)
		if f<96:
			expect(not duel.actors[1].dead,"rifle cannot kill early")
	expect(duel.actors[1].dead and gun.rounds==17 and duel.damage[0]==100.,"17 torso impacts")
	expect(duel._kit(2).hp==100.,"no penetration")
	_place()
	world.camera.position.y += .62
	gun = duel._kit(0)
	gun.trigger(true)
	_move_shot(gun,DT)
	expect(duel._kit(1).hp==88. and gun.headshot,"first surface headshot")


func crossing_beam():
	var reference := .0
	for hz in [30,60,120]:
		_place()
		var kit := duel._kit(0)
		var foe := duel.actors[1]
		var start := foe.position
		duel.actors[2].position.x += 12.
		duel.actors[3].position.x -= 12.
		kit.select(1)
		kit.advance(.4,false)
		kit.trigger(true)
		foe.position.x -= .7
		duel._step = 1./hz
		for n in int(hz/15):
			var old := _positions()
			foe.position.x = start.x-.7+(n+1)*40./hz
			kit.advance(duel._step,false)
			duel._contacts(old)
		var removed := 100.-duel._kit(1).hp
		print("Swept beam %d Hz at 40 m/s, %.5f HP"%[hz,removed])
		if hz==30:
			reference = removed
		expect(absf(removed-reference)<.00001 and absf(removed-.47)<.06,"equal contact during a fast transverse pass")
	_place()
	var gun := duel._kit(0)
	duel.actors[1].position = START+Vector3.BACK*1.4
	gun.trigger(true)
	_move_shot(gun,DT)
	expect(duel._kit(1).hp==100. and duel._kit(2).hp==94.,"ignore an enemy behind the shooter")
	_place()
	gun = duel._kit(0)
	gun.select(1)
	gun.trigger(true)
	gun.advance(.397,false)
	gun.advance(.011,false)
	expect(absf(gun.beam_time-.008)<.000001 and absf(gun.charge-.998)<.000001,"only drain the ready portion of a switch")


func blades():
	_place()
	duel.actors[1].position = START+Vector3.FORWARD*1.7
	duel.actors[2].position = START+Vector3(1.28,0,-1.53)
	duel._kit(2).aim_dir = Vector3.BACK
	duel._kit(2).guarding = true
	var attack := duel._kit(0)
	attack.select(2)
	attack.advance(.4,false)
	attack.trigger(true)
	attack.trigger(false)
	attack.advance(Kit.WINDUP_TIME,false)
	duel._contacts(_positions())
	expect(duel._guard_ahead(0)==-1,"nearby guard does not redirect an attack on another ranger")
	duel._kit(1).aim_dir = Vector3.BACK
	duel._kit(1).guarding = true
	expect(duel._guard_ahead(0)==1,"prepare for guard on the line of attack")
	for gap: float in [.16,.26]:
		_place()
		duel.actors[1].position = START+Vector3.FORWARD*1.5
		var edge := duel._kit(0)
		edge.select(2)
		edge.advance(.4,false)
		edge.trigger(true)
		edge.trigger(false)
		edge.advance(Kit.WINDUP_TIME,false)
		var hilt := duel.player.chest()+Vector3(0,.62+gap+.06,-.42)
		edge.blade = Transform3D(Basis.IDENTITY,hilt)*PackedVector3Array(Kit.EDGE)
		for tick in 2:
			edge.advance(DT,false)
			duel._contacts(_positions())
		expect(duel._kit(1).hp==(60. if gap<.2 else 100.),"glance along the curved edge at %.2f m"%gap)
	for guarded in [false,true]:
		_place()
		duel.player.position.x -= .34
		duel.actors[1].position = START+Vector3.FORWARD*2.
		var kit := duel._kit(0)
		kit.select(2)
		kit.advance(.4,false)
		kit.trigger(true)
		kit.trigger(false)
		kit.advance(.12,false)
		var victim := duel._kit(1)
		victim.aim_dir = Vector3.BACK
		victim.guarding = guarded
		var prior := _positions()
		duel.player.position.x += 40.*DT
		kit.advance(DT,false)
		duel._contacts(prior)
		duel._contacts(_positions())
		expect(victim.hp==(100. if guarded else 60.) and kit.struck.size()==1,"one swept blade contact at 40 m/s")
		if guarded:
			_hit(0,1,70.,.0,"sword",Vector3.BACK)
			duel._apply_contacts()
			expect(victim.hp==30.,"rear cut bypasses guard")
	_place()
	var rival := duel.actors[1]
	rival.position = START+Vector3.FORWARD*2.+Vector3.LEFT*.55
	var blade := duel._kit(0)
	blade.select(2)
	blade.advance(.4,false)
	blade.trigger(true)
	blade.trigger(false)
	blade.advance(.26-DT*.8,false)
	var strike := Cut.new()
	var miss := Cut.new()
	strike.follow(blade,DT)
	miss.follow(blade,DT)
	var previous := _positions()
	rival.position.x += .47
	blade.advance(DT,false)
	duel._contacts(previous)
	expect(blade.sword_phase==Phase.RECOVERY and duel._kit(1).hp==60.,"trailing edge connects on transition to recovery")
	blade.advance(DT,false)
	strike.follow(blade,DT)
	blade.check_left = .0
	miss.follow(blade,DT)
	expect(strike.angles.distance_to(miss.angles)>.035,"visible blade check after trailing contact")


func ordering():
	_place()
	var foe := duel.actors[1]
	foe.position = START+Vector3.FORWARD*2.+Vector3.LEFT*.4
	duel._step = DT
	var prior := _positions()
	var rifle := duel._kit(0)
	rifle.hp = 40.
	rifle.trigger(true)
	rifle.advance(DT,false)
	var blade := duel._kit(1)
	blade.hp = 6.
	blade.select(2)
	blade.advance(.4,false)
	blade.aim_dir = Vector3.BACK
	blade.trigger(true)
	blade.trigger(false)
	blade.advance(.12,false)
	blade.advance(DT,false)
	foe.position.x = START.x
	duel._contacts(prior)
	expect(duel.player.dead and blade.hp==6.,"a bullet cannot hit the future location of a swordsman")
	_place()
	duel._step = DT
	var guard := duel._kit(1)
	guard.select(2)
	guard.advance(.4,false)
	guard.aim_dir = Vector3.BACK
	guard.trigger(true)
	guard.trigger(false)
	guard.aim(true)
	guard.advance(.5-DT*.5,false)
	guard.advance(DT,false)
	_hit(0,1,40.,.25,"sword")
	_hit(0,1,40.,.75,"sword")
	duel._apply_contacts()
	expect(guard.guarding and guard.hp==60.,"guard starts only after recovery ends inside the tick")
	for shield in [.5,.75]:
		_place()
		duel._step = DT
		var beam := duel._kit(0)
		beam.select(1)
		beam.advance(.4,false)
		beam.trigger(true)
		foe.protection = DT*.5
		var victim := duel._kit(1)
		if shield>.5:
			foe.protection = 2.
			victim.select(1)
			victim.advance(.4-DT*shield,false)
			victim.trigger(true)
		victim.advance(DT,false)
		_move_shot(beam,DT)
		expect(absf(victim.hp-(100.-50.*DT*(1.-shield)))<.00001,"protect until timeout or first attack within a tick")
	_place()
	duel._active = true
	var sniper := duel._shooters[3]
	var kit := duel._kit(3)
	sniper.sight = Vector3.BACK
	duel.actors[2].position.x += 30.
	kit.charge = .0
	kit.locked = true
	for n in 40:
		duel._time += DT
		sniper.update(duel,3,DT)
		kit.advance(DT,false)
	expect(kit.locked and kit.rounds>0,"a bot can use its rifle while its laser recharges")


func sightlines():
	_place()
	var hero := duel.player
	var target := duel.actors[1]
	var kit := duel._kit(0)
	kit.aim(true)
	expect(duel.slowdown()<.85,"mild controller slowdown at a visible rival")
	world.camera.position.y += 1.4
	world.camera.look_at(target.chest())
	kit.muzzle = hero.chest()+Vector3.FORWARD*.75
	var body := _box(START+Vector3.FORWARD*.81+Vector3.UP*.65,Vector3(3.,1.3,.12))
	await physics_frame
	expect(duel.cover(world.camera.position,target.chest()).is_empty(),"camera sees over low cover")
	expect(duel.slowdown()==1.,"no assistance through cover")
	kit.trigger(true)
	_move_shot(kit,DT)
	expect(kit.obstructed and kit.impact.distance_to(kit.muzzle)<.01 and duel._kit(1).hp==100.,"muzzle touching low cover stops the round")
	kit.select(1)
	kit.advance(.4,false)
	_move_shot(kit,DT)
	expect(kit.obstructed and kit.impact.distance_to(kit.muzzle)<.01 and duel._kit(1).hp==100.,"muzzle touching low cover stops the beam")
	body.queue_free()


func approach():
	var post := _box(START+Vector3(.19,1.,-.79),Vector3(.26,3.,.1))
	_place()
	var runner := duel.player as Duel.Climber
	runner.process_mode = Node.PROCESS_MODE_ALWAYS
	duel.actors[1].position = START+Vector3(-.36,.0,-1.22)
	duel._step = DT
	await physics_frame
	var previous := _positions()
	runner.velocity = Vector3.FORWARD*30.
	runner._sweep()
	expect(runner.get_slide_collision_count()>0 and runner.velocity.length()<10.,"post reduces the speed after passing the rival")
	duel._contacts(previous)
	expect(duel._kit(1).hp==40.,"use the speed at first contact, before hitting the post")
	post.queue_free()


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = size
	collider.shape = slab
	body.add_child(collider)
	body.position = center
	root.add_child(body)
	return body


func safe_spawns():
	_place()
	var home := duel.actors[1].position
	var middle := duel.actors[2].position
	var far := middle+Vector3.RIGHT*10.
	var hidden := middle+Vector3.LEFT*9.
	var original := duel._grove.spawn_points
	var candidates: Array[Vector3] = [home,far,hidden]
	duel._grove.spawn_points = candidates
	duel._eliminate(duel.player,null)
	duel._respawn(0)
	expect(duel.player.position.distance_to(far)<.2,"prefer the distant clear spawn over an occupied home")
	var post := _box(middle+Vector3(-5.,1.,0.),Vector3(1.,3.,9.))
	await physics_frame
	duel._eliminate(duel.player,null)
	duel._respawn(0)
	expect(duel.player.position.distance_to(hidden)<.2,"favor a sheltered spawn at similar distance")
	duel._eliminate(duel.actors[3],null)
	duel._respawn(3)
	expect(duel.actors[3].position.distance_to(far)<.2,"a second respawn avoids the newly protected ranger")
	duel._grove.spawn_points = original
	post.queue_free()
	await physics_frame


func _track_in_flight():
	duel._time += DT
	duel._shooters[2].update(duel,2,DT)
	duel._kit(2).advance(DT,false)


func crossing_target():
	_place()
	duel._active = true
	duel.actors[1].protection = 10.
	duel.actors[3].protection = 10.
	duel.player.position = START+Vector3.FORWARD*40.
	var bot := duel.actors[2] as Duel.Climber
	bot.position = START
	var kit := bot.kit
	for tick in 72:
		_track_in_flight()
	expect(kit.weapon==Weapon.LASER and kit.beam,"choose the laser for a long crossing")
	var wall := _box(START+Vector3(0,1.5,-9),Vector3(4,3,.25))
	await physics_frame
	for tick in 24:
		_track_in_flight()
		expect(not kit.beam and kit.pending==Weapon.LASER,"cease fire without stowing for a brief occlusion")
	wall.queue_free()
	await physics_frame
	duel.player.position = START+Vector3.FORWARD*32.
	for tick in 32:
		_track_in_flight()
		expect(kit.switch_left==.0,"keep the laser through a short change of range")
	expect(kit.beam,"resume tracking after cover")
	duel.player.protection = 10.
	kit.loaded = 0
	kit.reserve = 0
	for tick in 88:
		_track_in_flight()
	expect(kit.pending==Weapon.LASER,"do not return to a depleted rifle after losing the target")


func cover_bursts():
	_place()
	var floor_body := _box(START+Vector3.DOWN*.5,Vector3(9.,1.,9.))
	var wall := _box(START+Vector3(1.58,1.5,-1.55),Vector3(1.76,3.,.25))
	duel._active = true
	duel.actors[1].protection = 10.
	duel.actors[3].protection = 10.
	duel.player.position = START+Vector3.FORWARD*10.
	var bot := duel.actors[2] as Duel.Climber
	var mind := duel._shooters[2]
	var kit := bot.kit
	bot.position = START+Vector3.UP*.01
	bot.process_mode = Node.PROCESS_MODE_ALWAYS
	var behind := 0
	var returned := false
	await physics_frame
	for n in 135:
		duel._time += DT
		mind.update(duel,2,DT)
		if not mind.hold(duel,2,DT):
			bot.step(DT,Vector3.ZERO,false,Vector3.ZERO,.0)
		kit.advance(DT,bot.grounded)
		var eye := duel.player.chest()+Vector3.UP*.32
		if duel.cover(eye,bot.chest()) and duel.cover(eye,bot.chest()+Vector3.UP*.52):
			behind += 1
			expect(not kit.fired,"rifle specialist holds fire behind cover")
		elif behind>0 and kit.fired:
			returned = true
	print("Rifle bot fired ",kit.rounds," rounds and spent ",behind," ticks behind cover")
	expect(behind>4 and returned and kit.rounds>=5,"duck behind a solid post between bursts and return to fire")
	bot.process_mode = Node.PROCESS_MODE_INHERIT
	floor_body.queue_free()
	wall.queue_free()
	await physics_frame


func barriers():
	var body := _box(START,Vector3(3.,4.,.11))
	for layer in [0,4,8,1]:
		for depth in [.4,1.4]:
			body.position = START+Vector3.FORWARD*depth+Vector3.UP
			body.collision_layer = layer
			await physics_frame
			for weapon in 3:
				_place()
				var kit := duel._kit(0)
				duel.actors[1].position.z = START.z-2.
				kit.select(weapon)
				kit.advance(.4,false)
				kit.trigger(true)
				if weapon==2:
					kit.trigger(false)
					kit.advance(Kit.WINDUP_TIME,false)
					duel._kit(1).guarding = true
					duel._kit(1).aim_dir = Vector3.BACK
					duel._contacts(_positions())
					expect((duel._guard_ahead(0)==1)==(layer==0),"no visible guard through solid cover")
					duel._kit(1).guarding = false
				_move_shot(kit,DT)
				expect((duel._kit(1).hp<100.)==(layer==0),"cover %d weapon %d depth %.1f"%[layer,weapon,depth])
				if weapon!=2 and layer!=0:
					expect(kit.contact and kit.impact.z>body.position.z,"visible obstruction at first surface")
	body.queue_free()
	await physics_frame


func _play():
	reloads()
	weapons()
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.arena.practice = false
	duel = world.session
	world.process_mode = Node.PROCESS_MODE_DISABLED
	reload_order()
	delayed_score()
	scoring()
	limits()
	collisions()
	tracking()
	crossing_beam()
	blades()
	ordering()
	await sightlines()
	await barriers()
	await safe_spawns()
	await crossing_target()
	await cover_bursts()
	await approach()
	print("Armed Arena  %d checks  %d failures"%[checks,failures])
	quit(int(failures!=0))
