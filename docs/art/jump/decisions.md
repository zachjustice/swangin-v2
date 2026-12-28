# Running jump

[Watch the jump from both cameras](jump.mp4) · [Compare the key poses](poses.jpg) · [Sprint and swing decisions](../grapple/arc/decisions.md)

The chosen take is **C, one giant step**. The foot pushing off falls behind the hips, then comes through to land. The first high knee sweeps down and back. The legs change places once, with enough room between the boots to see which one passes underneath.

## Play it in Godot

Run `make animations`, select **Running jump** and choose **Side**. Space pauses and the arrow keys step one frame. Toggle **Arena** to check the boots against the fork. The drill holds W from tick 0, taps Space at tick 14 and lets go of W at tick 85. The right boot pushes off at 12 m/s.

| Viewer frame | What to watch |
| --- | --- |
| 0014–0016 | Keep the last running step. The boot rolls off the branch while the hips take up the first part of the rise. |
| 0025 | The left knee rises above the belt. The right fist drives past shoulder height. |
| 0041–0047 | The left leg opens and sweeps down. The bent right leg passes higher, close to the hips. The arms trade places with the legs. |
| 0053–0059 | The right knee drives through, then opens into the longest step on the descent. |
| 0076–0080 | The right boot plants. The hips drop over it and the shoulders follow. |
| 0085–0086 | The left leg drives the next stride as the player releases W. |

The viewer records physics poses at 60 Hz with frame 0001 at tick 0. The movie and pose sheet show the interpolated game one frame later. The second jump in the movie uses a level test deck and the opposite foot. On that deck the boots pass with 52 cm of vertical separation. The hips drop another 11 cm after the first contact.

## Keep the timing responsive

The running pose starts on the ground-jump event with at least 89% of run speed facing forward, a sprint blend of at least 0.86 and no active burst. Choose the lower toe close to the ground. Between contacts use the rear boot. Only pin a toe already touching. Keep the [approved sprint](../grapple/arc/decisions.md) up to the input and leave the impulse, air control and camera to the existing simulation.

On level ground the [pose tracks](../../../game/scripts/explorer_running_jump.gd) put the exchange 29 ticks after launch and contact 59 ticks after launch. Holding Space spreads the extra airtime across the extension. Approaching a higher surface brings the reach forward. The collision sets the actual landing time. The jump yields to a second jump, dash, dive, hit or grapple. Check the handoff with the [motion tests](../../../tests/motion_poses.gd) and compare **Running swing** without pressing Space.

## References

The [World Athletics long jump report](https://worldathletics.org/download/download?filename=541b2212-f18d-4960-af2f-11d84609cfaa.pdf&urlslug=Men%27s+long+jump+-+2017+IAAF+World+Championships+Biomechanical+report#page=19) informed the short support phase and knee drive. The [Ventura Tigres hitch-kick diagram](https://www.venturatigres.org/wp-content/uploads/2018/04/Tigres-Bantam-Training-Program-2019.pdf#page=43) informed the two different leg paths. The running exits in [LaFAN1](https://github.com/ubisoft/ubisoft-laforge-animation-dataset#data) helped time the delayed heel and the compression after contact. [AniMotion’s gameplay jump examples](https://www.animotionx.com/en/post/animation-gameplay-essentials-episode-3-5-jumps) informed the immediate response to input. The poses are original and carry the runner straight into another stride.
