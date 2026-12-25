# Three Oaks · Morning report

[Issue #1](https://github.com/zachjustice/swangin-v2/issues/1) and #2–7 are integrated locally on `oaks-integration`. **First-time playtesting is pending.** The mint path predicts holding on. The release diamond stays optional with `--release-preview`.

Open `build/overnight/morning/index.html` for the Mac game, 37-chapter reel, timing charts and evidence. Start with **Hit and miss**, then **Brake timing** and **Controller**. Compare chase and side views at 60 fps or [replay the inputs](traversal.md). With Godot 4.8 installed, run `sh "Verify game.sh" "/path/to/Canopy Adventure.app"` from the extracted evidence folder for 11 checks of the Mac game data.

| Issue | Result | Watch for |
| --- | --- | --- |
| [#2 Quick Cast](quick-cast.md) | Early blocks fell from 51 to 13 of 346 connected casts per bot setting. Two failed recasts kept the rope. | A left cast from blue still travels 16.28 m sideways. |
| [#3 Recovery](recovery.md) | Low mantles widened from ticks +45–65 to +45–74. At 10 m/s all 79 old landings held, plus ten more. Repeat impacts fell from 173 to 7 of 208 taps. | Seven former high exits pass lower. All 42 high recasts held. |
| [#4 Sightlines](sightlines.md) | Sustained views before steering rose from 27 to 48 of 48. Minimum lead was 317 ms. | Free Look can hide the player for 13 ticks. A late wall grip hides them for eight and pitches the view 42°. |
| [#5 Momentum](momentum.md) | A 12-tick turn in air keeps 25 m/s through 64°, up from 15.96 m/s through 17°. Reverse braking takes 3.91 m, down from 5.58. | A tight fork turn exits 0.51 m/s slower. Two rapid E recasts now brush bark. |
| [#6 Release](release.md) | First contact matched 630 isolated and 565 live decisions within 2.72 mm. Six inactive states and 59 rival interventions were excluded. | A walkable touch can slip. The diamond hides near the rope. |
| [#7 Poses](poses.md) | Four kicks peaked within one tick of the bottom. Loaded recast wrist movement fell from 49.8 to 15 cm. | One boot overhangs the steep fork. A glove briefly hides the muzzle. |

## Timing and tradeoffs

- **Return** — All 52 previous porch successes in 68 attempts held. With rivals, all 40 returns in 84 attempts held. Sweeping every tick from −15 to +15 exposed one lost return (168 to 167 of 372) and two extra knockouts. At seed 16, ten ticks early, a rival crossed the hit radius by 0.33 mm.
- **Recover** — At 9–11 m/s, stable landings rose from 3,247 to 3,469 of 8,528 per bot setting. All 1,249 inputs with three ticks of leeway still land. Of the 143 losses nearer the edge, 101 land with a one-tick adjustment, 32 with two and ten with three. [See where timing got tighter.](recovery.md#timing-at-the-rim)
- **Fight** — All 49 variants scored, missed the next rival and held the high catch for 80 ticks. Wood contacts rose from 13 runs to 14.
- **Aim** — Chapters 16 and 17 show the final camera fixes. Across 270 turns, steps over 1.5 m fell from 102 cases to zero. Of 45 late manual casts, 21 grips moved and three more connected. All 90 Quick Cast grips held. In `grip.mp4` the anchors are 17 m apart and both players stay below the deck.

## At the fork

Across 500 ten-point matches, the scripted player had no unforced falls on either build. The same pilot took 1,666 knockouts, up from 1,518. Wins went from 248 to 234 in 300 matches across three difficulties, then from 164 to 166 using 200 additional Novice seeds. The pilot responds to each round, so inputs can change.

The increase was most visible near the fork. In the 300 Novice matches, hits while airborne without a rope rose from 302 in 33.3 minutes to 373 in 34.4 minutes in that situation. The rate rose from 9.1 to 10.9 per minute. It rose in both seed groups. The location uses the last tick before impact, within 6 m of the fork and closer to it than any other station.

Watch `pressure.mp4` on Novice seed 6. The player scores at 598 and leaves the fork at 702. Ash wins the next pass at 717 with 17.2 m/s against 8.4. In the timing viewer (`speed.html`), we replay the same dash and mouse events. Hold S just after ticks 704–709 and Ash wins. At 710, the speed gap is 0.25 m/s and neither scores. At 711–716, the player wins. Skipping S also wins but carries the player beyond the branch. This single encounter illustrates a timing choice. It cannot explain the full change in match results.

## Verification

Three teams started #2–4 on `b76b6bc`, including the existing landing and jump fixes. Movement took #5 after #2 and #3 passed review. Readability took #6 after #4 and #5. Grappling handled #7 after #5. Independent reviewers rechecked each issue after fixes. The parent reviewer also caught a test that allowed an early recast. Four correct replays pass and ten altered inputs fail.

Most footage and the landing chart use `64178bd`. The guide and camera corrections bring the game to `56fbec3`. The rerun reproduced 5,246 measurements in 17 logs, all 372 returns and all 500 match results. The clean and integrated copies each passed 45 suites. The final interface check covered 166 views. Each of 70 replays matched with the path hidden, the release cue on or both. All 11,807 measured ticks per setting matched the exported game data as well.

## Frame timing

Apple M4 on AC power, 1920 × 1080 3D at full scale, 2× MSAA. Each row compares the original with the integrated game, except the preview row, which uses the delivered app twice. VSync was on unless marked. Figures are medians of four runs per source build, one per packaged build and two per setting for the extra Mac comparisons.

| Scene | FPS | p95 ms | % over 16.67 ms |
| --- | ---: | ---: | ---: |
| Stress | 60.0 → 60.0 | 18.005 → 18.148 | 49.98 → 50.09 |
| Match | 60.0 → 60.0 | 17.968 → 18.117 | 49.81 → 50.11 |
| Mac stress | 60.0 → 60.0 | 17.903 → 18.231 | 49.72 → 49.23 |
| Mac match | 60.0 → 60.0 | 17.889 → 17.910 | 49.70 → 50.38 |
| Mac preview off → on | 60.0 → 60.0 | 17.953 → 18.033 | 50.61 → 49.66 |
| Mac stress, VSync off | 121.7 → 118.2 | 17.410 → 17.296 | 12.44 → 13.09 |
| Mac match, VSync off | 107.9 → 107.1 | 17.301 → 16.965 | 12.42 → 11.18 |

The paired source runs reversed build order in the repeat. We used `make profile` and `make profile ARGS=--match`. Both averaged 60 FPS. About half the frame times exceeded 16.67 ms. None of the eight normal matches exceeded 25 ms. Stress frames over 25 ms rose from nine to twelve. All twelve were during entry or respawn.

Around the second respawn at tick 2,272, the median worst frame rose from 26.3 to 28.6 ms. GPU time on those samples rose from 25.3 to 27.4 ms. Physics stayed near 4.7 ms. At the second start the median peak rose from 24.7 to 25.8 ms with the same draw count. With VSync on, the slowest frame in the delivered app took 32.2 ms during a respawn. With it off, the slowest stress frame reached 40.25 ms on a turn. Check both transitions on the target display.

Across three runs of 192 consecutive Q/E switches each, median headless frame p95 increased from 1.69 to 2.65 ms. All switches connected. During a camera detour, the chase update p95 was 1.15 ms over 768 samples. The camera comparison starts at `bdb93f5` (1.08 ms).

Normal Mac Quit passed with the preview on and off. Earlier forced shutdowns with `--quit-after` left the same six audio resources on the original and an intermediate build. Two accelerated recordings also warned about audio on exit. Giving the mixer 160 ms after the last frame cleared all four repeats without changing the traces.

## First-time playtest

Give the player the game and `First-round.zip` before sharing the report. Ask them to point out a landing, cross both ways and recover without coaching. Record their expectation, outcome and first moment of confusion. Watch whether they spot rivals at the fork while choosing a landing. Check partial stick and reverse on a physical controller.

Use the blind clips afterward. Ask about obscured rivals, rope and reticle. Two model reviewers of stills scored 6/8 holds with either display, 6/8 releases without the diamond and 8/8 with it. Both missed the outer hold. Both release errors came from one reviewer. They recognized all four swing phases shown. No human results yet.
