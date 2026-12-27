# Canopy Adventure

Arena only. One player, three bots. Keep faces expressive, materials weathered and action readable in natural light.

Godot 4.8 starts at `game/scenes/main.tscn` → `game/scripts/canopy.gd`.

- `duel.gd` handles rounds and input. See `duel_aim.gd` for targeting, `duel_bots.gd` for tactics.
- `climber.gd` sequences movement. See `climber_flight.gd` for jumps and steering, `climber_contact.gd` for collisions. [Cloud Circuit](docs/classic/README.md) shares `match.gd` and `actor.gd`.
- `chase.gd` steers before `chase_arm.gd` places the camera using `chase_clearance.gd` probes.
- `field_ui.gd` routes input. Drawing lives in `field_{menu,hud,hints,canvas}.gd`.
- `explorer.gd` sequences poses. See `explorer_{rig,arms,legs}.gd` for bone transforms.
- Keep deck order aligned across `grove.gd` and `forest_tree.gd`.
- Edit generators in `blender/`. **`make assets` overwrites .blend and .glb files.**

## Checks

Run `make import` in each worktree. Play with `godot --path game -- --no-save`.

- List checks with `tools/check.sh --list`. Run affected cases, e.g. `tools/check.sh poses motion feedback`. Read failures in `build/checks/`.
- For movement, use `make playtest ARGS=--drill=dash`. Check nearby transitions and compare consecutive frames from matching inputs.
- For menus, use `make interface ARGS=--current RESOLUTION=800x450`. Omit both options for all seven sizes.
- For art, compare `docs/art/` with `docs/review/` after `make review` and `make turntables` (Blender 5.3).
- At integration run `make check`. For gameplay changes inspect a full round with `make rally` and check 60 FPS with `tools/evidence.py profile live`.

Use [named recordings](README.md#gameplay-evidence) for comparisons. Reuse evidence for unchanged behavior. Keep logs and media in `build/`.

Start agents with fresh context. Share one short task list in a temp directory. Send findings and file paths instead of pasting logs.

## Project conventions

Use [GitHub Issues](docs/agents/issue-tracker.md) in `zachjustice/swangin-v2` and the five [triage labels](docs/agents/triage-labels.md). Keep one [domain context](docs/agents/domain.md) with `GLOSSARY.md` and `docs/adr/`.
