# Judging a release

The single path remains the default. To try the comparison, run `godot --path game -- --no-save --release-preview`. Flight Path switches both aids off. Look Ahead sets their shared horizon.

For the Mac build, run the command below from the folder containing the unzipped app. Leave off `--release-preview` for the regular path. Both runs ignore saved options and records.

```sh
"./Canopy Adventure.app/Contents/MacOS/Canopy Adventure" -- --no-save --release-preview
```

While swinging, the ribbon follows the held line. An open amber diamond marks a walkable first touch if you let go now. A white X inside an orange diamond warns of a blocked exit. Both marks track the chest at contact. Either touch can lead to a slide.

The first face can be steep even when another face supports you on the same tick. In `crossing --late-return`, the ribbon shows an X at 488, then the climber stands at 489. The same thing happens on the low bough at 9.75 m/s with the [12-tick tap](recovery.md).

The trial assumes steady steering, including reverse if you keep pulling back. It includes the rising release assist. Jumping, transferring or striking a rival changes the flight. A missing diamond is inconclusive. The contact might be beyond the horizon, hidden by wood, offscreen or too close to the tether, another cue or a rival.

Both forecasts assume you keep the sticks where they are. Mouse motion changes the current aim once. Free Look keeps your original bearing. The ribbon follows automatic camera turns and starts steering backward after a held Alt+S cast clears its tap window. Holding V or gamepad B keeps the brake on through release. Neither aid predicts a rival’s movement. While tracking a rival, the diamond waits for neutral steering. Pausing hides both aids until the next simulation step.

## Replay

Record [paired chase and side views](traversal.md) on this build. Save the first take, then repeat the same command with `--release-preview` after the route name. This isolates the marker from the forecast corrections since `20e2702`. Pause one frame before the decision tick. The [test](../../tests/release_preview.gd) tries both actions for up to 90 ticks. On the manual swing, the diamond stays hidden on frames 73–76 as the glove passes across the contact.

| Route | Decision | Hold | Release |
| --- | --- | --- | --- |
| `low` | 67, 70 | Clear | Wall at 91 |
| `release` | 81, 87 | Clear | Top at 105, 120 |
| `shelf` | 51, 57 | Top at 81 | Wall at 71, 72 |
| `outer` | 60, 72 | Top at 108 | Clear |

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/release_preview.gd -- --no-save --release-preview --paired --sweep
```

`--paired` repeats all 16 actions with the path off. `--sweep` adds 144 fork releases at 12, 18 and 25 m/s, ±5°, ±10°, ±20° and ticks 3, 34, 43, 46, 49, 52, 55 and 64. Add `--live` for three active bots. Rival contacts end the comparison.

Player understanding is still untested. Before enabling the diamond by default, ask first-time players to predict both outcomes before acting. Record errors, obscured rivals, rope and reticle on both displays.
