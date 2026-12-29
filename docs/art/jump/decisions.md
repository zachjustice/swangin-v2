# Running jump

[Original jump study](jump.mp4) · [Original pose sheet](poses.jpg) · [Sprint and swing decisions](../grapple/arc/decisions.md)

Tap **Space** or **A** at 12 m/s for a 3.25 m rise and 9 m of travel in 0.75 seconds on level ground. The original study shows the longer arc. The new jump keeps the single airborne step from take C. The foot pushing off falls behind the hips, then comes through to land. The first high knee sweeps down and back. The legs change places once, with enough room between the boots to see which one passes underneath.

In **Settings → Movement & paths**, **Jump Height** adjusts the peak from 2 to 4 m in quarter metres. **Jump Distance** adjusts level travel from 8 to 14 m in half metres. The settings apply at takeoff. A full-speed jump caps the steering target at running speed through the arc. Higher **Air Speed** settings take effect again when the arc ends. Holding jump engages the air brake, and steering, extra momentum and slopes can change where you land. A standing jump uses the original impulse.

## Play it in Godot

Run `make animations`, select **Running jump** and choose **Side**. Space pauses and the arrow keys step one frame. Toggle **Arena** to check the boots against the fork. The drill holds W from tick 0, taps Space at tick 14 and lets go of W at tick 85. The right boot pushes off at 12 m/s.

| Viewer frame | What to watch |
| --- | --- |
| 0014–0016 | Keep the last running step. The boot rolls off the branch while the hips take up the first part of the rise. |
| 0023 | The left knee rises above the belt. The right fist drives past shoulder height. |
| 0035–0039 | The left leg opens and sweeps down. The bent right leg passes higher, close to the hips. The arms trade places with the legs. |
| 0044–0048 | The right knee drives through, then opens into the longest step on the descent. |
| 0060–0064 | The right boot plants. The hips drop over it and the shoulders follow. |
| 0069 | The left leg drives the next stride. |
| 0086–0093 | The player releases W and absorbs the final braking step. |

The viewer records physics poses at 60 Hz with frame 0001 at tick 0. The **Apex** button pauses at frame 0037. Interpolated game footage shows each pose one frame later. The second jump in the original study uses a level test deck and the opposite foot.

## Keep the timing responsive

The [running arc](../../../game/scripts/climber_flight.gd) blends in between 65% and 89% of run speed. At a full run the duration is the chosen distance divided by run speed. Gravity scales with height and the inverse square of duration. The launch compensates for the first physics step and the floor contact margin. When a dash or grapple takes over during the rise, the remaining height determines the new vertical speed under ordinary gravity.

The running pose starts at 89% of run speed facing forward with a sprint blend of at least 0.86 and no active burst. Choose the lower toe close to the ground. Between contacts use the rear boot. Only pin a toe already touching. Keep the [approved sprint](../grapple/arc/decisions.md) up to the input.

The [pose tracks](../../../game/scripts/explorer_running_jump.gd) scale the leg exchange to the peak. Holding Space spreads the extra airtime across the extension. The body follows steering before contact. The collision sets the actual landing time and the hips reach lower for a downhill plant. The jump yields to a second jump, dash, dive, hit or grapple. Run `tools/check.sh air forecast motion motion-90 animations` for the [trajectory](../../../tests/air_control.gd), [pose and contact checks](../../../tests/motion_poses.gd) and viewer. Compare **Running swing** without pressing Space.

## References

The [World Athletics long jump report](https://worldathletics.org/download/download?filename=541b2212-f18d-4960-af2f-11d84609cfaa.pdf&urlslug=Men%27s+long+jump+-+2017+IAAF+World+Championships+Biomechanical+report#page=19) informed the short support phase and knee drive. The [Ventura Tigres hitch-kick diagram](https://www.venturatigres.org/wp-content/uploads/2018/04/Tigres-Bantam-Training-Program-2019.pdf#page=43) informed the two different leg paths. The running exits in [LaFAN1](https://github.com/ubisoft/ubisoft-laforge-animation-dataset#data) helped time the delayed heel and the compression after contact. [AniMotion’s gameplay jump examples](https://www.animotionx.com/en/post/animation-gameplay-essentials-episode-3-5-jumps) informed the immediate response to input. The poses are original and carry the runner straight into another stride.
