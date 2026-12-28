# Models and rigging

Edit the Blender generator that produces the affected GLB. Check the [asset contracts](../../../../README.md#asset-contracts) for units, axes and packed material data. Save the current exports and protect existing changes to both `.blend` and `.glb` files before rebuilding.

## Rangers

Start in `blender/explorer.py`. Check the silhouette against the [portraits](../../../../docs/art/ranger-heads/index.html) and follow the [body study](../../../../docs/art/ranger-body/index.html) through rope contact. Keep the single material, UV seams and mirrored weights. Inspect face orientation, normals and expression shape keys on each affected species.

For Blender 5.3 previews, use `make -n turntables` to find the command for one ranger. Set `STUDIO_DIR` to a fresh absolute path. Keep `--preview`, add `--head` for faces or `--quick` to skip contact shading.

`make explorers` rewrites all five models, fabric and the texture atlas. Run `make import` afterward. With NumPy, use `python3 tools/check_rangers.py --before BASELINE_MODEL_DIR` against the saved GLBs to check joint order and inverse binds. Omit `--before` for structural checks alone.

Run `tools/check.sh cast poses motion` for changes that affect the rig. In the [character renders](../../../../docs/agents/evidence.md#art), inspect the thumb around the loaded rope and straps against the bent torso. Watch the release and next stride for clipping. Wrist traces cannot establish finger contact.

## Props

Trace the model from its Godot placement back to the generator in `blender/`. Preserve the pivot, scale and Motion UVs. Use `make -n assets` to find the affected generator. Running the full target also rebuilds the rangers, scenery models and lighting. Reimport after exporting. Check collision, shadows and occlusion from the approach and the reverse route.
