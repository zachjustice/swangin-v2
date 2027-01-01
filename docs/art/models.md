# Ranger models and props

Edit the Blender generator that produces the affected GLB. Check the [asset contracts](../../README.md#asset-contracts) for units, axes and packed material data. Save the current exports and protect existing changes to both `.blend` and `.glb` files before rebuilding.

## Rangers

Start in [blender/explorer.py](../../blender/explorer.py). Check the silhouette against the [portraits](ranger-heads/index.html) and follow the [body study](ranger-body/index.html) through rope contact. Keep the single material, UV seams and mirrored weights. Inspect face orientation, normals and expression shape keys on each affected species.

For Blender 5.3 previews, use `make -n turntables` to find the command for one ranger. Set `STUDIO_DIR` to a fresh absolute path. Keep `--preview`, add `--head` for faces or `--quick` to skip contact shading.

`make explorers` rewrites all five models, fabric and the texture atlas. Run `make import` afterward. With NumPy, use `python3 tools/check_rangers.py --before BASELINE_MODEL_DIR` against the saved GLBs to check joint order and inverse binds. Omit `--before` for structural checks alone.

Run `tools/check.sh cast motion canyon sunreach` for changes that affect the rig. In the [character renders](../agents/evidence.md#art), inspect the thumb around the loaded rope and straps against the bent torso. Watch the [release into flight](momentum/decisions.md) for clipping.

If a glove slips, check what moves relative to what. For mesh deformation inspect [skinning weights for the paw](../../blender/explorer_paws.py). If the whole hand moves off the rope, trace the palm through `explorer_arms.gd`, `explorer_rig.gd` and `tether.gd`.

## Props

Trace the model from its Godot placement back to the generator in `blender/`. Preserve the pivot, scale and [`Motion` UV layer](../../README.md#asset-contracts). Its coordinates control surface type and animation weight. Use `make -n assets` to find the affected generator. Running the full target also rebuilds the rangers, scenery models and lighting. Run `make import` after exporting. Check collision, shadows and occlusion from the approach and the reverse route.
