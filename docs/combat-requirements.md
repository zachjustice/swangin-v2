# Arena weapons and combat

One player and three bots fight through the canopy. A ranger can swing past a rival, turn and shoot backward, land running, start a reload and abandon it instantly to cast at the next anchor. Preserve the speed, steering and weight of that crossing throughout combat.

The two design rounds establish the rules below. Weapon names, individual weapon stats, timings, secondary bindings and edge cases are initial design choices for playtesting. These requirements describe intended behavior. They supersede the instant collision KO and opponent lock-on rules for armed Arena rounds.

<a id="match-and-survival"></a>

## Round and survival

- Spawn every ranger with 100 HP, both rifles, a sword and the automatic rifle drawn. **No health regeneration or healing during a life.** Respawn restores health, ammunition and energy. Ammo pickups are a future feature.
- At zero HP release the grapple, stop attacks, cancel pending actions and award exactly one KO. The final damaging opponent gets the KO. Resolve same-step hits in contact-time order, breaking exact ties by stable attacker ID. Ignore further damage to a defeated ranger. Credit falls to the last opponent to damage the victim within five seconds. Otherwise record an uncredited death. Other opponents who dealt at least 20 damage in the last ten seconds earn an assist.
- First to 20 KOs wins by default. Offer 5, 10, 20, 100 and unlimited play. Track KOs, deaths, assists, actual HP removed, current streak and best streak. Reset current streak on death.
- Respawn after three seconds at a safe available spawn, favoring distance and cover. Show the two-second spawn shield with a subtle outline. Starting an attack ends the spawn shield before resolving damage. If either ranger has a spawn shield, the collision bounces both rangers harmlessly.
- Preserve the faster ranger's existing speed advantage requirement of more than 0.5 m/s for a damaging ram. Use the faster ranger's speed at contact. Below 10 m/s deal zero, then interpolate between the values below. Cap at 90. Resolve once per contact and require separation before another ram. Keep collision deflection. Earning a KO with a weapon never slows the attacker.

| Speed (m/s) | 10 | 20 | 30 | 40+ |
|---|---:|---:|---:|---:|
| Damage | 15 | 35 | 60 | 90 |

## Arsenal

| Weapon | Role | Starting values |
|---|---|---|
| Automatic rifle | Versatile bursts and sustained fire | 600 rounds/min, 6 torso damage per bullet, 30 loaded plus 90 reserve |
| Laser rifle | Precise sustained tracking | 50 torso damage/s, 4 seconds of continuous fire on a full charge |
| Sword | Close passes and ambushes | 2.5 m maximum reach, 40 damage per light strike, 70 per heavy strike |

Both rifles use hitscan. Follow the animated skeleton with head, torso, arm and leg hitboxes. Apply 2×, 1×, 0.8× and 0.8× respectively to gun damage. Resolve the first surface hit once. Retain fractional damage. Sword and ram damage are fixed. Against a ranger at full health, uninterrupted torso hits earn a KO on rifle shot 17, 1.6 seconds after the first shot, or after 2 seconds of laser contact.

### Automatic rifle

- Hold fire for automatic fire. A tap fires one round. Allow both guns to fire standing, walking, sprinting, jumping, falling, diving or grappling, including during transitions. Stop immediately on release, empty magazine, switch or death. No free chambered round. Give a distinct empty click and reload prompt. Reload manually.
- Apply a quick rearward stock impulse into the shoulder, muzzle rise, small alternating lateral drift and matching weapon reticle and camera movement per shot. Sustained fire climbs predictably. Allow aim compensation. Ease back after release without undoing player input. Aiming tightens spread. Keep recoil and spread identical across movement states for the same aim mode.
- Reload in 1.8 seconds with rounds remaining or 2.3 seconds from empty. Show the support hand release and remove the magazine, retrieve and seat a fresh one, operate the bolt release when empty and return to the foregrip. Synchronize clicks with contact. Retain unused rounds.
- Allow reload while stationary, walking, running or sprinting on a supporting surface. Reject reload while airborne or grappling. A jump, loss of footing, grapple cast, switch, death or fire input cancels it immediately. Movement wins on the completion frame. Restore the previous magazine visually and allow firing any remaining rounds immediately. Require a fresh reload input after landing.
- Transfer ammunition only on completion. Move the smaller of missing magazine capacity and available reserve. Reject reload with a full magazine or zero reserve. At zero loaded and zero reserve show **Out of ammo** and keep the other weapons available. Switching never replenishes ammunition.

### Laser rifle

- Hold fire for an immediate continuous beam. Drain 25% charge per second even on misses. Recompute contact every simulation step and apply damage only for actual contact time. Stop on release, depletion, switch or death. Never apply recoil, aim drift, camera kick or spread.
- After 1 second without firing, recharge the laser at 25% per second, including while moving, airborne, grappling or holstered. Partial charges can fire immediately. Completely draining the cell locks firing until full, taking 5 seconds including the delay. Require a new trigger press after lockout. Switching preserves charge and cooldown.
- Show a bright narrow core, soft halo, moving contact spot and brief scorch on solid surfaces. Animate vents and charge indicators. Use distinct startup, sustained loop, low charge, shutdown and ready sounds. Keep the target visible through the effect.

### Sword

- Tap attack for alternating diagonal cuts. Each cut has 0.12 s windup, 0.14 s active and 0.24 s of attack recovery. Hold for 0.35 s to commit to a heavy sword strike from overhead with 0.2 s active and 0.45 s of attack recovery. Begin the ready pose on press. Releasing before the threshold starts the light cut. Show a clear shoulder lift before the heavy strike.
- Sweep the blade between poses, including travel during fast swings. Hit each opponent at most once per strike. End the damaging sweep on solid cover. A miss carries through naturally. A hit produces a short blade check and directional victim reaction.
- Hold guard between attacks to block sword hits in a 120° forward arc. Rear hits, rounds, beams and rams bypass guard. Allow attacks and guard in the air and on a grapple. Preserve travel velocity, with no automatic lunge or snap to target.

## Controls and aiming

The table shows current bindings. The planned [Zip](adr/0001-zip.md) will use `Q` and `Back + LB`, moving previous weapon to `G` on keyboard.

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Fire or slash | Left mouse | RT |
| Aim over shoulder or guard | Right mouse | LT |
| Grapple | F or mouse side button | LB |
| Reload | R | X |
| Rifle, laser, sword | 1, 2, 3 | D-pad left, up, right |
| Cycle | Wheel | Y |
| Previous weapon | Q | D-pad down |
| Jump | Space | A |
| Sprint or dash | Hold or tap Shift | Hold or tap left stick button |

- Preserve dash responsiveness on press when eligible. Keep reel, quick cast, dive, brake, free look and practice reset accessible. Move Q/E reeling to Z/E and practice reset to Backspace. Update quick-cast shortcuts so Q and R never trigger two actions. Resolve controller conflicts, migrate saved bindings, support rebinding and update prompts and tutorials.
- Allow independent grapple, aim and fire inputs together. Show the target anchor for the next cast with a marker separate from the weapon reticle. No opponent lock-on. Apply mild controller sensitivity slowdown near visible targets without snapping or tracking through cover.
- Use a centered weapon reticle in third person. Hold aim for a closer shoulder view with modest zoom. Keep steering responsive. Trace from camera to aim point, then from muzzle toward that point. Check from the body to the muzzle too, preventing a barrel pushed through cover from bypassing it. Show obstruction feedback at the actual impact point.
- **Trunks, woody branches and platforms stop bullets, beams and sword strikes. Leaves and soft foliage let all three through.** Apply this consistently to players and bots, even where camera collision differs. Foliage alone never triggers a solid impact.
- Allow weapon changes in every movement state. Take 0.4 s to stow and draw, showing both motions. Stop outgoing attacks, guard and reload immediately. Enable the incoming weapon when ready. Preserve ammo, energy and cooldowns. Show stowed weapons on secure mounts.

## Art, animation and sound acceptance

- Build original, detailed near-future equipment with distinct silhouettes, plausible scale, readable grips, weathered metal, polymer, fasteners and localized edge wear. Match the existing animal rangers and daylight forest. Inspect equipped and stowed assets up close and at chase-camera distance.
- Give the AR-pattern rifle a functional stock, sights, handguard, magazine, moving bolt and ejection port. Synchronize bolt cycling, one ejected casing, short muzzle flash, smoke and a sharp spatial report with each shot. Give the laser a broad emitter, visible energy cell and moving heat vents. Make the sword recognizable in silhouette with an oversized swept spine, bright beveled edge, offset guard and wrapped grip. Show its weight through hip rotation and follow-through.
- Mount the grapple on the harness to free both hands. Feet and legs follow travel. Eyes, head, spine and arms follow aim. Rotate the hips before reaching anatomical limits. Maintain believable stock, grip and hand contact through backward fire, swing reversals, reloads and landings. Keep the rope, weapons and limbs clear of each other.
- Show hit direction and location through shoulder recoil, torso twist, head movement, leg flinch and facial expression. Blend repeated beam hits into a sustained reaction. Preserve steering, velocity, aim control and grapple connection on ordinary hits. Give heavy strikes stronger poses without stun locking.
- Use brief directional blood spray, clothing marks and distinct hit sounds. Keep faces readable and avoid excessive gore. On death blend into a ragdoll with inherited velocity and directional impact impulse. A mid-swing death follows the release trajectory. A running death carries forward.
- Use wood splinters, metal sparks, temporary bullet holes and scorch marks appropriate to the surface. Mix spatial weapon reports, blade whooshes, guard clashes, reload sounds and impacts so players can still hear grapple cues.

## HUD and opponents

- Show persistent HP, equipped weapon, loaded and reserve rounds or charge and lockout, reload progress, weapon reticle, confirmed hits, headshots, incoming damage direction, KO credit and score. Distinguish low ammo, empty magazine and exhausted reserve. Clear canceled progress immediately.
- Give the three bots distinct preferences for pursuit with the sword, rifle bursts from cover and laser tracking on long crossings. All can switch, seek cover to reload and disengage. Vary reaction time and tracking skill. Enforce the same aim, obstruction, recoil, ammo, energy, movement and damage rules as the player.

## Release checks

1. Record the same crossing without attacking and then attacking with each weapon in daylight. Compare route, speed, steering, hand contact and readability at gameplay speed. Demonstrate shooting backward while attached to a different target, on mouse and controller.
2. Start at 7 loaded and 10 reserve. Interrupt each reload phase by jumping, casting, stepping off a deck and switching. Verify 7/10 every time and no automatic resume. Finish while sprinting and verify 17/0. Repeat from empty and test the final frame.
3. Verify rifle KO timing, shot count, recoil recovery and head and limb hits. Track a moving target with the laser at 30, 60 and 120 FPS. Verify equal damage over equal contact, zero kick, four-second depletion and five-second laser recharge even through swaps.
4. Repeat each attack through leaves, then through a branch, trunk and platform. Check a camera peeking over cover and a muzzle touching a wall. Verify no damage behind solid cover. Cross a target at 40 m/s with the sword and verify one hit per strike.
5. Verify no healing after a minute without damage. Check spawn shields, ram thresholds, assists, falls, simultaneous lethal hits, streak reset, respawn inventory and victory at the configured target.
6. Review close and chase views of shots, reloads, sword contact, flinches and deaths. Run a full four-ranger round with overlapping effects and verify 60 FPS on the project's gameplay benchmark setup.
