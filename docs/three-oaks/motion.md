# Swing and targeting

- [x] Agree on real bark hints, opener geometry, controls, camera and HUD state.
- [x] Validate aim against wood from the chest. Offer a useful cast when the view points into open air and assist is enabled. Preserve precise free aim.
- [x] Cast on Ctrl plus a direction, retarget on fresh key presses, coast on Ctrl release. Protect ordinary steering, reeling, reset, pause and simultaneous controls.
- [x] Test opening flight, repeated switches, recovery, steering, speed and collision behavior. Adjust feel from measured trajectories.
- [x] Exercise viewport keys, F, mouse, pad, pause, settings, release and interruption cases in tests/swing.gd and tests/controller.gd.
- [x] Challenge geometry and reachability in review-grove.md. Address View's observations in review-motion.md and rerun the tests.

## Movement checks

Opening the hand on the upward swing with a taut line allows a short pull along the rope. Tangential velocity is preserved. A real descent and a hang longer than 0.36 s are required. Repeated key taps can switch grips immediately without stacking launch impulses. Ctrl+F pulls a low climber toward porch height, canceling on release or a manual reel.

Real viewport tests with the defender moved off the fork landed there at each five-tick interval from 75 through 120 ticks of LMB. Releasing in the trough at tick 60 still falls below the fork. Direct casts resolve to the first physical bark surface seen from the chest. Ctrl+W to the next branch preserves forward momentum. tests/swing.gd covers these inputs and the controller suite covers trigger, pause, hotplug and recovery.

For a short crossing, hold Ctrl, tap W and let go of Ctrl during the rise. To reach the blue porch, keep Ctrl down, tap W again during the first upswing and release Ctrl on the second rise. The new line attaches immediately. A longer W press adds forward steering. Direction keys follow the view. Adjacent bearings can share a branch where wood is scarce. Ctrl+R reaches high, Ctrl+F helps recover, and releasing Ctrl lets the player coast. A second held binding can keep the rope. Turning off aim help disables automatic lift on low transfers. Ctrl+F still climbs on request.

## Review and retest

- [x] View found shallow diagonal choices and held reels carrying through Ctrl. Improved side weighting, cleared old reel input on cast, moved R higher and protected same-tick Ctrl+R in both key orders. From the west porch Q, W and E now choose x = −9, 0 and 7.6 m respectively. R reaches y = 19.3 m.
- [x] An early repeat could hit the belly of the fork. A capsule sweep now checks the lane on a repeated direction before the upswing. If blocked, assisted casts prefer nearby higher wood and draw up briefly. The wheel or release cancels the lift. At eleven sampled transfer times from ticks 23 to 66, the west launch cleared the fork at heights of 5.2–6.0 m. Initial velocity changed by at most 0.35 m/s. At tick 82 the unassisted transfer carried 15.3 m/s into a 15.4 m/s swing.
- [x] Strong changes of direction now spread the inward impulse over several physics ticks. A late W switch at tick 112 changed velocity by 3.0 m/s on the first tick, down from 8.9 m/s. Lateral changes to A, D, Q and E at tick 80 kept at least 96% of the incoming tangential speed. No repeated release boost from alternating casts.
- [x] A sudden drop at (2.6, −6.9, −4.3) previously went from falling at 20.7 m/s to rising at 10.4 m/s in one tick. Ctrl+F now catches immediately, then eases from −1.4 m/s to +10.7 m/s over 0.16 s. When already climbing, the reel keeps up with the runner to avoid a second jerk.
- [x] All 131 swing checks passed at simulated render cadences of 30, 60 and 120 FPS with 60 Hz physics. All 86 controller checks passed at 60. The retimed demo completed seven casts and five player KOs without a reset. The recovery replay passed and the automated pilot won Regular seed 16 with no unforced falls. Scratch probes include handoffs.gd, late.gd, pump.gd, recovery.gd and deep.gd in build/three-oaks/motion.

## First crossing review

These measurements preceded the final arch and targeting adjustments. See [the integration results](integration.md) for the repeated timing sweep and round trip.

- [x] Simulated the starting view at 1280 × 720 with all three rivals out of play. Sent actual keyboard events at 60 Hz. Held Ctrl, tapped W twice for seven ticks each (117 ms), waited for the rise cue on each line and varied the reaction delay independently. First responses ranged from 100 to 300 ms and second responses from 100 to 350 ms, both in 50 ms steps. Counted a landing only if the player came to rest.
- [x] Incidental steering on each tap led to overshooting the porch. With the same 30 pairs, suppressing forward steering for a fresh tap improved stable stops on the porch or its props from 14 to 27. The new landing limb caught all three longer flights. A vertical ray at z = −31.4 reached the new wood at y = 1.56. Recenter with C and walk forward for roughly 0.45 s to step back onto the deck from all three stops.
- [x] Repeated the 30-pair sweep with unequal W taps of five and twelve ticks in each order. All 90 trials across these three tap patterns arrived safely, 81 on the porch or its props and nine on the adjacent limb. Longer 250 ms holds intentionally add steering and landed 28 times in 30 attempts. A brief S after letting go can trim excess speed.
- [x] Held W before Ctrl still steers from the first tick. A fresh Ctrl+W cast starts steering after a short hold, with no velocity change over 0.48 m/s per tick in the first third of a second after launch. Repeating W at ticks 24, 38, 52, 80, 96 and 112 cleared the fork at heights of 5.8, 6.1, 5.1, 4.9, 9.3 and 11.6 m respectively. Holding W calls for more deliberate release timing at the far end.
- [x] Adversarial timing checks informed the revised W hint. Switching at ticks 68–72 often sent a tap-only player under the far porch. All 78 samples with 13 different switch times from ticks 75–91 reached the porch. Additional 30 and 120 FPS input checks passed 27 of 27 at each cadence. Probes include actual.gd, actualhold.gd, live.gd, live_old.gd and return_bough.gd under build/three-oaks/motion.
