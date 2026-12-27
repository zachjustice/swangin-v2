# Canopy Adventure

Arena only, one player vs three bots. Keep faces expressive, materials weathered and action readable in daylight. No code comments or docstrings (`make lint`).

Godot 4.8 → `game/scenes/main.tscn` → `game/scripts/canopy.gd`.

- `duel.gd` handles rounds and input. See `duel_aim.gd` for targeting, `duel_bots.gd` for tactics.
- `climber.gd` sequences movement. See `climber_flight.gd` for jumps and steering, `climber_contact.gd` for collisions. [Cloud Circuit](docs/classic/README.md) shares `match.gd` and `actor.gd`.
- `chase.gd` steers before `chase_arm.gd` places the camera using `chase_clearance.gd` probes.
- `field_ui.gd` routes input. Drawing lives in `field_{menu,hud,hints,canvas}.gd`.
- `explorer.gd` sequences poses. See `explorer_{rig,arms,legs}.gd` for bone transforms.
- Keep deck order aligned in `grove.gd` and `forest_tree.gd`. Heartwood shape 0 excludes decks and trusses.
- Match `swing_trace.gdshader` array sizes to `SwingPath.MAX_STEPS + 1` and `SwingTrace.MARK_SLOTS`.
- Edit [generators](README.md#asset-contracts) in `blender/`. **`make assets` overwrites .blend and .glb files.**

## Checks

`make import` per worktree and after asset changes. Play with `godot --path game -- --no-save`. Run affected cases from `tools/check.sh --list`, then `make check` at integration. Logs in `build/checks/`.

- Movement — `make playtest ARGS=--drill=dash`. Compare adjacent transitions frame by frame with [matching inputs](README.md#gameplay-evidence).
- Gameplay — inspect `make rally`. Verify 60 FPS with `tools/evidence.py profile live` visible. Check resolution and power in `summary.json`.
- Menus — `make interface ARGS=--current RESOLUTION=800x450` or `make interface` for all sizes.
- Art — `make review` and `make turntables` (Blender 5.3). Compare `docs/art/` with `docs/review/`.

Reuse unchanged evidence in `build/`. Start agents fresh, share one temporary task list and send findings plus paths.

[Issues](docs/agents/issue-tracker.md) · [Triage](docs/agents/triage-labels.md) · [Domain](docs/agents/domain.md)
