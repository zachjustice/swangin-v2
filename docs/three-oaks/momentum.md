# Steering and transfers

Compare against `13c30bd` using [the shared replays](traversal.md). Run this extra sweep on both games with and without `--live`.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/momentum.gd -- --no-save
```

## Free flight

An intentional cut rotates horizontal speed. Pulling back blends into braking. At low speed ordinary acceleration takes over. Within 1.1 m of walkable ground the regular landing and strike brakes handle the stop. Holding jump, braking on the line or gliding uses the existing controls.

In [turn_sweep](../../tests/turn_sweep.gd), 114 trials covered 12, 18 and 25 m/s. Opponents parked and active gave the same results. Keyboard matched full stick. Every direction registered on the first tick. Neutral input kept all horizontal speed.

| Entry | Side heading after 12 ticks | Side speed (m/s) | Full reverse travel (m) | 60% reverse travel (m) |
| --- | --- | --- | --- | --- |
| 12 | 60° → 73° | 8.80 → 12 | 1.24 → 1.05 | 1.24 → 1.13 |
| 18 | 34° → 65° | 10.82 → 18 | 2.85 → 2.11 | 2.85 → 2.40 |
| 25 | 17° → 64° | 15.96 → 25 | 5.58 → 3.91 | 5.58 → 4.56 |

Across ±5°, 10° and 20° (36 attempts per strength), full stick kept 100% of speed at tick 12, up from 98.2%. At 60% raw stick, mean heading error fell from 4.02° to zero and mean speed retained rose from 49.7% to 62.3%. Sustained partial input still commands a lower speed. In [air_control](../../tests/air_control.gd) a half-strength correction from 25 m/s retains 18.25 m/s after 12 ticks and settles at 6 m/s by tick 36.

On a rise or descent, a small correction at cruising speed removes lateral drift without adding forward travel. To reproduce, use the low approaches from [sightlines](../../tests/sightlines.gd) at 18 m/s with 5.2 m/s drift. Tap W once, coast and hold W again until tick 43. From blue, −15° at 31 and −35° at 37 both land at 45. From yellow, +20° at 31 lands at 46. Each stays planted for 30 ticks. A 36-tick full side cut can travel up to 8 cm farther forward than before this landing adjustment.

[Steering](../../tests/steering.gd) repeats the yellow dash and starts a 5° gamepad correction at tick 44, descending at 3.15 m/s. After 12 ticks, 59%, 95%, 99.5%, 99.6% and full stick carry 17.25, 22.45, 23.78, 23.80 and 23.91 m/s respectively. All reach 5°. The same inputs with active bots give the same result.

For paired footage, `cut` releases a dash at tick 21 and holds D for 12 ticks at 25. It turned 19° at 15.14 m/s before. Now it turns 64° at 24 m/s and clears the limb before recasting at 55. In `stop`, S reverses travel after 22 ticks and 3.62 m, formerly 27 ticks and 5.13 m.

## Assisted forward casts

Each `LANE` run aligns the approach to the requested heading at 12, 18 or 25 m/s from both porches and the fork, varying yaw by 0°, ±5°, ±10° or ±20°. On a fresh Alt+W cast, ticks 0–12 select the grip without steering. Keep holding W and steering starts at +13, gently opposing the pull toward an offset grip. A sweep first checks that this steering clears the next 1.5 seconds. A turn, brake, reel or impact ends the assist.

Across 63 held casts, mean sideways deviation at tick 90 dropped from 3.36 to 2.85 m with parked opponents, 3.35 to 2.84 m with three bots. Forward travel rose by 0.10 m. Two collisions cleared and no new ones appeared. All 63 seven-tick taps matched. From blue at 18 m/s the grip sits 4.85 m off axis. Drift drops from 4.57 to 3.55 m. At 12 m/s the same correction would clip wood, so the original arc remains. Blue at −10°, 25 m/s still hits at tick 43 and finishes 10.34 m off course.

## Transfers and releases

A quick turn followed by a forward recast can put the new grip behind the climber. The line pays out up to 1.15 m as the pull takes effect. Gravity and curvature limit how much outward speed the pull can arrest. The initial tug handles any excess. Explicit side casts keep their immediate tug. A switch during payout splits the remaining outward correction over two steps without spending another impulse.

Each `SWITCH` run changes bearing on tick 24, 38, 52, 65, 81 or 96, or at 21 after dashing at 12. The sweep adds ±45° and ±90° to the lane angles. Four missed recasts kept the line and five contacted wood within 12 ticks in each mode on both builds. On the 222 unobstructed transfers, the largest single-tick turn fell from 42.51° to 20.18° in 3D. Mean speed entering, one tick later and 12 ticks later was 16.13, 16.39 and 16.86 m/s before, 16.13, 16.41 and 16.85 after.

For those transfers, the 95th percentile of the largest horizontal heading step fell from 21.05° to 18.55°. The worst remained 143.55° at the fork on tick 96. At that nearly vertical launch, horizontal speed started at 0.63 m/s against 11.85 m/s upward.

`LATE` follows each of the same transfers through tick 40. Across the 205 clear arcs the largest 3D turn fell from 42.51° to 29.44°. Another 36 switches turn ±90° on ticks 25, 28 or 31 after dashing at 12, tapping W for seven ticks or holding for 40. All 11 contacts matched. Peak turns differed by at most 0.01°. The yellow right turn at 28 stayed within 12.54° per tick throughout.

At the fork, turn right 90° and recast at 38. The first tick carries 13.48 of 14.05 m/s into the swing, formerly 12.19. The largest turn over 12 ticks falls from 42.51° to 5.22° in 3D and from 29.61° to 4.65° horizontally. Check the tighter turn and the slightly slower exit by hand (10.56 m/s at tick 12, formerly 11.07).

`--release` runs just nine `LEAVE` trials. Each matched approach lets go six ticks before, on or twelve ticks after the rise cue. All nine results matched between builds. At 18 m/s the three releases at 46, 52 and 64 carry 18.00, 16.44 and 13.54 m/s horizontally. Peak heights before contact or one second are 3.02, 4.15 and 5.82 m.

## Presentation references

Use [traversal](../../tests/traversal.gd) with `--trace` or `--capture`. Ticks start at zero.

- `crossing` switches at 86, releases at 197, plants on blue at 253, recenters at 317, releases at 523 and plants on yellow at 580.
- `lip` strikes at 8, jumps at 15, steers at 85, catches at 101 and stands at 139.
- `attack` scores at 339, releases at 473, dashes sideways at 476, passes wide at 490 and catches again at 500. One point, two dashes.
