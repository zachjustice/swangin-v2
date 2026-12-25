# Seeing the low catches

From under the fork, the eastern tip used to hide the moss behind a wall of leaves. Its sprays now fan sideways. On both low catches the shoots hang below the rim so the camera can pass over them. During a fast fall just below a landing, the camera retracts earlier. The decks, anchors, climber collisions and controls stay in place.

## Matched replay

Compare the isolated #4 change against `b76b6bc` using the same [input replay](../../tests/sightlines.gd) in each checkout. After import, run these commands from the repository root.

```sh
godot --headless --fixed-fps 60 --path game --script ../tests/sightlines.gd -- --no-save
godot --path game --resolution 1280x720 --fixed-fps 60 --disable-render-loop --audio-driver Dummy --script ../tests/sightlines.gd -- --no-save --mask
```

Add `--bots` for active rivals. For measurements append `--sweep` or `--timing` to the first command. Those modes report every trial, including misses.

Start airborne with 5.2 m/s of sideways drift. Tap W for one tick, coast, then hold W from tick 25 to 43. A sustained opening requires six of nine rays clear above the moss for six consecutive ticks. This counts entire leaf cards, ignores wind and excludes actors. The separate renderer check samples a depth-tested panel over the moss, including player and HUD obstruction. Neither measure establishes human recognition.

| Approach at 18 m/s, Steady, path on | Obscured frames before steering | Mean panel visible at 720p |
| --- | ---: | ---: |
| Blue, under the fork | 25/25 → 0/25 | 11.4% → 43.0% |
| Blue, 75° side entry | 0/25 → 0/25 | 63.2% → 65.0% |
| Yellow, under the fork | 0/25 → 0/25 | 65.2% → 68.2% |

- At 12, 18 and 25 m/s, headings 0°, ±5°, ±10°, ±20° and +75° on each side, sustained previews rose from 27/48 to 48/48. The shortest now gives 317 ms before steering. Obscured frames fell from 525/1200 to 20/1200. Both versions held 47/48 center landings. Blue at 25 m/s and −10° fell outside the 2 m target.
- Varying the correction through ticks 1–43 at 18 m/s preserved all 63/86 stable landings. Stability requires half a second on the limb within 2 m of center. The latest successful input was tick 32 on blue (no sustained preview → 517 ms) and tick 31 on yellow (500 ms both times).
- Yellow at tick 30 still landed, with the largest camera step down from 4.36 m to 0.59 m. At tick 34 it went from 6.24 m and 17.76° to 0.59 m and 1.39°. The new worst step is 1.09 m on the tick 36 miss, up from 1.05 m for that input. Tick 39 still misses.

The standard replay checks both path settings in Steady, Banked and Look ahead, including agreement within 1 cm. [Camera tests](../../tests/view.gd) also cover tracking, Free Look reversals near bark, side passes and the low swing. Ask a new player to point to a safe exit before committing with the line hidden. Record any false openings and whether they recognize the opposite porch on the way back.
