# Canopy Adventure

This game is about buttery smooth momentum-based movement in a visually engaging environment. Prioritize details that are visible during gameplay. Make fast movements, weight shifts, and available handholds easy to read. Animations and character reactions to the environment should be realistic and impactful.

Arena only, one player vs three bots. Keep faces expressive, materials weathered and action readable in daylight. No code comments or docstrings (`make lint`).

Follow the [delivery guide](docs/agents/delivery.md) to plan, review and test changes. See [capture and comparison](docs/agents/evidence.md) for recordings, renders and publication.

- $deliver-issue coordinates GitHub scope and integration.
- $deliver-animation handles motion, timing and contact. Use `tools/evidence.py` for both measurement and replay.
- [$create-game-asset](.agents/skills/create-game-asset/SKILL.md) covers visual direction, models, rigging, procedural scenery, lighting and shaders.

Godot 4.8 → `game/scenes/main.tscn` → `game/scripts/canopy.gd`.

- `duel.gd` handles rounds and input. See `duel_aim.gd` for targeting, `duel_bots.gd` for tactics.
- `climber.gd` sequences movement. See `climber_flight.gd` for jumps and steering, `climber_contact.gd` for collisions. [Cloud Circuit](docs/classic/README.md) shares `match.gd` and `actor.gd`.
- `chase.gd` steers before `chase_arm.gd` places the camera using `chase_clearance.gd` probes.
- `field_ui.gd` routes input. Drawing lives in `field_{menu,hud,hints,canvas}.gd`.
- `explorer.gd` sequences poses. See `explorer_{rig,arms,legs}.gd` for bone transforms.
- Keep deck order aligned in `grove.gd` and `forest_tree.gd`. Heartwood shape 0 excludes decks and trusses.
- Match `swing_trace.gdshader` array sizes to `SwingPath.MAX_STEPS + 1` and `SwingTrace.MARK_SLOTS`.
- For exported models, edit [generators](README.md#asset-contracts) in `blender/`. **`make assets` overwrites .blend and .glb files.**

[Issues](docs/agents/issue-tracker.md) · [Triage](docs/agents/triage-labels.md) · [Domain](docs/agents/domain.md)
