# Environment and rendering

## Compose for movement

Watch the route in both directions. Frame the approach with nearby branches, keep the reachable edge distinct in the middle distance and use a distant landmark to orient the return. Judge scale and spacing against the ranger's reach. Check the fastest camera turn for foliage crossing the ranger or hiding the next grip.

If the fork disappears against the canopy, compare a gap in the crown, a sweep of leaves pointing toward the fork and lower contrast behind it. In the same approach, find the first frame where the landing is clear. Check the result at speed.

## Find the source

| What needs to change | Where to start |
| --- | --- |
| Tree shape | In `game/scripts/`, start with `forest_giant.gd` for the WEST, EAST and FORK sites or `forest_stand.gd` for the remaining trees. Check `forest_landing.gd` for decks. |
| Bark, leaves or timber | Trace material bindings in `forest.gd` to `game/shaders/forest_*.gdshader`. For foliage blocking aim, inspect `clear_aim` and the leaf shader's `sightline` parameter. |
| Scene lighting or atmospheric depth | Check `valley.gd` and compare the existing light settings. Use the [lighting and surface targets](../../../../README.md#asset-contracts) when changing baked inputs. |

Use geometry for silhouettes and contacts. Use shaders for surface response and wind. Check vertex colors and UVs before repurposing a channel. In `forest_leaves.gdshader`, vertex alpha controls both flutter and tip color. Check that moving foliage stays attached and distant detail holds up without shimmer. Godot-only edits can skip Blender.

## Preserve the route

`forest_tree.gd` builds both anchors and collision from the branch surfaces in `forest_sweep.gd`. For a visual fix, leave those surfaces alone. Even with a fixed seed, changing leaf counts in `_bouquet` shifts later random draws and can move colliders. Resize or reorient leaf cards while preserving the random sequence.

Match deck order to `grove.gd` and keep decks and trusses out of Heartwood shape 0. Check reach, landing and escape in play. Select relevant cases from `tools/check.sh grove boughs decks traverse view sightlines`.

## Rendering cost

Run `tools/evidence.py profile NAME` with fresh names before and after, keeping the window visible. Match device, power, graphics profile and actual 3D resolution. Compare stress and match FPS, p95 frame time and frames over 25 ms in each `summary.json` against the 60 FPS goal.

If performance drops, isolate one cost at a time. Look for overlapping leaf cards, extra shadow casters or distant geometry that could use a coarser mesh in `forest_mesh.gd`. Use `tests/render_cost.gd` for diagnosis and repeat the live profile to confirm the fix.
