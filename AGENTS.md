# Canopy Adventure

This game is about buttery smooth momentum-based movement in a visually engaging environment. Prioritize details that are visible during gameplay. Make fast movements, weight shifts, and available grapple anchors easy to read. Animations and character reactions to the environment should be realistic and impactful.

Keep movement, animation, camera behavior and grapple physics consistent across Sunreach and High Canyon. Sunreach is solo with weapons disabled. High Canyon is practice with weapons and bots. Check both maps when changing shared systems.

Keep faces expressive, materials weathered and action readable in each arena's own light. No code comments or docstrings (`make lint`).

Keep updates brief. Share decisions that affect the result, findings that change the plan and visual milestones.

For changes to the game itself, follow the [delivery guide](docs/agents/delivery.md) to plan, review and test the work. Use [capture and comparison](docs/agents/evidence.md) when recording, comparing or publishing game evidence. Skip both guides for docs-only or tests-only changes.

- $deliver-issue coordinates GitHub scope and integration.
- $deliver-animation handles motion, timing and contact. Check [approved movement](#movement) and use [project measurements and replay](docs/agents/evidence.md#motion).
- [$create-game-asset](.agents/skills/create-game-asset/SKILL.md) guides visual design. For implementation, see [rangers and props](docs/art/models.md).

Godot 4.8 → `game/scenes/main.tscn` → `game/scripts/canopy.gd`.

- `duel.gd` handles rounds and input. See `duel_aim.gd` for targeting and `duel_bots.gd` for tactics. Check [combat requirements](docs/combat-requirements.md) against the active mode before applying round rules.
- `climber.gd` sequences movement. See `climber_flight.gd` for jumps and steering, `climber_contact.gd` for collisions.
- `chase.gd` steers before `chase_arm.gd` places the camera using `chase_clearance.gd` probes.
- `field_ui.gd` routes input. Drawing lives in `field_{menu,hud,hints,canvas}.gd`.
- `explorer.gd` sequences poses. See `explorer_{rig,arms,legs}.gd` for bone transforms.
- `sunreach.gd` and `canyon.gd` both extend `grove.gd`. Check inherited behavior before changing either map.
- Match `swing_trace.gdshader` array sizes to `SwingPath.MAX_STEPS + 1` and `SwingTrace.MARK_SLOTS`.

## Movement

Before retuning motion, check the approved [running jump](docs/art/jump/decisions.md), [standing jump and fall](docs/art/standing-jump/decisions.md), [swing and recast](docs/art/grapple/arc/decisions.md) or [weight and momentum](docs/art/momentum/decisions.md). In `make animations`, compare the chase and side views at normal speed, then step through contact. Frame 0001 is physics tick 0.

Run `make import` in a new worktree and after asset changes. Use `tools/check.sh sunreach canyon` for both maps. For a live Sunreach check, start on the south limb with `make sunreach`. Release Alt and press Backspace to reset.

- **To cross the fork**, hold **Left Alt** (Mac **Left Option**) and tap **W**. Keep Alt down. Tap W again as you rise, roughly 1.6 seconds later. On the next rise, release Alt and hold W to land running.
- **To fly through the hollow**, start from the same spot, hold Alt and tap **Z** to swing diagonally left. Tap **W** on the rise and again in the opening. Mint brackets mark the target anchor for a forward recast. Watch its centre dot or the offscreen arrow turn gold on the rise.

## Asset contracts

Edit generators in `blender/`. **`make assets` overwrites .blend and .glb files.** Protect existing changes and use the narrowest target in the [README](README.md#rebuild-assets).

- Ranger meshes use metres and Blender +Y forward. Face measurements use mm above the chin. Vertex RGB is linear, alpha selects finish. Canopy props store per-vertex data in a UV layer named `Motion`. U selects the surface type. Blender V stores 1 − animation weight, so V = 0 gives full weight.
- Keep layer order identical in `tools/surface_maps.gd` and `surface.gdshaderinc`. RGB packs normal XY and roughness. EXRs supply ambient light and reflections. The directional light supplies sun and shadows.
- Sunreach uses the exported Heartwood triangles for the playable surface. The footholds and assisted anchors in `game/scripts/sunreach.gd` project onto that surface. The branching and root forms draw on [SCATTER](https://www.woodlandtrust.org.uk/about-us/what-we-do/research-and-evidence/scatter-project/), including [laser scans](https://zenodo.org/records/11658042) and [field footage](https://zenodo.org/records/12537511).

## Project workflow

[Issues](docs/agents/issue-tracker.md) · [Triage](docs/agents/triage-labels.md) · [Domain](docs/agents/domain.md)
