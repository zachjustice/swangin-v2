# Quick Cast route comparison · #2

Godot 4.8, 60 Hz, `b76b6bc` → `a621971`, before later movement changes. Each run covered 348 casts across the yellow porch, blue porch and fork. The two empty fork recasts (−20°, ticks 81 and 96) kept the rope and are excluded from the 346 connected routes. A block is a first contact with unwalkable wood before or on the first release cue, within 90 ticks. Counting **all** unwalkable first contacts, including those after the cue, gave 55 → 17 in each run. All nine walkable contacts survived. No new contacts or lost catches appeared.

| Opponents | Blocks | Mean progress at 90 ticks | Mean absolute cross-track error |
| --- | ---: | ---: | ---: |
| Parked | 51 → 13 | 17.76 → 18.00 m | 3.65 → 3.48 m |
| Three active, seed 16 | 51 → 13 | 17.71 → 17.97 m | 3.64 → 3.47 m |

Both sets had the same block counts. Across 0°, ±5°, ±10° and ±20°, controlled forward approaches at 12, 18 and 25 m/s improved from 19/63 to 0/63. Directional taps improved from 6/126 to 1/126, transfers from 11/124 to 6/124, dash transfers from 15/21 to 6/21. All 12 extra holds (3, 12, 15, 36 ticks) stayed clear. A late fork recast at tick 81 still hit wood 11 ticks later. Blue Alt+A at +20° still went 16.28 m sideways relative to the request, the worst deviation.

## Replay

After `make import`, use the same [input script](../../tests/quick_cast.gd) on both revisions. Supply its absolute path to `--script` on the baseline. Add `--live` for three active bots.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/quick_cast.gd -- --no-save --sweep
```

From yellow, aim down −Z with auto-pan off. Hold Alt+W, press Shift at tick 12, lift W at 19, turn right 20° and tap W at 21 for seven ticks, keeping Alt held. At 24.50 m/s the old grip hit wood 36 ticks after switching. The new arc reached its release cue after 25 ticks. Isolated progress rose from 13.83 to 18.46 m and cross-track error fell from 6.52 to 1.24 m.

Repeat from the fork, turning **left** 20°. The first revision moved the wall hit from tick 59 to 47 despite an earlier cue. The revised comparison requires a replacement grip to clear the full 90 ticks or meet walkable ground. The held swing now advances 30.94 m with 0.62 m drift, clear even when releasing at the cue (tick 54). Timing still matters. On the 18 m/s fork start at the same angle, holding clears the wall but releasing at tick 49 hits it at 80.

Replacing `--sweep` with `--cost` alternates Q/E every tick. All 192 switches succeeded in each of three runs per revision. On AC power, median run p95 for a whole headless switch frame rose from 2.13 to 3.04 ms (worst frames 2.62 → 3.34 ms). The extra sweeps run only on assisted directional presses. Rendered match costs need a separate profile.
