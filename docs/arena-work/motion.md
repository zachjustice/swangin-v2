# Motion

The mouse and controller share a 78° limit. The boom compensates whenever a deck or branch crowds the lens, then composition drags the reticle far lower than the requested pitch. Plan to retain the ordinary shoulder view and blend to a swept, clear sightline near eye height for steep manual looks when overhead aim would otherwise be obstructed. Stop just short of vertical to preserve horizontal steering. Test actual reticle direction and hook hits, unobstructed transitions, manual and assisted aim. Preserve the 52 m rope and line-of-sight checks.

For steep bark, cushion fast descents with a short grip, retain sideways momentum and let jump plant and spring away. No automatic bounce or extra energy on ordinary contacts. Avoid hook interference, infinite wall climbing or sticky decks. Keep changes in Climber for arena only. Need bark identification distinct from the mixed Heartwood deck collision.

## Initial implementation and checks

Measured stored 78.5° but real 22.7° on the starting deck. Actual aim now reaches 89.5°. The camera moves in along its collision-cleared arm for steep manual input, eases back on a catch and lets players aim again mid-swing. Overhead casts, yaw, visibility and mid-swing control pass. Glancing impacts carry speed around steep bark with tangential assistance capped by initial speed, only inward along a tether. Falling players steering into a tree catch themselves briefly and can jump away once before landing. Grove split living bark from deck and truss shapes.

Original and expanded headless gameplay passed (386 checks). Controller passed (85 checks), including overhead with the right stick. Forest passed (342 approaches, 64 crossings). The original southwest sidestep and first fall cases pass after tracing camera and recovery changes to the new geometry. Reviewed launch, medium pitch and overhead captures. Further checks for stale jump windows, truss and post-dash cases in progress.

## Second revision

The jump window expires on a hook or dash and shortens for fast glancing contacts. Added repeated jump, deck and truss checks. A trace caught the extra sideways carry sending a rising dash beyond its landing in the showcase. Restricted that assist to swings and free descent. The five-KO showcase is restored. Target the actual ring center when the hoop is tilted. Extended the capture to verify casting, reeling, swinging and releasing. Fixed the camera rising when the player first tried to look down after a high catch.

## Verification

Final targeted runs passed 390 gameplay and 85 controller checks plus all forest contacts, 13 winch positions without excess rope stretch and the five-knockout showcase. Reviewed verification/aim/cast06, cast25 and cast57 for clear grip, chase handoff and release. The in-game guide and README describe the new bark jump. No change to shared Cloud Circuit movement, aim assistance toggles or rope range.
