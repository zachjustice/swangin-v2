# Three Oaks production board

Reference art and measured layout in docs/concepts/three-oaks. Prioritize joyful continuous travel, long graceful limbs, open air, two distinct gaps and a legible layered forest. No central orb, cable hub, visible hooks or rings. The fork grows from the middle oak and tapers to open air. No connection between oaks. Use the latest illustrated look in build/arena-work/illustrated. Arena only, preserve Classic. No level editor.

## Coordinates and contract
- Rotate the plan so the yellow west porch (start, station 0) is at (0,0,24) looking down -Z toward the blue east porch (station 1) near (-2,0,-24). Up the plan is -X. The center fork near (0,4,0) grows from the offset trunk near (-16,0,0). Plan scale about 24 px per m. High limbs reach over each open gap at roughly (-7,14,12) and (-10,14,-16). Medium grips and low rescue limbs on the opposite side. Provide plenty of chances to chain. Dimensions flexible. Include four or more safe starting spots in Grove.STATIONS (Vector3 floor positions, same order as spawn_points). 2 and 3 on separate natural limbs. Bots & camera may query nearest station.
- Keep Grove.anchors an Array[Vector3] of hand-picked real bark surface grip hints across the routes, not necessarily one per spawn. Programmatic raycasts must validate line of sight and hit actual wood. Collision layer 1, keep bark metadata, preserve outposts doorway/sight/track and forest.groundcover APIs used by canopy. Remove rings/ORB in Grove. Preserve sky cycling on good gameplay events.
- Motion owns Duel player logic from _climb through _dash_towards, plus player vars/reset/input functions. Rename aiming_ring to aiming_grip (int, -1 when no candidate). Keep existing recenter and assist camera APIs. Ctrl+W forward, A/D left/right, S back, Q/E forward diagonals, R higher, F recovery. Cast on chord press, release Ctrl to let go, allow retargets. Avoid accidental reset, reeling, release drops or loss of normal movement. Preserve mouse, F, controller, helpful free aim.
- Root owns rest of Duel including _cycle_sky and bots. Coordinate edits, no blanket rewrites outside ranges. Shared base scripts only by agreement.

## Ownership and review
- Grove owns grove.gd, forest*, outposts*, environment art, geometry, collision and tests/smoke.gd, forest_review, forest_collision, forest_nursery and sheets. Keep grove.md checklist. Challenge camera and HUD in review-view.md.
- Motion owns player targeting and movement as above, climber, high_grip, controller, tests/controller and new tests/swing.gd. Keep motion.md checklist. Challenge geometry and grip paths in review-grove.md.
- View owns chase, field_ui, tether, camera and UI dependencies, tests/interface and new tests/view.gd. Keep view.md checklist. Challenge input and swing feel in review-motion.md.
- Root owns bots, gameplay tests, build/demo/profile scripts, audio integration, docs and final integration. Keep integration.md. Publish notes and test evidence to your own file in docs/three-oaks. Each reviewer sends specific findings to author and root, author corrects + retests, reviewer verifies independently and updates notes. Two rounds, including checking the fixes. No git operations. Baseline backup under build/three-oaks. Use unique artifacts in build/three-oaks/<owner> and uniquely named logs. Do not run shared make targets from subagents. Root coordinates profiles and packaging. Work concurrently in this shared directory.

## First crossing review

- [x] Root checks the timing of the release cue against an actual two-cast crossing. Clarify which key stays held, distinguish launch from the upswing, and verify at the smallest resolution.
- [x] Motion reviews realistic tap and release timings for two successive casts with the starting camera. Keep findings in motion.md and review fixes independently.
- [x] View challenges whether a new player can follow the cues in the opening seconds. Keep findings in view.md.
- [x] Grove prototypes and tests an extra landing beyond the blue porch.
- [x] Root checks an immediate swing back after an overshoot. Review the final dash with View to address a sharp camera correction.
- [x] Root repeats the interface checks, match, profiles and release checks after the final adjustment. See [integration results](integration.md).
