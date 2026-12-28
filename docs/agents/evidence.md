# Capture and compare changes

Run commands from the repo root. Each new capture needs a unique name under `build/evidence/`. Run one Godot command at a time per worktree. Reuse recordings when the inputs match. Keep the original files so you can reproduce the result.

## Motion

Use `tools/evidence.py` for both measurements and replay. It checks drill coverage and capture settings before calling the [bundled tools](../../tools/vendor/animation/). For replay it also checks frame offsets. No installed skill is required.

Choose a drill with `tools/evidence.py drills`. Before editing, save a trace (movement and camera data for each simulation tick) and record the action from both cameras. This example uses the running jump. Omit `--drill stride` to capture all drills.

```sh
tools/evidence.py trace base --drill stride
tools/evidence.py record chase --drill stride
tools/evidence.py record side --drill stride --side
```

For a pose-only change, use `--before` to repeat the original settings. Run the trace comparison first. If it passes, record the new movies.

```sh
tools/evidence.py trace next --before base
tools/evidence.py record new-chase --before chase
tools/evidence.py record new-side --before side
```

Missing drills or unexpected changes in movement, grip, actions or camera settings fail the comparison. To compare saved runs, use `tools/evidence.py scan base next --out build/stride.json`. Use `--observe` only when capturing a baseline that already fails.

If a measured field should change, repeat the original `trace` and `record` commands with fresh names and omit `--before`. Pass the same exception to `scan` and `packet`. For example, append `--allow fov` to both commands for a field of view change. Compare the `fov` columns in the two `run.csv` files to verify the timing and magnitude. An allowed field can change by any amount or stay unchanged.

Use `frames` for four consecutive frames or `packet` for synchronized playback. Each `--take` names a version and lists its recordings in camera order.

```sh
tools/evidence.py frames new-chase stride 28
tools/evidence.py packet jump --drill stride --focus 44 --take Original chase side --take Candidate new-chase new-side --no-sheets
tools/evidence.py brief jump
```

- Start with the cached summary from `brief`. Older recordings may lack input details. If you edit markers or limits in `takes.json`, run `tools/evidence.py brief jump --refresh --no-sheets`.
- Watch the replay at normal speed. Step through adjacent frames around contact or large joint movements. Check finger contact visually. A wrist position alone cannot show it. Tick 0 appears as frame 0001 in the player.
- Movies require FFmpeg or imageio-ffmpeg. For side-by-side image sheets, use Python with Pillow 10.1+ and omit `--no-sheets`. Sheets use the first camera in each take.

## Art

Run the first command before editing and the other two after importing the updated models. Compare the same poses, then check the result in play. The sheet command needs Pillow.

```sh
tools/evidence.py character before
tools/evidence.py character after
tools/evidence.py sheet grip before after
```

Open `build/evidence/grip/sheet.jpg`. The original close-ups include `hand-grip.png` and `hand-grip-back.png` in each character run.

Use `tools/evidence.py review NAME` for the world and characters or `tools/evidence.py turntables NAME` for Blender views. Find individual scenery views such as `gauntlet/scenery/fork.png` under `build/evidence/NAME/` after a world review. Compare saved images when wind or shading varies between renders.

Inspect `build/evidence/NAME/gallery/`. With approval, run `tools/evidence.py publish NAME` to copy that gallery into `docs/review/` without rendering again. Inspect the diff.

## Maintaining the comparison tools

Keep Canopy's capture format and field selection in [tools/motion.py](../../tools/motion.py). The tracked files in `tools/vendor/animation/` are the source of truth for the shared scanner and player. Make changes there first and run `make check-tools`.

When updating the portable `$deliver-animation` fallback, copy `scripts/scan.py`, `scripts/review.py` and `assets/review.html` together from one tested commit. Verify all three match and run the skill's `scripts/test_motion.py`.
