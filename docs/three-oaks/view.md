# Camera, HUD and rope

- [x] Confirm opening grip, actor height, porch clearance, quick-cast controls and aiming APIs.
- [x] Remove the central camera detour. Frame the first bark grip and leave room for the player under it. Look ahead for low limbs, guard rails and the underside of either porch.
- [x] Recast the rope and glint on a midair switch. Keep both endpoints attached through the reach.
- [x] Teach directional casts at launch, suggest the next branch on the approach to the upswing and clear the prompt on the first switch. Distinguish the mouse grip from Ctrl+F recovery. Keep the controller guide and free aim.
- [x] Review the title, menus, guide, HUD, recovery, handoff, pause and results at five window sizes.
- [x] Verify tests/view.gd. Resolve Grove's independent challenges on side casts, overhead visibility and recovery cues.
- [x] Recheck input timing, release, recovery and pause in review-motion.md.

## Evidence

The dedicated 60 Hz camera run checks the opening grip, live Ctrl+W transfer, cable and flare timing, rail orbit, bell cutaway, two Ctrl+F ascents under the east porch, two side transfers and a low pass under the fork. No hidden or blocked frames. The opening transfer reached a maximum camera step of 0.42 m and 1.19°. The tightest measured turn across these paths was 4.97°. The sharpest movement was 1.01 m while rounding the underside of the east porch.

Grove's 48 routes combine all six starts with all eight quick casts, then request a forward transfer. I repeated the sweep with the final controls. The shortest camera arm was 3.31 m and the largest step was 0.86 m. Every sampled view retained the climber. The two original side passes had jumps of 1.82 and 1.40 m. They now stay within 0.86 and 0.77 m and both are permanent regressions in tests/view.gd.

On Metal, tests/interface.gd passed 100 captures at 1280 × 720, 800 × 450, 1024 × 768, 1680 × 720 and 1440 × 900. The overhead rival now passes in front of the score strip, the recovery prompt identifies the mouse target, and the rope length stays legible during a shoulder pass. Checked the broad return turn and last dash in the showcase. After the hand pose update and final dash at tick 901, the replay finished with seven casts, five player knockouts and zero returns. A separate headless sample checked 571 joined frames with world-space cable endpoint errors under 0.00001 m.

Local artifacts in build/three-oaks/view include interface, match, view-final.log, sweep.log, third.log and hand2.log.

## First crossing, review 1

Read at 800 × 450 and checked against the 60 Hz showcase.

- The first row groups Ctrl+W into one keycap. The adjacent mouse option says to hold, which can lead a new player to hold both keys. Give Ctrl and W distinct verbs before launch, for example “HOLD [CTRL] + TAP [W] TO SWING”.
- At frame 187 the hero is rising from the initial kick and the HUD already says to release on the rise. This can mean letting go before the first low point. Establish “KEEP HOLDING [CTRL]” on the opening lift and save the actual release instruction for the intended upswing.
- At frame 226 the next-branch cue is barely visible. At 235 it is bright, a flying rival crosses the foreground and the score strip fades. The authored second cast is at 245, only 0.17 s after that readable frame. Introduce the meaning of a second tap earlier, keep its location stable and highlight when ready. The two options should read as alternatives if both appear together. Releasing Ctrl and then tapping W only steers.
- The transfer clears both prompts by frame 259. The second swing through 310 gives no instruction for letting go. Keep a short release cue on the new rope through the first genuine upswing, then clear it. Avoid a persistent tutorial after a successful coast.

Motion's independent first-timer probe reinforces the timing concern. With two seven-frame W taps, reacting six frames after both upswing cues landed on the deck. Reacting twelve frames after both cues sent the player past it. That leaves almost no time to discover a control mid-swing. Cue the upcoming action in advance and check the result at different reaction times. The same “rise” ambiguity applies to the mouse and controller. The guide's opening Ctrl sentence is already clear.

## First crossing, review 2

Checked start, quick, transfer, chain and both guides in build/three-oaks/root/lesson/800x450. “HOLD CTRL” and “TAP W TO SWING” now read as distinct actions. “KEEP HOLDING” works both on the first lift and on the new rope. The second tap appears earlier and an explicit “OR” separates it from coasting. The mouse and pad guides both explain going down before rising. The remaining small-screen issue is the faint “OR” over the valley. I suggested matching its size to the adjacent verbs and naming the next branch in the W cue for players who skip the guide.

The first captures still held W through the approach. I requested short, ordinary presses in the next sweep and a capture of the second release cue.

## First crossing, final check

- [x] Independently reviewed the revised 800 × 450 start, quick, transfer, chain and coast captures in build/three-oaks/root/lesson2. The test now lifts W after seven ticks on each cast and holds Ctrl across both.
- [x] The launch separates holding Ctrl from tapping W. The first lift asks the player to keep holding. At the fork, the larger “OR” and “TAP FOR NEXT BRANCH” make the two alternatives legible over the valley. After transferring, one centered cue changes from “KEEP HOLDING” to “RELEASE TO COAST” as the blue landing comes into view.
- [x] The next-branch cue reaches full brightness around tick 71. Motion's sample with seven-tick taps found 78 stable landings across 13 switch times between ticks 75 and 91 and six release delays of 6–21 ticks. Earlier switches at 68–72 can still reach the lower recovery limb. This timing leaves a useful interval for a player following the prompt while preserving the need to judge a swing.

No further wording or placement change recommended. This assessment uses the recorded frames and scripted input timing. It is not a human playtest.

## Final dash and blue porch

- [x] Reproduced the 1.91 m camera jump at frame 918 of the retimed demo. The camera grazed one branch tip for a single tick. When a fast pass would pull the camera forward and the path ahead is already clear, it now tries a 10 cm lift and checks the entire path for collisions. The same frame now moves 0.74 m. The largest step in the demo is 0.748 m at frame 919. The player stays visible through all seven swings.
- [x] Checked the new arch at the blue porch. Ctrl+E and Ctrl+D used to move the camera 1.47 m and 1.48 m in a single tick. During a detour, the camera can now try a small turn to either side or up or down before moving closer. These paths now peak at 0.72 m and 0.67 m. A candidate must leave at least 3.26 m of clearance.
- [x] Verified that the new checks in tests/replay.gd and tests/view.gd failed on the original camera and pass with the changes. The demo checks every active frame. The camera tests now include both blue porch turns.
- [x] Repeated the 48 routes on the integrated arch. The shortest arm was 3.32 m, the largest step was 0.86 m and the largest turn was 5°. No sampled frame hid or blocked the climber. On the center Ctrl+D route, the scripted forward transfer still found no target when the climber swung out towards x = 20 m. This also occurred before the camera and arch changes.

Logs are in build/three-oaks/view/live-arch-{view,demo,48}.log. The frame-by-frame dash trace is in build/three-oaks/view/rush-guard-rush.log.
