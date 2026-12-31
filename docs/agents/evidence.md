# Capture and compare changes

**When to use this file**

Use this guide when capturing, comparing or publishing evidence of changes to the game's appearance, motion, behavior or performance.

Run commands from the repo root. Each new capture needs a unique name under `build/evidence/`. Run one Godot command at a time per worktree. Reuse recordings when the inputs match. Keep the original files so you can reproduce the result.

## Live play

A human can run `make run ARGS=--debug-log` while screen recording with audio. The recording along with the debug output is a useful tool for feedback. 

Each `PLAY` line contains one JSON record. To save a Sunreach session from launch, use a fresh name in place of `NAME`.

```sh
mkdir -p build/evidence
make run ARGS="--sunreach --no-save --debug-log" | sed -n 's/^PLAY //p' > build/evidence/NAME.jsonl
```

The session record identifies the build and physics rate. Each active tick pairs the inputs before movement with the resulting ranger, camera, rope and contact data. Positions are in meters, speed in meters per second and camera rotation in radians.

For an interrupted run, find `release` in `events`. Follow `first_contact` and `landing`, then check `speed`, `lost_footing` and `grip_change` over the next few ticks. A ranger can touch down running and catch a ledge moments later.

## Motion

Use `tools/evidence.py` for both measurements and replay. It checks the capture settings and verifies that the recordings cover the requested scripted actions (drills) before calling the [bundled tools](../../tools/vendor/animation/). For replay it also checks frame offsets. No installed skill is required.

Choose a drill with `tools/evidence.py drills`. Before editing, save a trace and record the views needed to judge the change. The trace logs movement and camera data at each physics tick. The animation viewer shows one pose per tick, starting at frame 0001 for tick 0. This running jump example uses chase to judge the move in play and side to inspect the leg exchange. Omit `--drill stride` to capture all drills.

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

Missing drills or unexpected changes in movement, grip, actions or camera settings fail the comparison. To compare saved runs, use `tools/evidence.py scan base next --out build/stride.json`. Use `--observe` only when recording a reference before the change if the original version already fails.

For an intentional measurement change, specify when and by how much. Repeat the original `trace` with a fresh name and omit `--before`. For a field of view change, append `--allow fov` to both `scan` and `packet`. Compare the `fov` columns in both `run.csv` files against the target. An allowed field can change by any amount or stay unchanged. Once the trace passes, repeat the original recordings with fresh names and omit `--before`.

Capture assertions and input checks still apply with `--allow`. If you change the input scripts, record both versions with the same scripts.

Use `frames` for four consecutive frames. Use `packet` to build a synchronized comparison. Each take groups the camera recordings for one version. After each `--take`, give the version name and list its recordings in the same camera order.

```sh
tools/evidence.py frames new-chase stride 34
tools/evidence.py packet jump --drill stride --focus 36 --take Original chase side --take Candidate new-chase new-side --no-sheets
tools/evidence.py brief jump
```

- Start with the cached comparison summary from `brief`. Older recordings may lack input details. If you edit markers or limits in `takes.json`, run `tools/evidence.py brief jump --refresh --no-sheets`.
- Watch at normal speed. Check where the force enters, how the rest of the body follows and when the player can redirect the move. Step through contact and the transition out. A wrist trace alone cannot establish finger contact.
- Physics tick 36 appears as viewer frame 0037 at the [default jump's Apex marker](../art/jump/decisions.md). If the arc changes, find where `v_y` crosses zero from above in the new trace. Check the time to apex and the leg exchange there. If defaults move, revisit the [viewer marker](../../tools/animations.gd), [viewer test](../../tests/animation_viewer.gd) and [pose checks](../../tests/motion_poses.gd).
- Movies require FFmpeg or imageio-ffmpeg. For side-by-side image sheets, use Python with Pillow 10.1+ and omit `--no-sheets`. Sheets use the first camera in each take.

## Art

For [rangers](../art/models.md), run the first command before editing and the other two after importing the updated models. Compare the same poses, then check the result in play. The sheet command needs Pillow.

```sh
tools/evidence.py character before
tools/evidence.py character after
tools/evidence.py sheet grip before after --views hand-grip hand-grip-back
```

Open `build/evidence/grip/sheet.jpg`. The original close-ups include `hand-grip.png` and `hand-grip-back.png` in each character run.

Use `tools/evidence.py review NAME` for [Three Oaks](../art/three-oaks.md) and characters or `tools/evidence.py turntables NAME` for Blender views. Find individual scenery views such as `gauntlet/scenery/fork.png` under `build/evidence/NAME/` after a world review. Compare saved images when wind or shading varies between renders.

Inspect `build/evidence/NAME/gallery/`. With approval, run `tools/evidence.py publish NAME` to copy that gallery into `docs/review/` without rendering again. Inspect the diff.

## Performance

Run `tools/evidence.py profile NAME` with a fresh name before and after the change. Keep the window visible. Match the arena, device, power, graphics settings and actual 3D resolution. For both the stress test and the round, compare FPS, p95 frame time and frames over 25 ms in each `summary.json` against the 60 FPS goal. Fixed-rate recordings cannot establish live performance.

## Maintaining the comparison tools

Keep Canopy's capture format and field selection in [tools/motion.py](../../tools/motion.py). The tracked files in `tools/vendor/animation/` are the source of truth for the shared scanner and player. Make changes there first and run `make check-tools`.

For a portable `$deliver-animation` release, take the three shared files from one tested commit. Check the installed copy separately from the game build.

```sh
(
  set -e
  skill="${CODEX_HOME:-$HOME/.codex}/skills/deliver-animation"
  for file in scripts/scan.py scripts/review.py assets/review.html; do
    cmp "tools/vendor/animation/$file" "$skill/$file"
  done
  python3 -B "$skill/scripts/test_motion.py"
)
```
