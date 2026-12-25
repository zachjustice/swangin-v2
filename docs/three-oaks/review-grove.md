# Swing review of Three Oaks

## Round 1

- [x] Exact vertex hints missed intermittently at speed. A west-to-fork LMB flight could flicker between eastern grips 16, 17, 18 with steady input. The grove now samples triangle interiors and the cast ray extends through the surface. Repeating the trajectory gave zero misses over 150 frames for the eastern grip. Sweep tests cover 16,835 sightlines through the grove.
- [x] Both undersides near the porch had little room for rescue. The change to the west shelf at (0.6, -4.6, 22.1) gives a clear cast to the high forward limb. Ctrl+F lifts the player above porch level. East (0.4, -4.9, -20.4) clears the high branch too. Checked Ctrl+F and C, recast and reel.
- [x] **West launch obstruction**. Holding Ctrl+A from the starting point hit the roof at frame 5 and killed all lateral velocity. Two adjacent flights also hit the overhang. Grove moved the shelter and trunk out of the travel lanes.

## Round 2

- [x] Repeated capsule sweeps and full player launches to western grips 0–4, 35 and 36. All seven launches clear the hut. Ctrl+A can graze the oak at tick 38 while retaining 18.6 m/s. Ctrl+Q and Ctrl+E start distinct 43° left and 53° right swings with no contact in their first second. Probes in build/three-oaks/motion/blocked.gd and diagonal.gd.
- [x] Checked all eight requested grips with an inward view at each of the six starts. Every first cast reached real wood. Grove's single missed follow-up on the outer right edge is a genuine view into open sky. By the time W is pressed, all visible high grips are over 85° off bearing. Keeping the previous line and allowing a turn or Ctrl+F is preferable to silently casting behind the player.
- [x] Repeated six Ctrl+F ascents from low limbs and both porch undersides. Each cleared porch level. At the east lip near (0.4, −4.9, −20.4), both Ctrl+F and C followed by mouse and Q return to the boards. Release just above the rim, face inward with C and steer back toward the porch. The automated pilot was releasing at the height of the low limb and steering back to it. Reported to integration and fixed there. The full return to the upper porch for both bindings is now in tests/swing.gd.
