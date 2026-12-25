# Seeing the low catches

From under the fork, the eastern tip used to hide the moss behind a wall of leaves. Its sprays now fan sideways. On both low catches the shoots hang below the rim so the camera can pass over them. During a fast fall just below a landing, the camera retracts earlier. The decks, anchors, climber collisions and controls stay in place.

## Matched replay

Compare against `b76b6bc` using the same [input replay](../../tests/sightlines.gd) in each checkout. After import, run these commands from the repository root.

```sh
godot --headless --fixed-fps 60 --path game --script ../tests/sightlines.gd -- --no-save
godot --path game --resolution 1280x720 --fixed-fps 60 --disable-render-loop --audio-driver Dummy --script ../tests/sightlines.gd -- --no-save --mask
```

Add `--bots` for active rivals. For measurements append `--sweep`, `--timing` or `--combined` to the first command. Those modes report every trial, including misses.

For the main comparison, start airborne with 5.2 m/s of sideways drift. Tap W for one tick, coast, then hold W from tick 25 to 43. A sustained opening requires six of nine rays clear above the moss for six consecutive ticks. This counts entire leaf cards, ignores wind and excludes actors. The separate renderer check samples a depth-tested panel over the moss, including player and HUD obstruction. Neither measure establishes human recognition.

| Approach at 18 m/s, Steady, path on | Obscured frames before steering | Mean panel visible at 720p |
| --- | ---: | ---: |
| Blue, under the fork | 25/25 → 0/25 | 11.4% → 43.0% |
| Blue, 75° side entry | 0/25 → 0/25 | 63.2% → 65.0% |
| Yellow, under the fork | 0/25 → 0/25 | 60.8% → 65.8% |

The original #4 replay (`d416d73`) isolated the camera and foliage changes.

- At 12, 18 and 25 m/s, headings 0°, ±5°, ±10°, ±20° and +75° on each side, sustained previews rose from 27/48 to 48/48. The shortest now gives 317 ms before steering. Obscured frames fell from 525/1200 to 20/1200. Both versions held 47/48 center landings. Blue at 25 m/s and −10° fell outside the 2 m target.
- Varying the correction through ticks 1–43 at 18 m/s preserved all 63/86 stable landings. Stability requires half a second on the limb within 2 m of center. The latest successful input was tick 32 on blue (no sustained preview → 517 ms) and tick 31 on yellow (500 ms both times).
- Yellow at tick 30 still landed, with the largest camera step down from 4.36 m to 0.59 m. At tick 34 it went from 6.24 m and 17.76° to 0.59 m and 1.39°. The worst step in this timing sweep was 1.09 m on the tick 36 miss, up from 1.05 m for that input. Tick 39 still misses.

## Late diagonal turns after #5

`--combined` crosses both catches, 12/18/25 m/s, ±5°, ±10°, ±20° and corrections at ticks 10, 19, 22, 28, 31 and 40. Across all 216 trials, obscured frames fell from 2,700/5,400 at `b76b6bc` to 102/5,400. Previews of at least 200 ms rose from 90 to 180. All 36 tick-10 inputs came too early for 200 ms, including two blue approaches without six clear frames.

- At `199fadc` six tick-31 corrections overshot. The steering fix restored them. Stable landings totaled 166/216, with 35, 34, 34, 35, 28 and 0 out of 36 by correction tick. All 165 baseline successes held, plus blue at 25 m/s, −20°, tick 28. The largest step across these 216 trials was 1.16 m on the yellow −10° miss at 18 m/s, tick 40.
- A sprig intersected the camera path on the blue side. Moving it toward the stem left the foothold and anchors intact. On the +20° miss at 25 m/s, tick 40, the peak camera step fell from 3.32 m at `18347de` to 0.57 m. The +18° graze at tick 39 still touched on tick 58, with peak motion down from 7.20 m and 31.92° to 0.46 m and 0.07°. Both inputs run by default.
- On a fast drop the camera now checks the full descent as well as the first 3.32 m, provided the feet clear the lip. At 25 m/s on yellow the tick-39 misses at −5° and −6° went from 2.26 m and 1.77 m at `80bfe61` to 0.98 m each. Across −12° through −5° and ticks 38–41 the largest step was 1.13 m (−7° at tick 40, up from 1.01 m).

The standard replay checks both path settings in Steady, Banked and Look ahead, including agreement within 1 cm. [Camera tests](../../tests/view.gd) also cover tracking, Free Look reversals near bark, side passes and the low swing. Ask a new player to point to a safe exit before committing with the line hidden. Record any false openings and whether they recognize the opposite porch on the way back.

## Dropping past a low bough

The outer sprig now leaves room to glide below either rim. The camera can pull in slightly to clear wood and finish turning after the boom is clear. A manual turn starts at the visible heading.

Run the headless command above with `tests/view.gd`. The drop checks jump six ticks after swinging into the yellow limb, then vary the start and length of forward input. At 10 m/s, holding forward for 25 ticks starting one tick after the jump reduced the largest automatic step from 1.72 m at `bdb93f5` to 0.74 m. Starting two ticks after the jump and holding for 23 cut the peak from 4.64 m to 0.76 m. Check whether the player can spot the next grip while gliding past the leaves.

On that 23-tick glide at 720p, nudging the mouse one pixel right 70 ticks after the jump moved the camera 0.70 m, down from 4.98 m at `25f24af`. Recasting with Alt+F at tick 105 turned it 4.97° in one frame, down from 30.63°. The reticle responds immediately while the boom eases back.

For the live 720p reversals, hold W for 23 ticks starting two ticks after the jump. Turn right at tick 70 or 75, cast with Alt+E two ticks later and reverse the turn after seven ticks. At `ccfa8e0` the raised palm left the frame for 17 and 20 ticks respectively. Both now keep the palm in view through 68 ticks on the line.

At 1440×900, turning left at tick 70 tests a branch just behind the shoulder. Lifting the camera over it reduced the largest step from 2.14 m at `b69fc09` to 0.78 m. If the first lift is blocked, a second angle clears the branch at tick 71 (2.06 to 0.76 m) and at tick 72 on 1024×768 (1.92 to 0.85 m), compared with `ed6be79`. Earlier recordings label these two control builds `d5000c4` and `792cadf` respectively. Their game files match the integrated revisions.

For an early release, use Banked at 1440×900. On that 23-tick glide, release the left mouse button at +69. At +71, move left 23 pixels a tick for seven ticks and then reverse for seven. Cast with Alt+E at +73 and release Alt at +77. The camera now checks the framing before lifting over the wood on the way down. Its step on release fell from 1.76 m at `b47b3a3` to 0.20 m. The peak during the turn is 0.77 m. At 1024×768, starting one tick later shifts the chest farther on release. Check whether the reticle is easy to follow.

Check aim as the climber returns from a close-up against bark. A right turn at tick 82 on that 23-tick glide still hides the climber for ticks 94–105 (0.20 s) at all three sizes. On the 25-tick glide, a one-pixel right nudge at tick 54 causes a similar fade for about 0.18 s.

Across 92 manual turns, the climber was hidden or out of frame for 46 of 6,624 ticks, down from 483 at `bdb93f5`. The longest remaining gap lasts 13 ticks. To see it, use the 25-tick glide and turn right 4.3° with Free Look at +53. Watch +64 through +76.

At 1024×768 the palm can leave the frame for two ticks on the right turn at tick 66 and one on the left turn at tick 71. On the 25-tick glide, turning left at tick 66 can clip the palm for four ticks and the head for one. At 1440×900 that left turn clips the palm for one tick.

## Grazing the low bough at speed

At 11 m/s, jump six ticks after the impact. Start W four ticks after jumping and hold for 17. Keep gliding. At +86, a short camera sweep used to miss a shoot that the full sweep caught. Keeping the last clear angle cut that step from 3.59 m at `64178bd` to 0.12 m at `8bc1632`. The player still misses the landing.

Move the mouse one pixel right at +87. The view turns immediately. Looking ahead for wood before ending the detour reduced the largest step after that input from 2.87 m at `8bc1632` to 0.85 m at `56fbec3`. Both cases run in `tests/view.gd`. In the paired movies, the jump is frame 14. Compare frames 100–101 in `graze.mp4` and 108–109 in `turn.mp4`.

Try aiming again after that turn. Across 45 manual casts at three screen shapes, 21 grips moved and three new casts connected. Catches rose from 39 to 42, with no losses. All 90 Quick Cast trials kept their original grips.

For the largest change, use 1680×720 at 11.1 m/s. Turn one pixel right at +88, release Space and the mouse at +93, then press and hold the left mouse button at +96. In `grip.mp4` tick zero is the jump. The first valid target arrives at +102 instead of +114. The anchors are 17 m apart. Both leave the climber below the deck. Check whether the first available handhold matches what the player expects.

## Holding a late high catch

In the [second dash replay](traversal.md#a-late-second-dash), the climber brushes the fork oak. A shoot beside the shoulder used to force a sudden change of view. Shortening that shoot by 34% leaves the camera clear. The wood supporting the climber and the grip points stay in place.

At 16∶9, the largest automatic step fell from 3.26 m at `12d3aec` to 0.80 m. The largest turn fell from 12.42° to 4.97°. An earlier camera fix in `190558c` hid the climber for five ticks if the mouse moved one pixel right at 547. The new view responds immediately and moves 0.37 m.

Timing still matters. Casting six ticks earlier avoids the trunk for the next 70 ticks. The climber touches wood again at 581. Waiting until tick 530 puts the climber against the bark first. The chase view hides the climber at 523–530 and pitches 42° as the rope catches. The player can aim through the transition. Check whether the return feels disorienting.
