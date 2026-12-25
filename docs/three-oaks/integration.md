# Three Oaks playtests

These playtests and recordings used Ctrl for quick casts. The [current controls](../../README.md#first-swing) use Left Alt (Left Option on Mac) for quick casts and Left Ctrl for free look.

- [Watch the match](../gameplay.mp4) or inspect the [opening swing](first-swing.jpg), [side view](crossing.jpg) and [overhead view](above.jpg).
- [Production board](plan.md) · [Grove](grove.md) · [Motion](motion.md) · [Camera and HUD](view.md)
- [Route review](review-grove.md) · [Control review](review-motion.md) · [Camera review](review-view.md)

## Integration checklist

- [x] Align scene, player, camera, bot and test contracts. Save the original scripts and tests.
- [x] Move bot travel, combat, sound, sky shifts and respawns to the branches.
- [x] Rebuild arena playtests, recording and stress scenarios around real inputs.
- [x] Review movement, visual captures, camera and hit readability. Resolve review findings.
- [x] Check frame times, menus, game, classic regression suite and macOS delivery. Refresh player documentation.

## First crossing

The fork grows from the offset middle oak. Its two tips reach into open space. Both gaps stay open. A lower bough beyond the blue porch gives a long flight somewhere to land. Raising the arch over the bell leaves room for a swing straight back to the fork.

All counts below come from scripted viewport input. The physics step is 60 Hz. A short tap casts immediately. Holding a direction for longer than 0.20 seconds adds steering. Holding it before pressing Ctrl steers immediately. The amber release cue follows the dip, so the initial push off the porch no longer looks like the moment to let go.

I varied the delay after the first cue from 100 to 300 ms and the delay after the second from 100 to 350 ms, in 50 ms increments. Each row represents 30 combinations without rivals.

| W presses in physics ticks | Blue porch or props | Far bough | Slipped |
| --- | ---: | ---: | ---: |
| 5 then 12 | 27 | 3 | 0 |
| 7 then 7 | 27 | 3 | 0 |
| 12 then 5 | 27 | 3 | 0 |
| 15 then 15 | 24 | 5 | 1 |

Repeating the seven-tick sweep with all three Regular opponents produced 30 safe arrivals. On Veteran the same unattended route was vulnerable to interception. Iris scored in 14 of the 30 runs. Dash or change direction when the warning appears.

For the return, a slightly higher grip three metres off the centerline could swing a player past the yellow porch. Transfers now give the requested direction more weight. The round-trip test starts from the actual landing, turns with C and repeats the two taps. A separate test sends the player back to the fork from the far bough. Both are in `tests/swing.gd`. The full suite passed 157 checks at each of 30, 60 and 120 simulated render FPS.

## Combat and sightlines

The dash now accounts for speed carried into the strike. A short brake is available near walkable ground after a hit. The automated player uses the same warning, dash, tracking and recovery inputs as the human player. It won first-to-five on seed 16 at all three difficulties and on Regular seeds 70, 83 and 112, with no unforced falls. The independent showcase finishes 5–0–1–0 with seven casts and no player respawns.

All 48 camera routes kept the climber visible, with a minimum camera distance of 3.32 m and maximum step of 0.86 m. An outward swing can still run out of wood. For example, from the fork, a long Ctrl+D can carry the player beyond the crown. Pressing W toward empty sky leaves the current line attached. Turn inward or tap F to recover.

The camera used to pull forward 1.91 m near the final dash. The same frame now moves 0.74 m, and the full showcase peaks at 0.75 m. The checks in `tests/view.gd` and `tests/replay.gd` cover the blue porch detours and the final chase.

## Release

The release suite includes arena geometry, 360 gameplay checks, 86 control checks, Classic movement, two replays and two audio passes across 28 voices. The macOS ZIP was extracted and verified for both arm64 and x86_64. The app is signed locally. Performance figures below are from an Apple M4 on AC power at 1920 × 1080, with full-resolution 3D, 2× MSAA and vertical sync.

The first draw of the results screen took 6.77 ms. Preparing the glyphs during the opening fade reduced it to 0.76 ms. The victory transition took 26.20 and 25.17 ms in the earlier app. It took 18.86 and 17.46 ms in the final app extracted from the ZIP. All 105 menu and HUD images at five sizes and all 99 match stills matched the earlier images byte for byte.

| Run | Frames | Average FPS | 95th percentile frame time | Longest frame |
| --- | ---: | ---: | ---: | ---: |
| Packaged match 1 | 1,320 | 60.0 | 17.86 ms | 20.50 ms |
| Packaged match 2 | 1,320 | 60.0 | 18.09 ms | 20.41 ms |
| Godot match | 1,321 | 60.0 | 17.92 ms | 21.63 ms |
| Godot stress, two passes | 3,198 | 60.0 | 17.82 ms | 20.73 ms |

The full automation suite runs with `make check`. The two live profiles use `make profile ARGS=--match` and `make profile`. Each run replaces `build/gauntlet/frames.csv`. Copies from this review are in `build/three-oaks/verification/shipped-*.csv`.

The app reported six resources still in use on one forced `--quit-after 180` exit from the title screen. A repeat with verbose logging did not reproduce it. Four separate no-save launches closed normally on a macOS Quit request and returned zero with no warnings.
