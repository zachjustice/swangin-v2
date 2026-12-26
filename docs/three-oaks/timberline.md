# Three Oaks · Movement playtest

Open the [local report](../../build/timberline/morning/index.html) for the Mac game, [side-by-side film](../../build/timberline/morning/media/comparison.mp4) and [uncut match](../../build/timberline/morning/media/rally.mp4). Select **Grapple reset** in the viewer and switch to **Game camera**. Watch the [mint leaf](../../build/timberline/morning/checks/mint-detail.jpg) dim at +32, light up at +48 and stay lit through the jump off the rope.

This pass builds on [issue #1 and sub-issues #2–7](morning.md). The movement, animation and feedback teams worked in separate checkouts. One lead integrated their changes. Independent reviewers replayed the fixes and approved the combined build. The game runs locally on `timberline` at `9baa678`. The original for these comparisons is `ed9fd38`. Recordings and binaries stay under `build/timberline/`.

## What changed

- **Jump** with Space or gamepad A. The air jump now fires on press, leads with the other knee and refills on a successful grapple. Jumping off a rope preserves it. Hold jump after takeoff to glide.
- **Steer backward** with S or stick back, including on a rope. Hold V or gamepad B to brake. V can be rebound in Settings → Keybindings. Alt + S (Option + S on Mac) still casts behind you. After a Quick Cast jump, release Alt before casting again.
- **Recover** with Alt + F. Keep Alt held to round a brace. Steering, braking and jumping take priority. Reeling in manually stops automatic shortening but keeps the turn around the lip. Paying out cancels the turn.
- **Climb** with longer alternating reaches. The palm rolls against curved bark while the leading boot comes up. Jump during a shimmy to spring away. Tap back to drop. Push forward or jump at rest to pull up. A second press at a blocked rail pushes you off.
- **Carry momentum** through running landings. The boots roll heel to toe, shoulders follow the stop and feet trail a fast swing. Two gold-edged silhouette frames mark a dash without delaying it. The ranger braces a glove against bark on impact. Launches, landings and collisions have distinct sounds, dust and camera reactions.

## What the replays showed

All input was simulated in Godot 4.8. The 15 drills stage each start and park the bots. The uncut round starts at the title and plays to five knockouts against all three bots. Identical inputs can lead to different places.

| Matched drill | Original | Updated |
| --- | ---: | ---: |
| Walking ticks with a sole within 3 cm of the boards | 1 of 28 | 26 of 28 |
| Vertical hand / toe travel on the trunk | 36 / 36 cm | 64 / 73 cm |
| Ascent ticks with a palm or toe moving under 2.5 cm | 0 of 31 | 25 of 31 |
| Horizontal speed one tick after running touchdown | 4.00 m/s | 10.56 m/s |
| Largest camera step and turn on the blue recovery | 5.17 m / 40.1° | 0.63 m / 4.97° |
| Porch stalls in 10,000 approaches | 98 | 0 |

Of the 10,000 starts, 4,363 originally attached under a porch and 4,437 did so after the changes. The test counts contact with wood within 28 cm of one spot for 30 ticks. It stops on release or exit. A wider sweep added 11,599 attached entries from 32,000 starts with no stalls. Getting clear can still lead to a fall.

In 4,850 matched landings, 1,285 improved minimum running speed by over 0.5 m/s. All 4,318 that stayed grounded for 40 ticks originally still did. A slope can briefly break contact.

### What changed during review

- We kept the chest dip on hard landings. Jumping again six ticks later exposed a snap. Head travel in the rig fell from 18.8 to 6.4 cm on that tick, with the same 10.15 m/s takeoff. Over five 90 Hz frames of a pull-up, the largest planted palm movement fell from 18.4 cm to 4.2 mm. These are comparisons with interim builds.
- Simultaneous jump and dash during a shimmy now lifts the ranger 1.43 m in ten ticks, up from 31 cm. The dash fires immediately.
- Dashing and reeling in together could catch the rear brace. Two crossings of deck height improved from 12.8 and 14.9 seconds to 1.9 and 1.6. Watching the [entire return](../../build/timberline/morning/media/return.mp4) revealed a second snag, now fixed.
- We held the line for up to 30 seconds across two porches, eight headings and 15 dash timings. One-second contact stalls fell from 35 to zero. Of 240 runs, 119 found footing and 121 still held the line. Reeling in lifted all 121 above deck height. All accepted a jump off the rope. Eight hit overhead wood and kept the air jump. The new **Hold Line** cue clears at landing.

## Final checks

All 52 checks passed, along with 12 tests against exported game data. Both camera recordings, the headless run and the export produced identical measurements for 2,133 ticks. Simulated display rates from 30 to 144 Hz differed by at most 0.00001 m in head position. The interface run covered 201 views at seven sizes. CoreAudio playback at 48 kHz passed the 28-voice check.

A pilot played 18 first-to-ten matches across three difficulties. A separate Regular match finished 100–33–36–27 with no unforced falls. The camera or rig marked the ranger hidden on 107 of 46,218 sampled ticks in the shorter matches. A 15° turn cut 2.72 m across a branch. In 1,188 straight drops, the number with a camera step over 1 m fell from 307 in interim build `dcb4d22` to 26 in `638b718`.

### Real-time performance

Apple M4 on AC power, native 1920 × 1080, 2× MSAA, VSync. Match runs lasted 22 seconds and stress runs 53. No repeated display frame counters. The universal Mac ZIP has a local ad hoc signature. We tested Apple silicon only.

| Run | Average FPS | p95 frame, ms | Frames over 25 ms |
| --- | ---: | ---: | ---: |
| Original match / stress | 60.0 / 60.0 | 17.80 / 17.67 | 1 / 6 |
| Match, two runs | 60.0 / 60.0 | 18.16 / 18.13 | 0 / 0 |
| Stress, two runs | 60.0 / 60.0 | 18.16 / 18.27 | 3 / 1 |
| App from ZIP, match | 60.0 | 18.15 | 0 |

The slowest frame across the updated runs took 31.3 ms. The [local logs](../../build/timberline/morning/checks/index.html) include the individual frames and power readings.

**First launch.** On this Mac, open `Canopy Adventure.app` beside the report. Via macOS Launch Services, the same 22-second benchmark took 25.58 seconds from launch to exit there and 46.40 seconds with a fresh extraction. The extra time varied across trials. [Launch notes](../../build/timberline/morning/checks/startup-readout.txt) include the separate [shader baking](https://docs.godotengine.org/en/latest/tutorials/performance/pipeline_compilations.html) trial. We kept the working export after that trial logged shader errors.

## Replay from source

- `make playtest` writes `build/motion/run.csv`. Run `make motion-record ARGS="--side --drill=relay"` for one close view. Omit `--side` for the game camera and `--drill=relay` for all 15 moves.
- `make rally` records the full round. `make check` runs the regression suite. The [development commands](../../README.md#development) include the 100-KO pilot.
- After import, run `godot --headless --path game --fixed-fps 60 --script ../tests/underdeck.gd -- --no-save --samples=2500` to repeat the 10,000 approaches.
- `make profile` and `make profile ARGS=--match` measure live frame times. Save each `build/gauntlet/frames.csv` before starting another run. Fixed-step films cannot measure real-time performance.

## Three weakest areas to play by hand

1. **Camera close to wood.** Drop behind a porch, look back and cast up. We compared 63 braked drops across two interim builds. The number with a camera step over 1.35 m fell from 20 before the camera fix to zero afterward. The chest stayed in frame, but the character faded for 236 of 6,093 ticks, up from 135. Can you track a rival through the close-up and a fast turn?
2. **Contact at the fork.** Climb at 2.5× and then at 4×. Reverse at the joint between trunk and branch. The quickest steps can be hard to read. A sleeve, muzzle or boot can graze bark between holds.
3. **Controller intent.** Alternate shallow diagonal shimmies, jumps and drops. Compare B with V on a long descent. Check accidental drops, thumb fatigue and whether you notice the air-jump leaf. A physical gamepad remains untested.
