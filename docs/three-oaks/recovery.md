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

Replace `--sweep` with `--nearby` to repeat the 208 taps at 9, 9.5, 9.75, 9.9, 10, 10.1, 10.25, 10.5 and 11 m/s. Stable landings rose at every speed, from 706 to 763 of 1,872 overall. The 80 gains came with 23 losses. Seven former landings became hangs, six exits, six falls and four slips. Resuming W at +110 recovered 11. A separate trial released the old inputs and cast high with Alt+F at +75, +90 or +105. All 138 attempts across both bot settings held the new rope through the next 90 ticks without a wall hit or KO.

## Human playtesting

Check how early releases feel. Of 82 former high exits at 10 m/s, 72 still clear and three now land. W at +1 for 25–30 ticks or +2 for 22 now crosses lower. At +2 for 21, the player lands but brushes wood for nine ticks. Holding W through the arc still clears all eight delays.

For sensitivity near the rim, try 9.75 m/s at +3 for 21 ticks and 10.5 m/s at +4 for 17–18 ticks. Check whether the changed arc gives enough warning to recast.

The `make check` replay guards two narrow landings at the lower start. At 10.30 m/s, press W at +4 for 16 ticks to plant at +67. At 10.75 m/s, press W at +2 for 18 ticks to plant at +62. In both cases one tick shorter lands and one tick longer overshoots.

It also covers partial and full stick, a held trigger and A, fast stops and run-throughs on both porches, dives, a trunk graze and a head-on catch.
