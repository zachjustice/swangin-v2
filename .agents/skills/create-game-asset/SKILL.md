---
name: create-game-asset
description: Build or refine Canopy Adventure characters, gear, props, materials and scenery in Blender and Godot.
---

# Build for the gameplay camera

Follow the [delivery guide](../../../docs/agents/delivery.md). Compare the current asset and the proposed change at the same distance, angle and lighting. Check the silhouette and visible points of contact first. Keep timing fixed while comparing shapes. Use $deliver-animation if movement changes too.

## Edit the Blender generator

Read the [asset contracts and visual references](../../../README.md#asset-contracts) for units, axes and material data.

- For characters, start in `blender/explorer.py`. Preserve UV seams and the single material. Check face orientation, normals, shape keys and mirrored weights. Test expressions on each affected species. Watch how hands grip and gear fits as the body bends, twists and stretches.
- For props and terrain, preserve pivots, scale, collision and deck order. Approach from gameplay angles. Check that players can see, reach and leave each handhold.

## Preview and export

Use Blender 5.3. Run `make -n turntables` to see the preview commands. Set `STUDIO_DIR` to a fresh absolute path. Keep `--preview` and add `--head` for faces or `--quick` to skip contact shading.

Save existing exports before rebuilding. `make explorers` rewrites all five character models, fabric and texture atlas. `make assets` also rebuilds the world. Run `make import` afterward.

## Verify in Godot

For characters, use NumPy and `python3 tools/check_rangers.py --before BASELINE_MODEL_DIR` to compare the skeletons with saved exports. Omit `--before` for structural checks alone. Compare [character renders](../../../docs/agents/evidence.md#art) and watch the same action in play. Inspect contact under load and at release.
