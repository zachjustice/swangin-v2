---
name: create-game-asset
description: Build or refine Canopy Adventure characters, gear, props, materials and scenery through Blender export and Godot import.
---

# Build for the chase camera

Use the [shared loop](../../../docs/agents/delivery.md). Start with the silhouette, visible attachment or reachable surface and a demanding pose. Match reference angle, distance and daylight before tuning small details. Keep timing fixed for a shape study. Add $deliver-animation for changes in movement.

- **Characters.** Compare [heads and body](../../../docs/art/ranger-body/decisions.md). Edit blender/explorer.py and its mesh, face, paws, costume, tail or fabric modules. Preserve metres, Blender +Y forward, facial measurements in mm above chin, linear vertex RGB, finish alpha, UV seams and the single material. Check winding, normals, shape keys and mirrored weights. Fit the thumb web to the loaded rope, straps and pack to compressed and twisted poses. Check blink and effort on every affected species.
- **Props and terrain.** Use the owning generator and [asset contracts](../../../README.md#asset-contracts). Preserve pivots, scale, Motion UVs, collision and deck order. Check approach, occlusion, handhold reach and escape against grove, boughs, decks, traverse and view as applicable.
- **Generate.** Blender 5.3. Use `make -n turntables` for preview commands. Keep --preview, use --head for faces or --quick for drafts without contact shading. Use STUDIO_DIR with a fresh absolute path. For final models protect existing sources first. `make explorers` rewrites all five .blend and .glb pairs, fabric and atlas. `make assets` also rebuilds the world. Run `make import` afterward.
- **Validate.** With NumPy run `python3 tools/check_rangers.py --before BASELINE_MODEL_DIR` against saved exports. Omit --before for structural checks alone. Run `tools/check.sh cast poses motion`. Use the [named character render](../../../docs/agents/evidence.md#art) and matched gameplay. Inspect the most compressed pose and release, gear clearance, expression and silhouette. For finger contact use visible rope detail or a dedicated probe. Wrist traces alone are insufficient.
