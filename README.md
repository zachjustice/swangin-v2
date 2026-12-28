# Canopy Adventure

[![Three Oaks match](docs/swing.jpg)](docs/review/explorer-match.mp4)

Run `make run` with Godot 4.8. Choose a [ranger](docs/review/explorer-cast.jpg) with ←/→. In Three Oaks, knock out three bots by hitting them at ≥10 m/s with a speed advantage over 0.5 m/s. Either shield forces a bounce. First to 100 KOs wins by default.

## First swing

From the yellow porch, hold **Left Alt** (Mac **Option**) and tap **W**. Release Alt on the amber upswing to reach the fork. For the blue porch, keep Alt down, tap W again and release on the next rise. Mint marks possible first contact, red an obstacle. A ring doesn’t guarantee footing.

Eight oaks ring the four central trees. To reach the eastern oak, start at yellow facing the fork. Hold **Alt**, tap **D**, then tap **W** about 1½ seconds later. Release on the next rise, 1.3–1.5 seconds after **W**, to land on the mossy branch. Face yellow and repeat with two **W** taps to swing back.

- Tap directions to cast, hold to steer. Alt+F rescues you from below. Release Alt after jumping before recasting or respawning.
- On gamepad, hold RT to swing, release and squeeze again at mint cues. Hold A to jump off. Grappling restores your double jump.
- `make canyon` starts High Canyon practice without saving. Release Alt and press R to reset. See **How to Play** for controls.

## Development

See [AGENTS.md](AGENTS.md) for code pointers and checks. `make check-tools` runs lint and Python tests without Godot. `make bundle` needs macOS export templates and writes a locally signed app and ZIP to `build/delivery/`.

`make animations` records fresh 60 Hz clips on launch. Pause with Space, step with ←/→ and toggle Arena to inspect contacts.

Select **Standing jump** or **Fall** and choose **Side** to see the [two-foot jump and 14 m drop](docs/art/standing-jump/decisions.md). **Jumping** and **Falling** pause at the apex and during descent.

Select **Running swing** and **Side** for the running catch, low pass and rising release. **Held swing** follows four reversals without steering. **Recast** shows a midair anchor change. See the [approved poses and timing](docs/art/grapple/arc/decisions.md) before retuning them.

Select **Running jump** and **Side** to see the [full-speed jump](docs/art/jump/decisions.md) across the fork. Step through the leg exchange at the apex and the first stride after landing.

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

Use fresh names and FFmpeg or `imageio-ffmpeg`. Record before editing, then repeat with matching inputs.

```sh
tools/evidence.py record first --drill dash --side
tools/evidence.py record second --before first
tools/evidence.py frames second dash 14
```

Open `build/evidence/second/index.html`. Keep both folders together. Use `--observe` only for failing baselines. Godot can exit successfully on script error or early close. Require completion markers before publishing captures.

After checks and captures finish, preview with `make clean-preview`. **`make clean` rescans and permanently deletes** known logs, notices, review captures and default `build/motion/` takes. Move keepers first. [Cleanup patterns](tools/clean.py) skip symlinks, named evidence, delivery, local tools and unknown folders. `MOTION_DIR` overrides are ignored.

### Asset contracts

The [portrait study](docs/art/ranger-heads/index.html) compares the original heads with the Woodcut and Bristle designs across all five rangers.

Open the [ranger body study](docs/art/ranger-body/index.html) locally to compare the paws, harness and trail gear. Step through the rope grip to see each paw close and release.

- Ranger meshes use metres and Blender +Y forward. Face measurements use mm above the chin. Vertex RGB is linear, alpha selects finish. For canopy props, Motion U selects surface and Blender V is 1 − weight.
- Run `make lighting` then `make import`. Keep layer order identical in `tools/surface_maps.gd` and `surface.gdshaderinc`. RGB packs normal XY and roughness. EXRs supply ambient light and reflections, the directional light supplies sun and shadows.
- `make soundtrack` needs NumPy and `imageio-ffmpeg`.
