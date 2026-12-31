# Weight and momentum

Make the ranger’s weight and momentum visible through every hit, hold, launch and fall with expressive silhouettes and fluid, lifelike reactions that keep the player in control.

[Watch eight movements at game speed](motion.mp4) · [Compare the poses](poses.jpg) · [Running jump settings and timing](../jump/decisions.md)

## Review in the game

Run `make animations`. Play each clip at 1× from behind and from the side. Turn on **Arena** to inspect contact. The button next to **Restart** pauses at the marked moment. Use ← and → to step through it. The viewer counts from frame 1, and the motion lab counts from tick 0.

| Clip | Pause at | What to watch |
| --- | --- | --- |
| Tree impact | Impact · 18 | The elbow yields outside the muzzle. The hips drop, the shoulders recoil and the player can jump clear. |
| Tree climb | Frame 34 | One hand reaches high while the opposite boot pushes up the trunk. Watch the hips shift toward the supporting side. |
| Wall jump | Push off · 47 | A high hand pairs with the opposite bent knee. The supporting toe stays against the bark for the initial push. One arm opens high and the other guards the chest. |
| Hang and shimmy | Reverse · 75 | As the ranger grips the ledge, the shoulders stretch and the hips drop. At frame 33 both legs hang free. On reversal the boots trail the hips. At frame 136 the fingers let go and both boots drop with the body. |
| Running jump | Apex · 37 | The legs trade places once. The right boot lands on the downslope at frame 60. |
| Walk off the edge | Step off · 49 | The last stride carries out over space. The eyes look down, the hands spread and the boots reach for the landing. |
| Fast release | Release · 146 | The open hand reaches ahead as the opposite knee stays bent. Follow the long trailing leg into the descent and watch the ranger grip the sloping trunk. |
| Apex release | Release · 244 | Shoulders and knees carry the end of the swing, then the feet drop below the hips and the arms counterbalance. |

## What drives the poses

The [movement controller](../../../game/scripts/climber.gd) handles movement, surface contact and movement input. The rig uses the direction and speed of a hit for a short compression and rebound.

In a [ledge hang](../../../game/scripts/explorer_climb.gd), the shoulders stretch under load and the pelvis swings from the hands. The boots follow the pelvis with a delay, one knee softer than the other. The tail settles below the hips. A stop damps the sideways swing. Releasing the grip frees the arms first and carries the leg pose into the drop.

The hands advance with distance along the rim, accounting for the extra distance the hips travel around a bend. Each palm finds its own point and angle on the bark. A planted wrist keeps that angle while the other hand reaches. When the ranger grips a ledge, a new hand movement cycle begins. During the mantle, the elbows bend around the branch as the hands take the ranger’s weight.

In flight, horizontal speed and lift on release shape the reach. A long fall changes the pose again. The dive remains a separate input.

The climb keeps the knees and elbows close to the trunk in the chase view. From the side, the hips move away from the bark to make room for the rising knee. [REI’s climbing techniques](https://www.rei.com/learn/expert-advice/climbing-techniques.html) informed the foot drive and hip turn. The [brachiation study](https://pubmed.ncbi.nlm.nih.gov/37174475/) and [landing study](https://pubmed.ncbi.nlm.nih.gov/15642660/) informed the pendulum motion and landing preparation. [Insomniac’s traversal discussion](https://blog.playstation.com/2018/09/06/insomniac-interview-the-tech-behind-marvels-spider-man) and [Michal Mach’s animation talk](https://www.youtube.com/watch?v=7S-_vuoKgR4) informed the relationship between control and animation. For readability at game speed the rig exaggerates the reach and leg separation, accelerates climbing strokes and limits the recoil.

Run `tools/check.sh animations motion motion-90 climbing cast poses rally rally-90` for the [pose checks](../../../tests/motion_poses.gd), [hand placement on the lip](../../../tests/climbing.gd), viewer, dive, rope and full round. The climbing test also reverses on a sloping branch and checks the elbows against the visible wood, including small branches outside the movement collider.

For side-by-side captures use the [evidence workflow](../../agents/evidence.md) with `crash`, `kickoff`, `shimmy`, `stepoff`, `flyout` and `apex`. Keep the simulation and camera fields identical. Compare the two releases against the [loaded swing](../grapple/arc/decisions.md) and the step off the edge against the [standing drop](../standing-jump/decisions.md).
