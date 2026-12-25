# Review of input and movement

## Round 1

I sent these findings to Motion and integration after testing with keyboard and mouse events in the live arena at 60 Hz, with bots left standing.

- [x] The west diagonal Ctrl+Q twice returned the forward Ctrl+W opener (0, 12.6, 10). Ctrl+E was a shallow (+3.1, 13.8, 9.5). Direction keys should separate when usable lateral wood is available.
- [x] Q or E held before Ctrl keeps winding during a directional cast. This can also cancel the automatic rescue reel. Test held keys on both sides of the chord.
- [x] Ctrl after W grabbed the forward limb. Switching at tick 82 succeeded, carried past the fork and reached the east recovery limb.
- [x] Releasing LMB first or Ctrl first kept the other grip active. Releasing both during pause left no lingering grip.
- [x] Ctrl+F raised the player from both low perches and both porch undersides. C and LMB also found higher bark after settling. View is addressing the automatic camera turn under the eastern porch.

Reproductions in build/three-oaks/view/challenge.gd and snap.gd. The latter uses an initial 62 ticks for a stable foothold.

## Round 2

I replayed the repros after Motion and Grove adjusted the shelter location and scoring. I also tested all eight commands from both porches and the central fork, followed by nine different forward transfer timings.

- [x] Ctrl+Q and Ctrl+E now select visibly different sides of the west gap at approximately (−9, 13, 17) and (8, 10, 17). Ctrl+W grabs (0, 13, 10), and Ctrl+R reaches (6, 19, 2). A and Q can still share the same exposed limb when the hut would block an alternative.
- [x] Holding Q or E before Ctrl now gives the same cast as the opposite order. Neither key continued to wind. On both low limbs holding Q or E before Ctrl+F still enabled the automatic reel and carried the player above the limb.
- [x] Pressing W again early at ticks 24, 38 or 52 used to send the runner off course. After the capsule clearance change, minimum heights within 2 m of the fork along Z were 5.35, 5.27 and 4.30 m. Velocity changed by at most 0.35 m/s on those early transfers.
- [x] A late W transfer at tick 112 changed the velocity vector by 8.96 m/s in one tick. After reporting this, I verified the revised catch at 2.98 m/s. All nine transfers at ticks 24, 38, 52, 64, 74, 82, 91, 101 and 112 crossed the fork without losing sight of the player.
- [x] After a climb near the east porch, C now includes the high branch when recentering during the ascent. Verified with both a Ctrl+F recovery and a manual LMB/Q recovery followed by another aimed cast.

The tests used real viewport events. The local probe and trace are build/three-oaks/view/third.gd and third.log. A request toward empty air can still miss. It preserves the current rope and the HUD explains that no branch is clear.
