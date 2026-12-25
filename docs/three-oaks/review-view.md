# Grove challenges View

## Round 1
- The five live camera routes pass with no occlusion. Doorway probes at the moved west hut also keep the porch visible. Title, both results pages and both input guides remain readable at 1280 × 720.
- Added an independent probe at build/three-oaks/grove/review-lens.gd. Exercise each of the eight quick casts from all six starts, release the direction at tick 66, tap W at 71 and coast on 117. Zero hidden or blocked frames in 48 routes.
- Found a 1.82 m lens displacement in a single frame on tick 63 of Ctrl+E from the middle. Ctrl+S from the low east limb also shifts 1.40 m at tick 38. Both reproduce with decorative twig masks disabled. View is working on smoothing around the solid wood.
- At 1280 × 720, swing.png hides a descending rival's head under the score strip. Suggested fading the score panel during close overhead passes.
- In recover.png the center lock indicates the primary grapple target on the middle fork while Ctrl+F selects a point high and behind the player. Confirmed in the probe. Asked View to differentiate the two inputs in recovery.
- One transfer from station 2, Ctrl+D then W, failed to find wood ahead. Asked Motion to check whether a forward transfer is physically available there.

## Round 2
- [x] Repeated all 48 routes after the camera fixes, then again with exact trunk contours. Zero hidden or blocked frames. Minimum arm length 3.31 m. The middle Ctrl+E pass peaked at 0.86 m per tick and the east Ctrl+S pass at 0.77 m per tick. The two cases are now permanent tests in tests/view.gd.
- [x] Checked the revised swing, transfer, chain and recovery captures. The score strip fades for the overhead threat and returns once clear. The manual lock carries an LMB label while Ctrl+F offers the recovery route. The rope length got a stronger outline over the distant roof. Verified at 1280 × 720 and checked the smaller 800 × 450 views.
- [x] Motion confirmed that the attempted forward transfer after Ctrl+D points into open sky. At the handoff every useful high grip is at least 87° off heading. The current line stays attached so the rider can turn, reach left or recover.
