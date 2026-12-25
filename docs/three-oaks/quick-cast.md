# Quick Cast route comparison · #2

Godot 4.8, 60 Hz, `b76b6bc` → `39323c0`, before later movement changes. Each run covered 348 casts across the yellow porch, blue porch and fork. The two empty fork recasts (−20°, ticks 81 and 96) kept the rope and are excluded from the 346 connected routes. A block is a first contact with unwalkable wood before or on the first release cue, within 90 ticks. Counting **all** unwalkable first contacts, including those after the cue, gave 55 → 17 in each run. All nine walkable contacts still occurred. No new contacts or lost catches appeared.

| Opponents | Blocks | Mean progress at 90 ticks | Mean absolute cross-track error |
| --- | ---: | ---: | ---: |
| Parked | 51 → 13 | 17.76 → 18.14 m | 3.65 → 3.40 m |
| Three active, seed 16 | 51 → 13 | 17.71 → 18.10 m | 3.64 → 3.40 m |

Both sets had the same block counts. Across 0°, ±5°, ±10° and ±20°, controlled forward approaches at 12, 18 and 25 m/s improved from 19/63 to 0/63. Directional taps improved from 6/126 to 1/126, transfers from 11/124 to 6/124, dash transfers from 15/21 to 6/21. All 12 extra holds (3, 12, 15, 36 ticks) stayed clear. A late fork recast at tick 81 still hit wood 11 ticks later. Blue Alt+A at +20° still went 16.28 m sideways relative to the request, the worst deviation.

## Replay

After `make import`, use the same [input script](../../tests/quick_cast.gd) on both revisions. Supply its absolute path to `--script` on the baseline. Add `--live` for three active bots.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/quick_cast.gd -- --no-save --sweep
```

From yellow, aim down −Z with auto-pan off. Hold Alt+W, press Shift at tick 12, lift W at 19, turn right 20° and tap W at 21 for seven ticks, keeping Alt held. At 24.50 m/s the old grip hit wood 36 ticks after switching. The new arc reached its release cue after 25 ticks. Isolated progress rose from 13.83 to 18.46 m and cross-track error fell from 6.52 to 1.24 m.

Repeat from the fork, turning **left** 20°. The old grip hit a wall at tick 59. Replacements must clear the full 90 ticks or meet walkable ground. The held swing now advances 30.94 m with 0.62 m drift, clear even when releasing at the cue (tick 54).

Omit `--sweep` to check adjacent headings. At 15°, `a621971` cleared the wall but swung 10.41 m sideways in 19.02 m of progress. Testing bark directly on the requested bearing brings that to 1.07 m in 32.55 m. From 10° through 20° in one-degree steps, all eleven held routes cleared and adjacent endpoints stayed within 4 m horizontally.

Timing and the available branches still matter. From 9° to 10° the catch moves to higher wood, increasing travel from 23.66 to 34.44 m with drift below 3 m. At 14°–16°, transfers at ticks 18 and 21 cleared. Waiting until tick 24 gave a cue 22 ticks later and a wall hit 44 ticks after recasting. On a 20° fork start at 18 m/s, holding clears the wall but releasing at tick 49 hits it at 80.

Replacing `--sweep` with `--cost` alternates Q/E every tick. All 192 switches succeeded in each of three runs per revision. On an Apple M4 on AC power with other tests stopped, median run p95 for a whole headless switch frame rose from 1.69 to 2.65 ms (`b76b6bc` to `56fbec3`). The slowest frames took 1.80 and 2.94 ms. Only assisted directional presses run the extra checks. See the [rendered match timings](morning.md#frame-timing).

## Side transfers

Replace `--sweep` with `--sides` for 840 additional transfers. From each station, cast forward and turn by 0°, ±5°, ±10° or ±20°. Lift W two ticks before tapping A, D, Q or E for seven ticks. Recast at 24, 38, 52, 65 or 81, or dash at 12 and recast at 18, 21, 24, 25 or 28. Compare first contact through 90 ticks with the same script on `13c30bd`, the revision before transfer tuning.

The short test includes seven side transfers to walkable wood. On yellow, turn 10° or 20° left and recast with A at tick 81. Both need 30 more ticks of continuous footing after contact. The [paired replays](traversal.md) `shelf` and `outer` show why a walkable contact alone is a weaker test.

Keeping the rope attached through contact, neither build stood for half a second on any of the nine walkable touches in the main sweep. The wider side test kept two such landings on both builds, out of 90 walkable touches with rivals parked and 89 with rivals active. Release timing still matters.

## Interrupting a turn after #5

Hold Alt+W, lift W two ticks before turning and tap W on the turn. From the fork, turn right 90° at tick 38 and tap E four or eight ticks later. From yellow, turn left 90° at 45 and tap W two or four ticks later. All four hit walls at 69–80 ticks on `199fadc`. All four clear on `7bbf249`. The short test also guards the fork E at 12 and the yellow Q at eight, where a wider grip must leave a clear direct cast alone.

For a wider comparison, add yellow right turns at 25 and 28 after dashing at 12. Interrupt all four turns with W, Q or E after each delay of 1–14 ticks. Across 168 attempts with parked bots, first contacts through 90 ticks fell from 72 to 48 with no new contacts. The earlier `13c30bd` missed two fork Q casts that now connect. Of the 166 shared catches, 59 had contacts then. Two clear routes on that build now touch walkable wood, both unchanged from `199fadc`. Playtest the sharpest turn, fork E after 13 ticks at 27.87° in one tick.

The earlier comparison on `199fadc` and `7bbf249` also alternated both selectors on identical states. All 192 Q/E switches chose identical grips. Of 28 interrupted fork E and yellow W turns, 22 chose different grips. In the final comparison, the extra search changed 19 of 20 tested interruptions relative to `199fadc`. With four samples per state in each of three runs, median selection p95 rose from 0.79 to 1.47 ms.

## Two limits to try

- Recast E two or three ticks after the turn at 38. The new swing touches walkable bark after 81 or 80 ticks and stays on it for just 13 or 14 ticks. A wider search cleared both, but across 2,520 forecasts none of the 82 alternatives that cleared wood and kept up at the original contact time also preserved lateral accuracy. Five nearby yellow transfers lost their rise cues. The wider search is off.
- On the [late return](traversal.md), tap W again at 491. Only one of eight reachable hints cleared the first step. The rise cue still appears 78 ticks into the swing. After 90 ticks the player has moved 6.37 m forward and 15.57 m sideways. Try a deliberate side cast here too.
