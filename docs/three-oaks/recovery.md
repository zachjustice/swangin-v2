# Returning to a low bough

After a rope impact, jump and steer back. When the capsule starts under a lip, it checks about half a metre ahead at running speed. A glancing return to the wood redirects the rise along the surface. The turn adds neither speed nor lift. Coasting, head-on impacts and steering in open air keep their usual response.

A climber hanging under a rounded rim can lean out 16 cm before pulling up. The capsule must clear each sweep. Rails and roofs still block the climb.

On a slow, neutral landing, the capsule can slide off a steep bough within one tick. If the slide loses support and the path back is clear, the climber stops at the first walkable bark contact. At a seam, any walkable face in that contact can support the player. The next neutral step brakes downhill drift. A held line allows this stop only when it stays slack by a full tick at top speed, with no steering or reeling. Steering takes effect immediately. Strike speed and fast landing controls stay unchanged.

## Repeat the comparison

Run `make import`, then the command below with and without `--live` (three active bots, player spawn protection off). For the baseline, use game revision `b76b6bc` with the same [climbing](../../tests/climbing.gd) and [recovery](../../tests/recovery.gd) scripts. Append `--unit-scale` on that build only. Repeated starts on the old build could change capsule size slightly after a turn. This option restores its fresh size before each attempt. The new game resets the player's orientation and scale at spawn. Bot spawns are unchanged.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/recovery.gd -- --no-save --sweep
```

Seed 17, camera facing west, air jump spent. Hold the cast and press Space six ticks after contact. Hold W from before impact or start it 0–75 ticks after jumping. Release W and Space on touchdown, so the release tick can differ between versions. For lower starts at +45 or later, release both after 42 ticks of W, even on blocked climbs.

Each row covers 77 attempts with rivals parked. A landing requires 30 more ticks of footing. An exit passes the far edge above the bough. A descent unresolved after 180 ticks counts as a fall.

| Start | Direct landing | Catch and mantle before | Catch and mantle after | Other outcomes after |
| --- | --- | --- | --- | --- |
| Bough | 47–66 | 67–75 | 67–75 | 41 exits, 7 falls |
| 1.5 m lower | 33–44 | 45–65 | 45–74 | 26 exits, 9 falls |
| Yellow porch | 23–64 | 65–75 | 65–75 | 24 still hanging |

At the lower start, W at +70 used to leave the player hanging. Now they stand by tick 125. At +75 the edge is still out of reach. With rivals active, five upper-bough arrivals (+67–71) lost footing in both versions. The other outcomes matched.

## Fixed-input controls

Append `--fixed` to the sweep to keep pressing through touchdown. Release W and jump 42 ticks after starting forward, or at jump +41 for W already held before impact. For short taps, release only W after the specified duration. The retry holds W from +110 through +133, matching the original mantle. Keeping W down longer can run off the far edge.

At the lower start, the fixed hold runs off at +33–44 in both builds. The continuous window for a stable mantle grows from +45–65 to +45–74. All 21 prior successes hold with bots parked and active. At +75 the player still misses.

Replace `--sweep` with `--stick` to repeat 213 fixed-input trials using the right trigger, A and raw forward deflections of 60%, 80% and 100%. In the output, tap length 0 selects the 42-tick release. A value of 180 means hold through the end of the trial. Add `--live` to either comparison for three rivals.

Stable results out of 71 at each deflection went from 47 to 49, 32 to 40 and 28 to 36. Both bot settings retained all 107 prior successes.

## Steering checks

- On the lower approach, W at +0 through +6 caused 25 extra contact ticks in seven attempts. All seven now pass cleanly. Horizontal reversal takes 8–12 ticks after jumping, previously 8–13.
- At 12, 18 and 25 m/s, vary heading by 0°, ±5°, ±10° and ±20° and start W at +1 or +3. All 42 pass over the branch in both versions. Additional impacts fell from 10/42 to 0/42. Turning at +1 takes 4–5 ticks after input except at 12 m/s, −20°, where it takes 9.
- At 10 m/s, start W at +0 through +7 and release it after 5–30 ticks. Across 208 taps, stable landings rose from 79 to 89. All original landings held. Repeat impacts fell from 173 attempts to seven (625 extra contact ticks to 15). Of 22 former hangs, four now land and 18 still hang. Resuming W at +110 improved stable landings from 17 to 22.

Replace `--sweep` with `--nearby` to repeat the 208 taps at 9, 9.5, 9.75, 9.9, 10, 10.1, 10.25, 10.5 and 11 m/s. Stable landings rose at every sampled speed, from 706 to 766 of 1,872 in each bot setting. There were 80 gains and 20 losses. Six former landings became hangs, six exits, six falls and two slips. All 271 old landings that also worked with taps up to three ticks shorter or longer still landed at the original duration.

On the 20 lost landings, resuming W at +110 for 24 ticks recovered eight. A separate trial released the old inputs and cast high with Alt+F at +75, +90 or +105. All 120 attempts across both bot settings held the new rope through the next 90 ticks without a wall hit or KO. These are escapes. They do not count as landings.

For a close comparison, start W at +2 and hold for 12 ticks. At 9.75 m/s, a second walkable face now lets the player stand at +61. At 9.90 m/s the player catches by hand. See the [glance and retry clips](traversal.md) for the same input with and without a second press.

## Timing at the rim

The full landing chart in the morning report uses `64178bd`. It repeats those 208 taps at 41 speeds from 9 to 11 m/s in 0.05 m/s steps. The two rival settings gave identical outcomes. Count each setting separately.

| Result per 8,528 attempts | Original | Updated |
| --- | ---: | ---: |
| Stable landing | 3,247 | 3,469 |
| Hand catch | 833 | 784 |
| High exit | 3,338 | 3,210 |
| Slip | 39 | 48 |
| Fall or unresolved descent | 1,071 | 1,017 |
| Any repeat impact | 6,527 | 933 |

The last row overlaps the others. There were 365 new landings and 143 losses. Of the losses, 49 caught the edge, 56 exited high, four slipped and 34 fell. At the same speed and start, changing the press by one tick recovered 101, two ticks recovered 32 and three ticks recovered ten.

**If the hands catch, steer a little longer on the next try.** This worked on all 49 changed hand catches. In 22 of them a shorter press also worked. The other 94 losses all needed an earlier release.

**To save the same attempt**, try W again. The 49 hand catches and all four slips left the player hanging at +110. Pressing W for 24 ticks then finished on foot in all 53. On separate runs of all 143 misses, Alt+F at +75, +90 or +105 kept the player on a rope for 90 more ticks without a wall hit or knockout.

All 1,249 taps that once landed with up to three ticks of leeway on either side still land at the original duration. Of those, 154 lost some leeway. Another 317 gained the full margin. Successful durations split into two or more ranges at 77 of 328 speed and start combinations, up from 25. At 9.25 m/s the landing count fell from 83 to 82.

## Recovering below the branch

If your hands catch the rim, press forward again to climb. If you pass underneath, let go and cast high with Alt+F. On a controller, click the right stick to look up. Release RT and A, then press RT again to catch. Hold LB to reel in.

For the controller replay, hold RT and jump with A. Push forward at +1 for 25 ticks. Click the stick at +90, release RT and A at +94 and cast again at +104. Both attempts keep the same grip. With RT alone the player swings below the porch. With LB held as well the player climbs above it. The check ends in the air.

Across the full chart, 165 former high exits became slips or falls per bot setting. A high exit measures clearance. After 210 ticks of coasting, none of those original runs stood on wood. Now 14 stand and 151 still miss. In separate retries on those 151, casting high at +90 or +180 on the keyboard or reeling in with the controller brought the player above deck height every time. Each grip lasted 90 more ticks without a wall hit or knockout.

## Human playtesting

Check how early releases feel. Of 82 former high exits at 10 m/s, 72 still clear and three now land. W at +1 for 25–30 ticks or +2 for 22 now crosses lower. These seven count as falls if the player keeps coasting. At +2 for 21, the player lands but brushes wood for nine ticks. Holding W through the arc still clears all eight delays.

For sensitivity near the rim, try 9.75 m/s at +3 for 21 ticks and 10.5 m/s at +4 for 17–18 ticks. Check whether the changed arc gives enough warning to recast.

The `make check` replay guards two narrow landings at the lower start. At 10.30 m/s, press W at +4 for 16 ticks to plant at +67. At 10.75 m/s, press W at +2 for 18 ticks to plant at +62. In both cases one tick shorter lands and one tick longer overshoots.

It also covers partial and full stick, a held trigger and A, fast stops and run-throughs on both porches, dives, a trunk graze and a head-on catch.
