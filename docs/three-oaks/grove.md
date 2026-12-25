# Grove art and collision

- [x] Grow three asymmetric oaks around two open gaps. The fork and its spurs all grow from the middle trunk.
- [x] Place six starts. The yellow porch is at positive Z and the blue porch is across the valley. The other four starts sit directly on bark.
- [x] Share swept boughs and trunk contours between visible geometry and physics. Keep bough tips, undergrowth and camera masks clear of travel.
- [x] Refit two timber porches with shelter, bell, rails, banners, lanterns and greenery.
- [x] Exercise launches, returns, dives, blocked reels, landings, manual contacts and overhead grabs.
- [x] Inspect the map from above and from playing height in four lighting conditions.
- [x] Resolve Motion's findings and independently challenge the camera and HUD in review-view.md.

## Travel

- Measured 37 bark catches. Moved each hint inside a triangle because an exact vertex can make a ray miss at an oblique angle. All 37 have physical support. The new low approaches provide about 4.2 m below the porches.
- Motion's left-launch probe caught the shelter roof at frame 5. Moved the hut aft, bent the west stem away for camera clearance and extended the rear deck beneath the hut. Retested casts 0–4, 35 and 36. All seven cleared the roof.
- The lower kites clipped the west root flare. Bent the course to skirt the oak. All 2,520 samples pass with 1.4 m of wing room and 24.59 m minimum terrain clearance.
- All six swing-and-land paths pass. Capsule probes cover 139 clear approaches, 48 top crossings, six low passes and 26 blocked winches. Peak blocked-reel speed was 21.89 m/s with zero rope stretch.

## Beyond the blue porch

- [x] A long second swing could clear the bell and leave no wood under the rider. Grew a mossy limb from the back of the east trunk. It rises to 1.56 m behind the porch and turns out toward open sky. It shares the bark collider and adds no quick casts. Continuing to run carries the rider over the far edge.
- [x] Added two coasting landings and return jumps to tests/forest_collision.gd. Both miss on the old tree. Both pass now at an approach speed of 15 m/s, at x −2 and x 0.6.
- [x] Retested after the short-tap steering change moved the swing cues. At 60 Hz with two seven-frame taps, the second W on tick 92 and Ctrl released on 194, 197 or 200, all three flights fell past the old tree. All three now reach the limb and can jump back onto the blue porch. Releasing before the cue can still leave the rider short.
- [x] Compared 12 views of the approach, return and skyline. Kept the ordinary foliage generator. The 48 camera routes still have zero blocked or hidden frames.

## Art passes

- The first overhead review showed uniform leaf tufts, bare branch collars and bright spots across the moss. Built layered sprays along the stems and secondary bends. Gave the wood long warm strokes, cool shadows under collars and broader, softer moss patches in the distance.
- A new shoot hid Ash on the first approach. Moved it to the outside of the fork. Thinned the terminal spray on the west spur by 23% and turned it away from the porch to keep the air gap visible.
- Checked all four forest boards and 40 scenery views. Moved cameras that crossed the timber or foliage and lined up the cascade views with the relocated watchtower. The six wide and close angles in scenery_review.gd match the live map review.

## Trunk contact

- A reduced trunk hull could leave a manual shot floating off the bark. Sampling around all three stems gave 24–27 cm of mismatch at the 95th percentile. Sharing the full contour brought that below 0.05 mm. The new permanent contact check catches 53 mismatches on the old hull and passes all 69 unobstructed samples on the new one.
- In eight alternating headless runs on Apple M4, building the forest took 115 ms with the exact hull and 104 ms with the reduced hull. A 0.36 m capsule sweep into bark took 81 µs versus 48 µs. A 5.14 m camera cast took 48 µs versus 34 µs. These are individual collision operations.
