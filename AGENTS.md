# Canopy Adventure

Arena only. One player, three bots. Keep faces expressive, materials weathered and action readable in natural light.

Godot 4.8 starts at `game/scenes/main.tscn` → `game/scripts/canopy.gd`.

- `duel.gd` (rounds and bots) extends `match.gd` (collisions). `climber.gd` (movement) extends `actor.gd`. [Cloud Circuit](docs/classic/README.md) shares both base scripts.
- Keep deck order aligned across `grove.gd` and `forest_tree.gd`.
- `chase.gd` controls the camera. `explorer.gd` poses the rig. `field_ui.gd` draws menus and HUD.
- Edit generators in `blender/`. **`make assets` overwrites .blend and .glb files.**

## Checks

- `make check` imports assets and runs headless tests (`build/checks/`).
- After import, play without saves via `godot --path game -- --no-save`.
- `make interface` checks menus at five sizes.
- Refresh `docs/review/` with `make review` (Godot) and `make turntables` (Blender 5.3). Compare against `docs/art/`.
- For fixed-step captures in `build/gauntlet/`, use `make record` (`bout.avi`) or `make stills` (`match/`).
- Check 60 FPS with `make profile` (stress) and `make profile ARGS=--match`. Record power source and 3D resolution. Each run replaces `build/gauntlet/frames.csv`.

## Agent skills

### Issue tracker

Use GitHub Issues in `zachjustice/swangin-v2`. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Use a single-context layout with `GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
