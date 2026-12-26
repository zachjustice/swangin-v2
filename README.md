# Canopy Adventure

Swing through **Three Oaks** against Bram, Ash and Iris. Two wooden porches face a mossy fork that grows from the middle tree. There’s open air on both sides, with lower branches to catch you if you fall. The first player to **100 knockouts** wins by default.

[![A raccoon ranger swinging over the gorge at sunset](docs/swing.jpg)](docs/review/explorer-match.mp4)

[Watch a five-KO match](docs/review/explorer-match.mp4) · [Meet the five rangers](docs/review/explorer-cast.jpg) · [See the grove from above](docs/three-oaks/above.jpg) · [See the crossing from the side](docs/three-oaks/crossing.jpg)

## Play

On macOS, open **Canopy Adventure.app** in `build/delivery/` after building the game. With Godot 4.8 installed, double-click **Play Canopy Adventure.command**, run `make run`, or open `game/project.godot` and press F5.

Choose a [ranger](docs/review/explorer-cast.jpg) on the title screen with **← / →**, **A / D**, the D-pad or the arrows below the portrait. The raccoon, panda, squirrel, bear and fox all wear your green outfit when you play them. If you pick a rival’s animal, the panda takes that spot in the rival’s usual outfit. Your choice carries over to the next game.

## First swing

At the yellow porch, **hold Left Alt (Left Option on Mac) and tap W**. Keep Alt down through the first lift and dip. When the amber cue appears on the upswing, choose where to land.

- **Mossy fork** — Release Alt and coast onto the branch.
- **Blue porch** — Keep Alt down and tap W again to switch branches. Let the new swing dip, then release Alt on the next rise.

In the air, a **solid mint line** traces your jump, fall or swing. An open ring marks first contact with a surface you could stand on. You can still slide off the edge. A **red line** ending in an **×** warns of a steep face or obstacle. At a seam, the wood beside it can still catch you.

The line looks 1.5 seconds ahead by default and ends at the first contact with the arena or its boundary. It assumes you keep steering, braking and reeling the same way. Moving rivals can change the outcome.

Brackets highlight reachable grapple points. Release and press the grapple button again to switch to the highlighted grip.

Turn the camera to steer a swing, even after you lift W. Hold **Left Ctrl** to look around without turning your character or changing course. Release it to face the new view.

Short taps pick branches. Hold a direction for more than a fifth of a second to steer, or start moving before pressing Alt to steer from the start. To trim your speed, press briefly against the direction of travel after letting go. If you land on the limb just past the blue porch, press C to face the fork and walk forward onto the boards.

| While holding Alt | Where the next cast goes |
| --- | --- |
| W | Ahead |
| S | Behind on the first cast. Once attached, steer backward on the same rope. |
| A or D | Left or right |
| Q or E | Diagonally forward to the left or right |
| R | High into the canopy |
| F | Up out of a fall, with automatic reeling from below |

Each press looks for reachable wood. If the direction is clear sky, you keep your current rope. To climb out from under a porch, keep Alt down after tapping F until you clear the boards. Tap a direction for a new swing or let go and steer in.

On a gamepad with aim assist on, click the **right stick** when **Find high grip** appears. Release **RT** if you’re holding it, then press it again to catch the high branch. Hold **LB** to reel yourself up.

## Swing camera

Hold **C** to see the choices, then press **1**, **2** or **3**. Keep C down to compare them mid-swing. The upper left shows the active mode. A tap of **C** still recenters or finds a high grip.

| Shortcut | View | What changes in a turn |
| --- | --- | --- |
| C + 1 | Steady | The camera shifts into the turn and keeps the horizon level. This is the default. |
| C + 2 | Banked | The camera also leans into the turn by up to 4°. |
| C + 3 | Look ahead | The horizon stays level and the camera looks up to 5.5° ahead of your steering. |

All three pull back and widen the view as you swing faster. Turn harder to see more of the inside of the turn. Free Look eases the turn effects out. In tight spaces the camera moves closer so you can still aim past the wood.

**Settings → Swing Camera** cycles through the same views on a gamepad. The game remembers your choice. **Auto Pan** controls whether the camera follows the route when you stop aiming.

## Jumping, braking and climbing

**On the rope**, let go to coast or press **Space** (gamepad **A**) to jump off. Hold for extra height. Release the grapple button before casting again. After a Quick Cast jump, release Alt before casting again or pressing R to respawn. **S** or pulling the left stick back steers backward, even on a rope.

If you hit a branch mid-swing, jump off just after impact to spring clear, then steer back toward the lip. You can do this even if you’ve used your double jump. Catch the edge and hold **W** or push the left stick forward to climb up.

**Off the rope**, press **Space** or **A** to jump. Press again in the air for a double jump. A filled mint leaf above the dash meter means the extra jump is ready. Each successful grapple refills it, and jumping off the rope keeps it available.

**Hold V** (gamepad **B**) to slow a swing or glide without using your jump. Holding the jump button after takeoff also eases you into a glide. The brake slows sideways drift. If you’re already falling faster than **5 m/s**, the brake eases you back toward that speed. The gauge above your head shows up to 30 seconds of braking. Release to recharge one second per second.

Steer with **WASD** or the left stick while falling. Full input reaches the same **12 m/s** as running, even with the brake held. A fast swing or dash can carry you faster. After releasing the rope, steer across your flight to turn with speed, pull back to stop, or let go of the direction to coast.

Keep running through a landing when there's room for the next stride. On narrow edges and very fast landings, your ranger slows down to find their footing. Let go to stop. Active dashes and taut swings keep their momentum. On a slow landing at a steep edge, release the direction to plant your feet. This also works with a slack rope.

Let go of the rope and steer into wood as you fall to catch it. Use the left stick on a gamepad for the same movements.

| Where you catch | Move | Leave |
| --- | --- | --- |
| Deck or branch edge | A/D to shimmy, W to pull up, or Space to pull up at rest | Tap S to drop. Press Space while moving sideways or holding S to jump clear. |
| Trunk or branch side | W/S to climb up or down, A/D to move around | Space to jump away |

You can cast a new rope from either hold. If a railing blocks a pull-up, shimmy to a clear spot or press jump again to push off. The default 2.5× climb speed takes you up a trunk at 7 m/s.

## Other controls

- **Move** — Face the camera’s heading. Use W to run forward, A/D to strafe, or S to back up. The left stick works too.
- **Aim** — Look and steer a swing with the mouse or right stick. Press C or click the right stick to recenter or find high wood from a low branch.
- **Manual swing** — Hold left mouse, F or RT. Reel in with Q or LB and let line out with E or RB. When using Alt to swing, adjust the line with the mouse wheel.
- **Strike** — Hold right mouse or LT to track a rival. Dash with Shift or X.
- **Score** — Reach 10 m/s and hit a rival moving more than 0.5 m/s slower. Either player’s shield forces a bounce.

**How to Play** lists the keyboard and gamepad controls. To change **Free Look**, **Quick Cast** or **Air Brake**, open **Settings → Keybindings**, select the action and press an unused letter, number, Ctrl or Alt. Picking another action’s key swaps the two. Press Esc to cancel. If you already used V for another action, check Air Brake here for the assigned key.

## Tuning a round

Open **Settings → Movement & paths** from the title screen or the pause menu. Drag a slider, click its − or +, or use the left and right keys or D-pad. Changes apply immediately and are saved when you leave the page. **Reset defaults** restores just this page.

- Adjust air speed and how quickly you change direction.
- Set braked descent, sideways drag, brake duration and recharge rate.
- Change how fast you climb, shimmy and pull up.
- Set the flight path to look 0.5 to 3 seconds ahead or switch it off.

**Settings → Round target** offers 5, 10 or 100 KOs and endless play. The round target and rival difficulty take effect next round.

## Development

Run `make import` once per worktree and again after changing assets. List checks with `tools/check.sh --list` and run a few by name, e.g. `tools/check.sh air swing release`. Use `make check` for the full suite. Each run writes `build/checks/results.tsv` and individual logs.

Test the check runner and recording tools with `python3 -m unittest discover -s tests`.

### Gameplay evidence

Use a fresh name for each run. Record before editing, then repeat the same drill, camera and resolution after editing.

```sh
tools/evidence.py record first --drill dash --side
tools/evidence.py record second --before first
tools/evidence.py frames second dash 14
```

Open `build/evidence/second/index.html` to step through both recordings. Keep both folders together. `dash-14.jpg` shows ticks 14–17 with the first run on top. Each folder includes the MP4, per-tick CSV, logs and `summary.json`. Rebuild the viewer from saved runs with `tools/evidence.py report second --before first`.

Recording and frame extraction need FFmpeg or the Python package `imageio-ffmpeg`. Omit `--drill` for all drills. Use `--observe` only to capture a baseline that fails assertions. It reports differences without failing the run.

Use `tools/evidence.py profile live` for separate stress and match timings at 1080p. Keep the window visible. Check the 3D resolution and power source in `build/evidence/live/summary.json`. Record power manually if unavailable.

### Direct Godot checks

Run `make playtest` to exercise 15 movement sequences and save per-tick input outcomes, camera positions and joint positions in `build/motion/run.csv`. Run `make motion-record` to record the same checks to `build/motion/take.avi` and `take.csv`. Both accept `ARGS="--drill=trunk --side"` for a close view of one sequence. Omit `--side` for the normal camera.

For an uninterrupted match, `make rally` records a five-KO round with simulated keyboard and mouse inputs in `build/motion/rally.avi`. It starts at the title screen and chains double jumps, grapple recoveries, a ledge leap and a climb against all three bots. These recordings run at a fixed 60 Hz. Set `MOTION_DIR` to keep another take.

`make record` saves `build/gauntlet/bout.avi` and `make stills` writes to `build/gauntlet/match/`. For live timings, `make profile` (stress) and `make profile ARGS=--match` each replace `build/gauntlet/frames.csv`.

See the [Three Oaks traversal report](docs/three-oaks/morning.md) for the changes, [matched replays](docs/three-oaks/traversal.md) and remaining playtests. To compare the optional [release marker](docs/three-oaks/release.md) with the usual path, run `godot --path game -- --no-save --release-preview`.

The [project guide](AGENTS.md) covers testing and visual review. See the [movement playtest](docs/three-oaks/timberline.md) for the camera comparison, landing checks and recovery drills, and the [Three Oaks playtests](docs/three-oaks/integration.md) for earlier results. On macOS, `make bundle` uses Godot 4.8 export templates to create a locally signed app and ZIP in `build/delivery/`.

`make check` uses a short five-KO round for the recorded match. To play through the full default target with simulated input after import, run `godot --headless --path game --fixed-fps 60 --script ../tests/bout.gd -- --regular --seed=16 --target=100 --no-save`.
