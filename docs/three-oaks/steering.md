# Three Oaks movement playtest

The player should be able to see the next gap, turn toward it, stay where they land and recover from one bad contact. A clean miss still counts as a miss. Route choice, release timing and winning a speed contest are part of the skill.

The bots have an information advantage. In [the arena controller](../../game/scripts/duel.gd), `_choose_landing` scores known landing positions and `_cast_towards` searches the arena’s anchor list before checking for reachable bark. A human has to discover those routes through the camera.

## Identify the first thing that went wrong

| What the player saw | Problem to investigate | A useful check |
| --- | --- | --- |
| The branch appeared too late to react | Route visibility and preview time | When did the next safe opening first become visible? At 15 m/s another 3 m buys 200 ms. |
| I moved the mouse and the tree held the view back | Camera collision | Compare requested and rendered angles as the shoulder passes the trunk. |
| I looked into the turn and kept going straight | Steering authority | Compare the change in travel direction with the same input over open air. |
| The mint ring was right and I slid off anyway | Stopping distance | Check footing half a second after touchdown. The ring predicts first contact only. |
| One bump turned into several | Collision recovery | Can the player use one jump and steer back to a reachable lip after spending their double jump? |

## Compare the views

Start on the yellow porch. Hold Left Alt or Left Option and press W. Release W on the way down, keep the rope, then turn toward the left fork. Hold C and press a number to switch. Tap C alone to recenter. Try to identify a place to land before the next upswing.

| Shortcut | What to watch | Measured at the same point in a 15 m/s left turn |
| --- | --- | --- |
| C + 1, Steady | Can you see the inside branch with the horizon level? | No added roll or yaw |
| C + 2, Banked | Does the lean make the arc easier to read? | 3.1° of roll |
| C + 3, Look ahead | Do you see the exit sooner? Is the return to center comfortable? | 4.4° of extra yaw |

Each view shifts sideways with steering and opens up at speed. The effect eases out during Free Look or tracking. The third view temporarily looks ahead of the player. The extra angle never feeds back into swing steering. While squeezed against wood, the camera can move to eye height and fade the character to keep the reticle moving.

In [the input replay](../../tests/steering.gd), all three reached the same position within 1 cm with a 66.4° vertical field of view. A 16:9 capture showed about 12.4 m across at chest depth in Steady, up from 10.8 m with the previous framing. A larger experimental shift put the rope over the flight path. The final version leaves more separation.

At the back of the blue porch, a 150° manual turn used to produce 56.8° of rotation. It now completes the full turn. The [camera checks](../../tests/view.gd) cover a full orbit near that trunk, fast reversals, automatic detours and the climb back over the porch.

## Land and recover

For a normal stop, release the grapple and ease off forward as you arrive. A fast landing grants a short braking interval even if forward is still down. Keep holding to run through. A live dash or attached rope carries momentum through contact.

The [landing sweep](../../tests/forest_collision.gd) tries 16 directions at each of the six stations. It excludes blocked starts and arrivals more than a metre from center. It holds forward for 150 ms after touchdown, then releases. Success requires continuous ground contact for half a second and finishing within 3 m of center.

| Approach | Stayed before | Stayed now | Mean horizontal displacement before → now |
| --- | ---: | ---: | ---: |
| 12 m/s | 6/95 | 95/95 | 3.94 → 0.71 m |
| 18 m/s | 3/93 | 93/93 | 5.48 → 0.71 m |
| 25 m/s | 3/89 | 89/89 | 9.44 → 0.71 m |

These are scripted center arrivals. Edge landings, sustained forward input and rival hits can still carry you off.

On the rope, pull back to brake. Jump off with Space or gamepad A and hold for more lift. After a side impact the same jump gives clearance from the bark. Steer back early to land on top, or come back lower and hold forward to catch and climb. The [climbing checks](../../tests/climbing.gd) exercise both routes and an impact with forward held through the jump.

## Next level design test

Compare an open approach with a busy approach to the same landing. Record the first frame where the player can see an exit and the first contact. If losses cluster at a particular fork, try opening a sightline through the foliage first. If players see it early but still clip the same lip, compare a wider entrance or a lower catch branch. The [earlier crossing tests](integration.md#first-crossing) show the far bough catching three overshoots in a 30-run set.

Insomniac [tuned street widths and building heights alongside swing mechanics](https://www.gamedeveloper.com/design/don-t-mean-a-thing-if-you-ain-t-got-that-swing-in-i-spider-man-i-). Doug Sheahan’s [GDC presentation](https://media.gdcvault.com/gdc2019/presentations/Sheahan_Doug_ConcreteJungleGym.pdf) also describes rotating swing velocity and scaling camera roll with turns. Keeping a level option makes the effect easy to compare for comfort.

## Frame timing

Godot 4.8, Apple M4 on AC power, Metal, 1920 × 1080 window and 3D resolution, 2× MSAA. The 60 fps frame budget is 16.67 ms.

| Run | Mean fps | 95th percentile frame time | Frames above budget |
| --- | ---: | ---: | ---: |
| Stress | 105.3 | 16.82 ms | 5.36% |
| Match | 69.3 | 25.29 ms | 26.57% |
| Match repeated separately | 117.7 | 17.06 ms | 5.53% |
| Packaged macOS match | 118.0 | 13.13 ms | 0% |

The first two match runs slowed most on the results screen. Both repeated the same seven casts and five player knockouts as the packaged match. These samples show substantial run-to-run variation. They do not establish a frame rate guarantee.
