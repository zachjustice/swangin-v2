# Swing poses · #7

The upper glove follows each cast immediately. The other hand joins under load and opens on the rise. The boots trail on descent, drive forward under the anchor and separate for the landing. The tail moves clear of the leading boot in the chase view. The swing pose uses the existing rig and leaves the joints that launch the knockout simulation unchanged.

## Replay

Run `make import`, then use [the same traversal inputs](traversal.md) at 60 Hz on `5136a28` and the new rig. Use the current tests on both builds.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/swing_poses.gd -- --no-save
godot --path game --no-focus --fixed-fps 60 --disable-render-loop --audio-driver Dummy \
  --resolution 960x540 --script ../tests/traversal.gd -- --no-save --capture --hidden release
```

Play the JPEGs in `build/traversal/release/` at 60 fps. Each frame pairs chase and external views. The right view hides the HUD. For an unprompted timing check show that view first and ask a player to call the low point and the rising exit. Repeat with the HUD covered on the chase side.

| Route | Rope at bottom | Speed | Bottom tick | Peak boot extension, old → new | Extended ticks, old → new |
| --- | ---: | ---: | ---: | ---: | ---: |
| `release` | 9.5 m | 14.7 m/s | 65 | 71 → 65 | 4 → 6 |
| `blue` | 12.2 m | 18.5 m/s | 51 | 56 → 50 | 4 → 6 |
| `left` | 8.9 m | 19.4 m/s | 85 | 89 → 84 | 5 → 6 |
| `fast` | 9.9 m | 24.1 m/s | 42 | 49 → 42 | 3 → 6 |

The bottom is the first nonnegative vertical speed after descent while swinging. Extension counts frames with a boot more than 58 cm forward in rig space. Six frames last 100 ms. On `release`, check the two-hand grip at 55, opening arm at 76, release at 87, reaching foot at 118 and contact at 120. On `interrupt`, compare catches at 38 and 46 with the bent elbow at 42 and 50. On `shelf` and `outer`, a boot catches the rim at 81 and 108 respectively. Both contacts can slip.

For a loaded transfer, hold the left mouse button from tick 0 of `release`. At tick 63, 65 or 70 hold Alt and Q, E or R. Lift the letter key after six ticks and tap W two ticks later. Across all nine combinations the largest single-tick movement of the supporting wrist fell from 49.8 cm on `955d626` to 15.0 cm. Both casts still switch anchors immediately.

The first comparison covered 3,142 ticks across 16 routes including the live `attack` miss. The transfer fix matched `955d626` across 4,821 ticks including the nine recasts and two additional live runs. Per-tick hashes matched for actor motion, contacts, scores, camera transform, steering and the joint transforms used to start a fall. The front glove can briefly obscure the muzzle when seen straight along the rope. Human timing and recognition of distant rivals still need a blind playtest.
