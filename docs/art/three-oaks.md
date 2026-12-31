# Three Oaks scenery

## Compose for movement

For the fork, play the [first swing](../../README.md#first-swing) from the yellow porch. Hold Alt, tap W and release on the amber upswing. Can you pick out the landing before you need to let go?

If the fork disappears against the canopy, try a gap in the crown, a sweep of leaves pointing toward the fork or lower contrast behind it. The [world review](../agents/evidence.md#art) includes a fixed view for diagnosis. Verify the change on the same swing, then check the eastern crossing and return for new obstructions.

## Find the source

| What needs to change | Where to start |
| --- | --- |
| Tree shape | In `game/scripts/`, start with `forest_giant.gd` for the WEST, EAST and FORK sites or `forest_stand.gd` for the remaining trees. Check `forest_landing.gd` for decks. |
| Bark, leaves or timber | Trace material bindings in `forest.gd` to `game/shaders/forest_*.gdshader`. For foliage blocking aim, inspect `clear_aim` and the leaf shader's `sightline` parameter. |
| Scene lighting or atmospheric depth | Check `valley.gd` and compare the existing light settings. Use the [lighting and surface targets](../../README.md#asset-contracts) when changing baked inputs. |

In [the leaf shader](../../game/shaders/forest_leaves.gdshader), vertex alpha controls both flutter and tip color. Check that the leaves stay attached in wind and hold up at distance. Godot-only edits can skip Blender.

## Preserve the route

[forest_tree.gd](../../game/scripts/forest_tree.gd) builds both anchors and collision from the branch surfaces in `forest_sweep.gd`. Even with a fixed seed, changing leaf counts in `_bouquet` shifts later random draws and can move colliders. For a visual fix, resize or reorient leaf cards while preserving the random sequence. Give new decoration its own random stream if it would affect playable geometry.

Keep deck order consistent between `forest_tree.gd` and `grove.gd`. Keep decks and trusses out of Heartwood shape 0. Use `tools/check.sh swing` for fork landings. Select other relevant cases from `tools/check.sh grove boughs decks traverse homebound view sightlines`.

If [live frame times](../agents/evidence.md#performance) regress, isolate one cost at a time. Look for overlapping leaf cards, extra shadow casters or distant geometry that could use a coarser mesh in `forest_mesh.gd`. Use [render_cost.gd](../../tests/render_cost.gd) for diagnosis and repeat the live profile to confirm the fix.
