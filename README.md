# Canopy Adventure

[![Three Oaks round](docs/swing.jpg)](docs/review/explorer-match.mp4)

Run `make run` with Godot 4.8. Choose a [ranger](docs/review/explorer-cast.jpg) with ←/→. [Explore Sunreach solo](#sunreach) or fight three bots in Three Oaks or Violet Reach. In the arenas everyone starts with 100 HP, an automatic rifle, a laser and a sword. The default round ends at 20 KOs. You can also choose 5, 10, 100 or unlimited.

## Sunreach

Choose **Sunreach · Solo** or run `make sunreach` to start on the south limb without saving. Explore as long as you like. The broad limbs support running, climbing and grappling. Fine shoots and leaves part around the camera.

- **To cross the fork**, hold **Left Alt** (Mac **Left Option**) and tap **W**. Keep Alt down. Tap W again as you rise, roughly 1.6 seconds later. On the next rise, release Alt and hold W to land running.
- **To fly through the hollow**, start from the same spot, hold Alt and tap **Z** to swing diagonally left. Tap **W** on the rise and again in the opening. Mint brackets mark the target anchor for a forward recast. Watch its centre dot or the offscreen arrow turn gold on the rise.
- **On a controller**, hold **LB** to grapple. For a quick cast, hold **View** and press **RB**. Keep RB down, let the left stick centre and tilt it again on the rise to transfer.
- **Over the clouds**, tap **C** to look back or hold **Left Ctrl** for free look. Aim at wood and hold **F** to cast at an anchor of your choice. Try **Alt+T** for height, reel in with the wheel, or use **Alt+F** to recover from a low swing. Release Alt and press **Backspace** to start again.

Run `make sunreach ARGS=--clay` for the same meshes and lighting in clay. Add `--bare` to hide the crown foliage or use `--blockout` to see the earlier foliage volumes. `tools/check.sh sunreach` tests the crossing, hollow, camera, predicted catches, rope bends and uphill touchdown. `tools/evidence.py profile NAME --sunreach` times two live circuits.

## Combat

Hold the grapple and aim together to turn and shoot behind you mid-swing. The weapon reticle at the center of the screen shows where you aim. A separate marker shows the target anchor for your next cast. Leaves let attacks through. Trunks, branches and platforms stop them.

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Fire a gun, tap for a light sword strike or hold for a heavy sword strike | Left mouse | RT |
| Aim or guard | Right mouse | LT |
| Grapple | F or Mouse 4 | LB |
| Reload | R | X |
| Rifle, laser, sword | 1, 2, 3 | D-pad left, up, right |
| Cycle, previous weapon | Wheel, Q | Y, D-pad down |
| Jump | Space | A |
| Dash, hold to sprint | Shift | Left stick click |
| Reel in, reel out | Z, E | View + X, View + B |
| Dive, brake | X, V | RB, B |
| Free look, recenter | Left Ctrl, C | Hold or tap right stick click |
| Standings | Tab | View |
| Recall or practice reset | Backspace | Hold View + Y |

Reload on solid footing, even at a sprint. Leaving the ground, casting, switching or firing cancels the reload. The laser recharges after a second at rest, including while stowed. If you drain it, wait until full and press fire again. A sword guard covers the front 120° against blades.

A ram deals 15–90 damage at speeds from 10 to 40 m/s if you are more than 0.5 m/s faster. A spawn shield on either ranger turns a ram into a bounce. Health only returns on respawn, after three seconds. Attacking ends the two-second spawn shield early.

## First swing

From the yellow porch, hold **Left Alt** (Mac **Option**) and tap **W**. Release Alt on the amber upswing to reach the fork. For the blue porch, keep Alt down, tap W again and release on the next rise. Mint marks possible first contact, red an obstacle. A ring doesn’t guarantee footing.

Eight oaks ring the four central trees. To reach the eastern oak, start at yellow facing the fork. Hold **Alt**, tap **D**, then tap **W** about 1½ seconds later. Release on the next rise, 1.3–1.5 seconds after **W**, to land on the mossy branch. Face yellow and repeat with two **W** taps to swing back.

- Tap directions to cast, hold to steer. Alt+F rescues you from below. Use Alt+Z or Alt+E for a diagonal and Alt+T for a high anchor. Reel a quick cast with the wheel. On a controller, hold View + RB and tilt the left stick to recast. Release Alt after jumping before recasting or respawning.
- On gamepad, hold LB to swing, release and squeeze again at mint cues. Hold A to jump off. Grappling restores your double jump.
- Tap **Space** or **A** at a full run for a 3.25 m rise and 9 m of travel on level ground. Hold Jump to engage the air brake. Adjust **Jump Height** and **Jump Distance** separately in **Settings → Movement & paths**.
- `make canyon` starts High Canyon practice without saving. Release Alt and press Backspace to reset. See **How to Play** for controls.

## Violet Reach

Choose **Violet Reach** on the title screen to play in the rainforest at first light, or run `make violet` to play without saving.

For the first 55 m crossing, hold **Left Alt** (**Left Option** on Mac) and tap **W** from the mossy branch. Tap **W** again about 1.6 seconds later. Release the modifier on the next rise and hold **V** briefly to land across the gap. Turn around to take the same two anchors home. If you slip, try **Alt+F** before the lower branches are out of reach.

After `make import`, run `tools/check.sh violet violet-bout` for the crossing, backswing, recovery and a full round with three bots. Record the round trip with `make violet-replay MOTION_DIR=build/evidence/NAME`. Use `tools/evidence.py profile NAME --violet` for live frame times. Choose a fresh name for each run.

## Development

See [AGENTS.md](AGENTS.md) for code pointers and checks. `make check-tools` runs lint and Python tests without Godot. `make bundle` needs macOS export templates and writes a locally signed app and ZIP to `build/delivery/`.

`make animations` records fresh 60 Hz clips on launch. Pause with Space, step with ←/→ and toggle Arena to inspect contacts.

Select **Standing jump** or **Fall** and choose **Side** to see the [two-foot jump and 14 m drop](docs/art/standing-jump/decisions.md). **Jumping** and **Falling** pause at the apex and during descent.

Select **Running swing** and **Side** to watch the rope go taut after a running cast. Follow the ranger through the bottom of the swing and watch the release on the upswing. **Held swing** follows four reversals without steering. **Recast** shows a midair anchor change. See the [approved poses and timing](docs/art/grapple/arc/decisions.md) before retuning them.

Select **Running jump** and **Side** to see the [full-speed jump](docs/art/jump/decisions.md) across the fork. **Apex** pauses at frame 37. Step forward to frame 60 for the first foot contact on the downslope.

Compare **Fast release** and **Apex release** with the **Release** button. **Tree impact**, **Wall jump**, **Hang and shimmy** and **Walk off the edge** also have shortcuts to their key moments. See [weight and momentum](docs/art/momentum/decisions.md) for the contact and timing checks.

### Packaged launch timing

Launch the macOS app with Finder or `open` so Launch Services applies the Metal shader loading setting. To compare fresh and repeat launches, run the following from the repository root. Reuse `profile` for the second launch and create a new directory for each fresh pair. This isolates game data while leaving the system Metal cache intact.

```sh
profile=$(mktemp -d "$PWD/build/launch.XXXXXXXX")
python3 -c 'import time; print(time.time())'
open -n -W --env "HOME=$profile" --stdout "$profile/launch.log" --stderr "$profile/errors.log" \
    "build/delivery/Canopy Adventure.app" --args --windowed --resolution 1920x1080 -- --no-save --profile-arena --launch
cat "$profile/launch.log" "$profile/errors.log"
```

Check for `Metal shader loading lazy`, a changed ranger, movement and a clean exit. Subtract the printed start time from each Unix timestamp. The probe sends Right after the first draw, then Enter and W. It reports the next drawn picker frame and the first active frame after the ranger moves 20 cm. Input can register while the title fades in. For replay timings, replace `--launch` with `--short` or `--match`. Match the hook, knockout and restore ticks to the rows in `profile/frames.csv` under the game data directory.

### Gameplay evidence

Use `make run ARGS=--debug-log` to [log a live session](docs/agents/evidence.md#live-play) while you play.

See the [delivery guide](docs/agents/delivery.md) and [capture and comparison recipes](docs/agents/evidence.md). Run `tools/evidence.py --help` for available commands. Make targets render locally. Only the explicit publish command updates the gallery.

After checks and captures finish, preview with `make clean-preview`. **`make clean` rescans and permanently deletes** known logs, notices, review captures and default `build/motion/` takes. Move keepers first. [Cleanup patterns](tools/clean.py) skip symlinks, named evidence, delivery, local tools and unknown folders. `MOTION_DIR` overrides are ignored.

Run `tools/check.sh weapons actions crossing reversal transfer recast-fire encounters geometry violet-geometry combat-pose combat-effects` to check timing, cancellations, matched crossings, cover, blade contact and effects. See [Arena weapons and combat](docs/combat-requirements.md) for the playtest rules.

Use `make combat-record MOTION_DIR=build/evidence/NAME` with a fresh name to record the same crossing from the chase and side cameras. Each movie follows a quiet pass with the rifle, laser, sword and simulated controller passes. Every pass steers right for 24 ticks while looking back. Compare the short gold rifle tracers with the continuous blue laser. The recorded passes check the flash and tracer against the visible muzzle and the shot endpoint. The headless check repeats all five without steering and tests a left turn into a trunk.

In Violet Reach, `turn.avi` follows a held swing through reversal and release. Use `return.avi` to check the same grapple rope attachment from the swivel side.

The **Landing and second cast** movie (`transfer.avi`) follows a backward volley, a running landing and a reload that the second cast interrupts. Use `regrip.avi` to see the magazine and support hand from the side. The separate `recast-fire` check fires on the first tick after the new cast.

Watch `clean.avi` muted at normal speed in Chase. Look for the two blocks, light counter and final heavy sword strike. A deliberate miss and isolated head, torso and leg hits follow the two timed KOs. Step through the same inputs in `close.avi` for contact and `encounters.avi` for the HUD. Use `make rally MOTION_DIR=build/evidence/NAME` for a separate five-KO round against three live bots.

Measure live play with `tools/evidence.py profile NAME`. The `Match overlap` line counts physics ticks with at least two simultaneous attacks during the round. The `attackers` column in each `frames.csv` counts firing rifles and active sword cuts at the sampled frame.

### Asset contracts

The [portrait study](docs/art/ranger-heads/index.html) compares the original heads with the Woodcut and Bristle designs across all five rangers.

Open the [ranger body study](docs/art/ranger-body/index.html) locally to compare the paws, harness and trail gear. Check hand placement on the grapple rope as each paw closes and releases.

- `make armory` rebuilds the three weapons, moving parts and harness from `blender/armory.py`. `make combat-sounds` uses NumPy and imageio-ffmpeg to generate the spatial effects. Run `make import` after rebuilding.
- Ranger meshes use metres and Blender +Y forward. Face measurements use mm above the chin. Vertex RGB is linear, alpha selects finish. Canopy props store per-vertex data in a UV layer named `Motion`. U selects the surface type. Blender V stores 1 − animation weight, so V = 0 gives full weight.
- `make violet-assets` rebuilds the Violet Reach plants, leaf and mist maps and distant trees from `blender/violet.py`. Run `make import` afterward. Four giant trunks carry ten climbable stems. The arena builds the solid wood and collision surfaces together in Godot. The 14 landings and 24 main anchor hints are specified in `game/scripts/violet.gd`.
- `make sunreach-assets` builds the tree, study curves, distant crowns and material maps with Blender. Run `make import` afterward. The 191.69 × 175.97 × 181.91 m timber envelope includes the roots and fine shoots. The exported Heartwood triangles provide the playable surface. The 16 reference footholds and 82 assisted anchor hints in `game/scripts/sunreach.gd` project onto that surface. The branching and root forms draw on [SCATTER](https://www.woodlandtrust.org.uk/about-us/what-we-do/research-and-evidence/scatter-project/), including [laser scans](https://zenodo.org/records/11658042) and [field footage](https://zenodo.org/records/12537511).
- `make sunreach-pair` replays identical inputs in cel and clay and verifies the flight, chase camera, wind, sun, grapple rope and ranger pose before saving the second frame. The 4K files go in `build/evidence/sunreach-pair/`. To change the output size or sample another swing frame use `ARGS="--size=1920x1080 --frame=399"`. `make sunreach-sheet` uses Blender and `rsvg-convert` to create an A1 production sheet under `build/evidence/sunreach-model/`. `make sunreach-silhouettes` renders eight bare views at 45° intervals.
- The scan assets in `game/assets/forest/reach/` are adapted from [Poly Haven under CC0](https://polyhaven.com/license). `sections.tres` stores 72 radial samples across each of 64 cross sections of [Island Tree 01](https://polyhaven.com/a/island_tree_01) and [Dead Tree Trunk 02](https://polyhaven.com/a/dead_tree_trunk_02) in the red and green channels. The four surfaces in `reach_forks.res` are a leader from [Tree Small 02](https://polyhaven.com/a/tree_small_02), a broken stub from Dead Tree Trunk 02 and two reductions of [Dry Branches Medium 01](https://polyhaven.com/a/dry_branches_medium_01). Long spurs keep the denser mesh. Each surface has a matching list of bud positions for foliage. [Bark Brown 02](https://polyhaven.com/a/bark_brown_02) supplies the color, normal and packed surface maps. These assets ship locally and are independent of the plant generator.
- Use `make sky` for EXRs, `make surfaces` for the atlas or `make lighting` for both. `make explorers` generates wear before packing surfaces. Run `make import` after asset changes. Keep layer order identical in `tools/surface_maps.gd` and `surface.gdshaderinc`. RGB packs normal XY and roughness. EXRs supply ambient light and reflections, the directional light supplies sun and shadows.
- `make soundtrack` needs NumPy and `imageio-ffmpeg`.
