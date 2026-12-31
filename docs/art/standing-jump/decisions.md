# Standing jump and fall

[Watch the jump and fall](jump.mp4) · [Key poses](poses.jpg) · [All five characters](models.jpg) · [Running jump](../jump/decisions.md)

The ranger pushes off with both feet and throws both arms up. At the apex the heels fold under the body, with one knee slightly higher and the tail swung aside. The full tuck keeps both boots visible. In the lower tuck the trailing knee stayed low enough to suggest a running step.

On a drop, the ranger looks down and spreads both arms. The faster the fall, the more the gloves and tail rise. Forward speed carries the boots back. The free leg trails on the opposite side from the standing jump so the chase camera can see both legs. The feet reach for the ground as it approaches. The toes plant first, then the hips and shoulders absorb the impact.

## Inspect the porch landing

Run `make animations`, choose **Standing jump** or **Fall**, and press **Side**. Toggle **Arena** to see the porch. Space pauses and the arrows step one frame. **Jumping** and **Falling** jump directly to the two airborne poses.

| Clip | Viewer frames at 60 Hz | What to watch |
| --- | --- | --- |
| Standing jump | 013–026 | The knees bend on the input tick. The heels lift as the arms accelerate upward. |
| Standing jump | 042 | Both knees gather. The boots are about 26 cm apart front to back. |
| Standing jump | 071–077 | Both toes plant on 072. The hips keep sinking for five ticks. |
| Fall | 048 | The near glove clears the eyes. The boots stay apart as the arms balance the body. |
| Fall | 068–075 | Both toes plant on 069. The hips reach their lowest point six ticks later. |

Viewer frame 0001 shows physics tick 0. The movie and sheet show the interpolated game one frame later. The movie finishes with a run off the edge of the porch.

## Reproduce the motion

The [standing pose](../../../game/scripts/explorer_vertical.gd) starts on a grounded jump below 0.8 m/s of horizontal speed. The `single` scripted action presses Space on tick 12 and releases it on tick 17. The `fall` scripted action starts 14 m over the porch with no input. Run `make playtest ARGS=--drill=single` or `make playtest ARGS=--drill=fall` to check the [poses and foot contact](../../../tests/motion_poses.gd).

Run `make playtest ARGS=--drill=drift` to start moving forward just before the apex and fall past the porch. The tuck eases out as the ranger gains speed. Pressing Jump and Dash together gives the dash the first pose.

The takeoff stays on the existing impulse. The landing follows the predicted time to the floor until collision sets the actual contact tick. Jumping again during the crouch carries its bend into the next push. Air jumps, grapples, dashes and deliberate dives interrupt the pose.

The [vertical jump study](https://pmc.ncbi.nlm.nih.gov/articles/PMC11368957/) informed the arm drive. The [LaFAN1](https://github.com/ubisoft/ubisoft-laforge-animation-dataset) two-foot hops informed the order of toe contact and hip compression. [AniMotion’s jump examples](https://www.animotionx.com/en/post/animation-gameplay-essentials-episode-3-5-jumps) informed the immediate response to input. The poses and timings are authored for this rig.
