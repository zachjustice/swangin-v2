# Integration review

## Baseline

Godot 4.8 on Apple M4, AC, 1920×1080 window and 3D buffer at 2× MSAA. The match profile averaged 60.0 FPS, 15.48 ms GPU p95 and no frames over 25 ms. All original headless checks passed including 372 gameplay and 85 controller checks, the recovery and the five-KO showcase. Sources, logs and comparison images saved locally under build/arena-work.

The opening platform camera reached only 22.7° when the requested angle hit its 78.5° ceiling. Measured by driving mouse input in the real arena. See before/aim.log and before/aim for the five angles.

## Integration checks

- Verify actual near-vertical view, early and late aim transition, real grips and steering under the canopy.
- Review high route, deck and center views, material separation, portrait and action in multiple lighting phases. Review the interface at all five sizes.
- Verify new contacts, neighboring obstacles, branch landing, escapes, bots and full-round playback. Keep regression scenarios meaningful.
- Run make check, stress and full match profiles after changes. Preserve separate timing files.

## First pass

- Measured 89.5° at full upward input on the same deck. The avatar fades as the camera moves in. Requested follow-up for aiming while already swinging.
- Initial giant tree layout failed two recovery checks and the jump between the launch deck and southeast deck during the match replay. Grove raised and moved limbs. Motion and grove reran affected scenarios. Original recovery and replay assertions retained.
- Reviewed deck, side bough, canopy, descending and high-ring views. The first steep ring was reachable but hidden by foliage. The camera above the center also framed the underside of the orb. Requested clear foliage and off-axis view. The second set improved the camera view but still hid the ring at spawn.
- Initial illustration pass established broad color areas and gold rings, with remaining work in distant trees, portrait, menus and score. Requested a second comparison with those changes.

## Revisions and sign-off

- The revised trees leave the four deck-to-hoop sightlines clear. An intermediate layout shortened a small branch used by the camera clearance test. Grove adjusted the foliage without losing the fork. Turning the high hoops toward the decks made their openings visible from below. The rope endpoints, shadows, reticle and colliders use the same orientation.
- The new contact response initially diverted a rising dash in the replay. Motion limited sideways assistance to swings and descents and verified the five-KO result. The final high cast captures show the reticle locking at about 80°, reeling to the right, and releasing over the mossy bough. The camera also reaches 89.5° with the mouse and right stick. Clearance, steering, landing, truss exclusion and repeat jumps are covered in the expanded tests.
- The character initially smiled too strongly during the idle pose. The revised expression passes the existing rig check. The most recent portrait restores the light around the eyes. The new lettering uses the bundled Lilita One font. The packaged export now includes the font and its notice. Interface passed 65 captures at five window sizes. Engine renders show the runtime shading and proportions. Source Blender turntables and the original README footage predate this pass.
- Each paired critic verified the corrections in review-motion.md, review-grove.md and review-art.md. All game and test edits were made by the assigned agents. The coordinator handled tracking, testing, render review and packaging.

## Performance

Godot 4.8 Forward+ on Apple M4, AC power, 1920×1080 window and 3D buffer, 2× MSAA, vertical sync on. Both runs completed. The stress run included two high-canopy passes. The match replay reached five knockouts.

| Run | Mean FPS | GPU p95 | Slowest frame | Frames over 25 ms |
| --- | ---: | ---: | ---: | ---: |
| Original match | 60.0 | 15.48 ms | 21.89 ms | 0 |
| Revised stress | 60.0 | 15.00 ms | 22.48 ms | 0 |
| Revised match | 60.0 | 14.92 ms | 23.19 ms | 0 |

The local logs and frame data are under build/arena-work/verification. Use portrait/1280x720 under build/arena-work for the latest title and swing views, illustrated/arena for the four upper ring angles and verification/aim for the cast and release.

## Delivery

The final make bundle reran make check, including the four winch-and-landing routes, 390 gameplay checks, 85 controller checks, 342 forest approaches, 64 crossings, recovery, five-KO replay, bot bout and shared game checks. All passed. The locally signed universal app passed signature verification, the archive passed integrity checks, and the app ran for 120 frames at 1280×720 with saves disabled and no logged errors. The export log includes the high tree script, shared light shader and Lilita One font. The previous local package was copied to build/arena-work/before/delivery before the rebuild.
