# Running cast and swing

These are the choices approved for [issue 12](https://github.com/zachjustice/swangin-v2/issues/12). Use the [five poses](poses.png) and [motion study](index.html) for the silhouettes. The revised two-knee lift below supersedes pose 4 in the original drawing.

| Decision | What to preserve | Where to check |
| --- | --- | --- |
| Sprint C | At speed, keep the spine about 30° forward through foot contact and leg recovery. Keep the knees low, recover the heel late and drive the fist to shoulder height. | Running swing, frames 0011–0024, especially 0016 |
| Launch | Run off the lip directly into the reach and follow-through. Reserve the extended arms for the launch. | Running swing, frames 0024–0033 |
| Rope goes taut | Load the shoulders first. The hips follow and both feet trail past the bottom of the swing. | Running swing, frames 0072 and 0124 |
| Knee delay | Both knees lift together with a small lead. The chosen 34 ms sample corresponds to two ticks between the thighs crossing 45°. Preserve the high final tuck. | Running swing, frames 0140, 0142, 0146 and 0185 |
| Release | Open the hands on input. Carry the tuck briefly into flight before unfolding. | Running swing, frames 0186–0200 |
| Held reversals | Keep both hands planted under continuous load. Let the legs lower and trail through each change of direction. | Held swing, frames 0246, 0489, 0732 and 0975 |
| Recast | Keep the boots moving smoothly through the new cast in free flight. | [Swing pose checks](../../../../tests/swing_poses.gd), cast, release and recast at ticks 32, 42 and 45 |

Watch at normal speed in gameplay and from the side. Use `make animations` to step the recorded clips. At 60 Hz, viewer frame 0001 is physics tick 0. These frame numbers describe the recorded inputs. Swing speed and rope length determine pose timing in play.

The knee setting is a blend weight of 0.2 in [explorer_swing.gd](../../../../game/scripts/explorer_swing.gd). Check a gentle sway and a quiet hang alongside fast and long swings. Preserve the original trajectory, release velocity and contact timing.
