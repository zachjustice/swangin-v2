# Canopy Adventure

This game is about buttery smooth momentum-based movement in a visually engaging environment. Prioritize details that are visible during gameplay. Make fast movements, weight shifts, and available grapple anchors easy to read. Animations and character reactions to the environment should be realistic and impactful.

Maps set only the environment and whether three bots join the player. All maps share the full arsenal, controls, movement, animations, camera behavior and grapple physics.

Keep faces expressive, materials weathered and action readable in each arena's own light. No code comments or docstrings (`make lint`).

Keep updates brief. Share decisions that affect the result, findings that change the plan and visual milestones.

For changes to the game itself, follow the [delivery guide](docs/agents/delivery.md) to plan, review and test the work. Use [capture and comparison](docs/agents/evidence.md) when recording, comparing or publishing game evidence. Skip both guides for docs-only or tests-only changes.

- $deliver-issue coordinates GitHub scope and integration.
- $deliver-animation handles motion, timing and contact. Check [approved movement](README.md#development) and use [project measurements and replay](docs/agents/evidence.md#motion).
- [$create-game-asset](.agents/skills/create-game-asset/SKILL.md) guides visual design. For implementation, see [rangers and props](docs/art/models.md) or [Three Oaks scenery](docs/art/three-oaks.md).

Godot 4.8 → `game/scenes/main.tscn` → `game/scripts/canopy.gd`.

- `duel.gd` handles rounds and input. See `duel_aim.gd` for targeting, `duel_bots.gd` for tactics.
- `climber.gd` sequences movement. See `climber_flight.gd` for jumps and steering, `climber_contact.gd` for collisions. [Cloud Circuit](docs/classic/README.md) shares `match.gd` and `actor.gd`.
- `chase.gd` steers before `chase_arm.gd` places the camera using `chase_clearance.gd` probes.
- `field_ui.gd` routes input. Drawing lives in `field_{menu,hud,hints,canvas}.gd`.
- `explorer.gd` sequences poses. See `explorer_{rig,arms,legs}.gd` for bone transforms.
- For Three Oaks geometry, check [deck order, anchors and collision](docs/art/three-oaks.md#preserve-the-route).
- Match `swing_trace.gdshader` array sizes to `SwingPath.MAX_STEPS + 1` and `SwingTrace.MARK_SLOTS`.
- For exported models, edit [generators](README.md#asset-contracts) in `blender/`. **`make assets` overwrites .blend and .glb files.**

[Issues](docs/agents/issue-tracker.md) · [Triage](docs/agents/triage-labels.md) · [Domain](docs/agents/domain.md)
