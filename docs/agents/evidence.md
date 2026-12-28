# Evidence from the repo root

Run from the repository root and use fresh names under `build/evidence/`. Keep reference folders intact. Serialize Godot runs within a worktree. Reuse captures with matching inputs. Record the baseline **before** editing.

## Motion

Find player-facing names and tick counts with `tools/evidence.py drills`. These commands use the running jump as an example.

```sh
tools/evidence.py trace base --drill stride
tools/evidence.py record chase --drill stride
tools/evidence.py record side --drill stride --side
```

After the edit, screen first. Omit the baseline drill for the full lab. `trace --before` repeats the selection and runs the scan. To compare stored runs directly use `scan`. The old skill commands `scan.py --canopy` and `canopy.py` are now `tools/evidence.py scan` and `tools/evidence.py packet`.

```sh
tools/evidence.py trace next --before base
tools/evidence.py scan base next --require stride --out build/stride.json
tools/evidence.py record new-chase --before chase
tools/evidence.py record new-side --before side
tools/evidence.py frames new-chase stride 28
tools/evidence.py packet jump --drill stride --focus 44 --take Original chase side --take Candidate new-chase new-side --no-sheets
tools/evidence.py brief jump
```

Movies need FFmpeg or imageio-ffmpeg. Each repo revision pins a [snapshot of the portable animation tools](../../tools/vendor/animation/). No skill installation is required. For sheets run `build/tools/bin/python tools/evidence.py packet ...` or another Python with Pillow 10.1+ and omit `--no-sheets`.

- A movie's index.html is a quick layout comparison. `report NAME --before OLD` rebuilds it. A trace scan compares 19 exact fields covering movement, grip, actions and chase camera. For intentional changes, pass the same `--allow FIELD ...` to scan and packet (for example `--allow fov`). The packet saves that choice for refreshes. Missing cases and invariant differences fail. `--require` checks coverage across both runs. The scan still compares all recorded cases. Step, acceleration and delta peaks guide inspection. Six joints relative to the actor in world axes cannot prove finger contact.
- Packet imports one or two views per take and checks all 19 fields by default. A mismatch leaves a replay and fails. Watch at 1× then step adjacent frames. The first view supplies the sheet. Focus 44 shows the running leg pass with neighboring takeoff and landing samples. Put side first for a profile sheet. Tick 0 is player frame 0001. In the whole movie use CSV frame minus one. Allow for pose interpolation. The side lens has its own offset. CSV eye describes chase.
- Reuse extracted frames across studies. Edit takes.json for markers or limits and use `brief NAME --refresh` with the same sheet options. Plain brief reads cached results. Legacy recordings have unknown input provenance. Use `--observe` only to document failing baselines. Keep the original source separately, as fingerprints cannot restore files.

## Art

`tools/evidence.py character NAME` renders the imported cast, expressions, hand details and loaded poses. With Pillow use `tools/evidence.py sheet grip BEFORE AFTER` to compare cast.png, hand-grip.png and hang-back.png side by side. Add `--views hand-palm hand-side` for a different selection. Check the gameplay view separately. Use `tools/evidence.py review NAME` for a full world and cast gallery or `tools/evidence.py turntables NAME` for all five Blender turntables. Named reviews keep the raw world inputs alongside gallery/. Inspect those files before publishing. Wind and animated shading can vary between renders. Reuse the saved images for exact comparisons.

With authorization, `tools/evidence.py publish NAME` copies that exact gallery into docs/review without rerendering. Cast galleries replace the tracked explorer-cast.jpg. Inspect the diff.

`make review` renders the wider world and character set. `make sheets` recomposes world boards from existing captures under build/gallery/world. `make turntables` renders Blender views under build/explorer. These targets leave docs untouched.
