# Replaying Three Oaks

Use Godot 4.8 and run `make check` first. For [issue #1](https://github.com/zachjustice/swangin-v2/issues/1), the shared game baseline is `b76b6bc`. It already includes held-forward jumping and landing control. To compare an older game, copy `traversal.gd`, `trunk.gd`, `porch_sweep.gd` and `turn_sweep.gd` into its `tests/` folder. Keep the game's own scripts and assets.

```sh
godot --path game --no-focus --fixed-fps 60 --disable-render-loop --audio-driver Dummy \
  --resolution 960x540 --script ../tests/traversal.gd -- --no-save --capture fast
```

Each JPEG in `build/traversal/fast/` pairs the chase camera and a side camera at one tick. Play in order at 60 fps. Use `--trace` for per-tick state, `--hidden` for no path or `--live` for three active bots. For measurements alone replace the display flags and `--capture` with `--headless` before `--path`. Baseline runs can intentionally fail the new assertions after writing the frames. The arena uses seed 47 and bot seed 16. Seeded player starts have no spawn shield. Check `planted` for continuous living contact through tick +30 and `KO` for the first later knockout (−1 if none). Setup can place the climber in midair. Subsequent actions use viewport input.

For a normal-speed movie from one fresh take, run this from the repository root with FFmpeg installed. Move the frames aside before recording that route again.

```sh
ffmpeg -framerate 60 -start_number 0 -i build/traversal/fast/%04d.jpg \
  -an -c:v libx264 -crf 17 -pix_fmt yuv420p -movflags +faststart build/traversal/fast.mp4
```

If a take reports an interrupted jump hold, repeat it without opening other windows. Losing desktop focus releases Space. The script rejects that recording. The camera uses the game's normal interpolation, so a change in the physics log can become visible one frame later.

| Replace `fast` with | What to watch |
| --- | --- |
| `fast`, `forkdash`, `transfer` | Dash then recast right from yellow or left from the fork at tick 21. For `transfer` recast left on tick 38. Compare the first wall and direction after 90 more ticks. |
| `crossing` | Seven-tick W taps at 0, 86, 325 and 413. Release Alt at 197 and 523. C recenters at 317. With `--live`, a rival intercepts the return at 337. The yellow respawn does not count. |
| `crossing --live --early-return` | Same opponents. Shift the turn and all return inputs 15 ticks earlier. Stand at blue from 253 and yellow from 565 without a KO. |
| `crossing --late-return` | Three active rivals, bot seed 2. Delay the turn and return inputs 15 ticks. After scoring, touch the fork at 489 and let the line go at 538. Compare with `91dd373`, where the player slips at 490. |
| `left`, `right` | Diagonal cast, then a deliberate side turn and release. |
| `curve` | Same opening as `right`. Keep Alt and D held after tick 30. With Auto Pan on, compare the held path at tick 34 against contact at 100. On `906c640` the line expected the wall 11 ticks late. |
| `blue` | Face the fork at 18 m/s and hold Alt+W for 90 ticks. Compare forward progress from z = −24 and sideways drift from x = −2. Add `--slow` for 12 or `--fast` for 25. |
| `pivot` | Cast forward from the fork. Lift W at 36, look 90° right and recast at 38 without dashing. Compare the change in velocity on ticks 38–49. |
| `interrupt` | From the fork, tap W on the 90° turn at 38, then tap E at 46. Compare the next 90 ticks with `199fadc`, which hit wood before the rise. |
| `loaded` | Hold the left mouse button, add Alt+E at 63, lift E at 69 and tap W at 71. Watch the supporting glove when the grip changes. The second transfer hits bark at 84. |
| `shelf`, `outer` | Start from yellow or the fork. Lift W at 36, turn 20° right and tap E, or 20° left and tap A, at tick 38. The first contact is walkable. Check separately whether you stay on it. |
| `cut`, `stop` | Dash at tick 12, release at 21. From tick 25, press D for 12 ticks to turn or S for 27 to brake. Compare speed and heading at tick 36. Recast high at 55. A rival may punish the stop after the catch. |
| `fork`, `west` | Approaches below the fork. Look for the blue and yellow lower catches before steering at ticks 25 and 30. |
| `oblique` | Approach blue at 25 m/s and +18°. Steer at 39 and slip past the rim. Compare the camera step at 62 with `18347de`. |
| `drop` | Approach yellow at 25 m/s and −5°. Steer at 39 and miss the rim. Compare the apparent player size at 62–63 with `5136a28`. |
| `skim --live` | Jump at 15, hold W from 17 through 39, then coast below the leaves. Compare the chase camera at 85–86 with `bdb93f5`. The player keeps falling in both runs. |
| `lip`, `recovery` | Hit bark with the air jump spent. Jump six ticks later and return after 70 ticks, still holding the cast. |
| `tap` | Same low start as `lip`. Steer one tick after the jump for just 12 ticks, then coast. |
| `rim` | Approach at 10.75 m/s. Jump at 14 and hold W on ticks 16–33. Both runs touch at 76. On `f570054` the feet slide past the edge on that tick and the hands catch at 78. Now the feet stay planted. |
| `glance`, `retry` | Approach at 9.90 m/s. Jump at 15 and tap W for 12 ticks starting at 17. At `b76b6bc` the player stands at 76. Now the hands catch at 75. In `retry`, hold W from 125 through 148. This climbs from the rim but runs off the far side if already standing. |
| `low`, `release` | Release a manual cast at tick 70 into the fork or at 87 onto its top. |
| `edge` | Approach two metres off center at 18 m/s. Add `--slow` for 12 or `--fast` for 25. |
| `attack` | Start from the title with three bots. Hit at the blue porch, dash sideways past the next rival and cast up at tick 500. |

## Return timing

Shift the entire return by 0, ±3, ±6 or ±15 ticks. Across bot seeds 1–10, 16 and 47, all 40 successful returns in 84 trials held. Counting a return requires 30 more ticks on yellow before a KO. The 31-timing sweep includes these trials.

Testing every tick from −15 to +15 exposed one lost return in 372 attempts. With seed 16 at −10, the closest distance on tick 335 changed from 1.080260 m to 1.079673 m, just inside the unchanged 1.08 m hit radius. The earlier player reached yellow at 570. The new player gets knocked out. At −11 both escape, and at −9 both get hit. A second new KO on seed 9 at +13 comes after 35 ticks of footing away from the porch. Neither build reaches yellow on that input.

## A late second dash

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/trunk.gd -- --no-save --trace
godot --headless --path game --fixed-fps 60 --script ../tests/trunk.gd -- --no-save --trace --nudge
```

Both start with the same live strike. Delay the second dash sequence by 15 ticks, turn 20° at 488, dash at 491 and cast high at 515. Watch the camera at 546. The second run moves the mouse one pixel right at 547. Both run at 16∶9. Add `--square` for the narrower control.

In 49 live runs, the delay varied by 0, ±3, ±6 and ±15 ticks and the turn by 0, ±5°, ±10° and ±20°. Both games scored at 339, missed the next rival and held the high catch for 80 ticks every time. The closest approach to a rival on the second dash was 3.50 m before and 3.46 m after. One old pass (+6, −20°) missed at only 11.35 m/s sideways, below the 12 m/s used to flag a fast miss. The faster dash brought 14 runs into contact with wood, up from 13. None ended in a knockout or another stable landing during the observation window.

## Sensitivity checks

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/porch_sweep.gd -- --no-save
godot --headless --path game --fixed-fps 60 --script ../tests/turn_sweep.gd -- --no-save
```

- `PASS_DATA` varies one input at a time on each leg, isolated and live. The return starts at the baseline blue landing with the defender moved to yellow. A success needs two distinct grips and half a second of continuous footing within 4 m of the target before death or reset. The time limit is 320 ticks. Compare rows by input, including misses.
- `TURN` samples steering in clear air at 12, 18 and 25 m/s. Strength is raw stick deflection, with −1 for keyboard. Read heading and horizontal speed at tick 12. For reverse input, compare furthest forward travel in 36 ticks. Both scripts include the active-bot repeat.

## Match controls

`make check` requires the simulated player to win the five-KO Regular match. It also runs a ten-KO Novice bout with `--check-brake`. That second test requires a finished round, consistent score and logbook, and at least one measured counterdash brake. Any explorer can win it. The brake must oppose travel during the short recovery window after scoring. A timeout or an unexpected impulse fails the test.
