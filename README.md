# Canopy Adventure

Choose **Explore** for solo traversal or **Time Trial** to collect every gold coin in any order on Sunreach or High Canyon. The clock starts after the countdown. Pausing freezes it, and a fall keeps your coins while time continues. Follow the gold arrow to the nearest offscreen coin. Your fastest finish is saved separately for each map. **Practice Combat** puts you in High Canyon with weapons and bots.

## Set up and run

Use Godot 4.8, Make and Python 3. Run commands from the repository root. The exported assets are checked in, so Blender is optional for play and tests.

```sh
godot --version
make import
make run
```

The run targets import automatically. If Godot is outside your PATH, set `export GODOT=/path/to/godot` first. For import failures, check `build/import.log`.

| Command | What it opens |
| --- | --- |
| `make sunreach` | Sunreach solo without saving |
| `make canyon` | High Canyon practice without saving |
| `make run ARGS=--no-save` | The main menu without saving |
| `make editor` | The project in the Godot editor |
| `make record` | Record the High Canyon route to `build/gauntlet/canyon.avi` |
| `make animations` | The animation viewer. Space pauses and ←/→ step through frames. |

In Sunreach, hold Left Alt (Option on Mac) and tap W to cast. Tap W again on the rise to transfer. Release Alt and press Backspace to reset.

## Test

```sh
make check-tools
make import
tools/check.sh --list
tools/check.sh sunreach canyon
```

`make check-tools` runs lint and Python tests without Godot. Use `make lint` for just the glossary and code comment checks. After import, pass any IDs from `--list` to `tools/check.sh`. Look in `build/checks/` for logs and `results.tsv`.

Run `make check` for the full suite, including import and tool checks.

## Debug and measure

| Command | Purpose |
| --- | --- |
| `make sunreach ARGS=--debug-log` | Print per-tick input, camera, rope and contact data as `PLAY` records. |
| `make sunreach ARGS=--clay` | Inspect geometry in neutral materials. Add `--bare` to hide crown foliage. |
| `make sunreach-pair ARGS="--size=1920x1080 --frame=399"` | Compare the same swing in cel and clay under `build/evidence/sunreach-pair/`. |
| `tools/evidence.py profile NAME --sunreach` | Measure live frame times over two circuits. Keep the window visible. |
| `tools/evidence.py drills` | List scripted movements for recording and comparison. |
| `tools/evidence.py trace NAME --drill single` | Save a standing jump trace under `build/evidence/NAME/`. |

Replace `NAME` with a fresh name for each capture. See [capture and comparison](docs/agents/evidence.md) for replay, video dependencies and performance checks.

## Rebuild assets

Use Blender for model and sky generation. Set `BLENDER` to the executable path if needed. These targets overwrite generated files. Run `make import` after rebuilding.

| Command | Output |
| --- | --- |
| `make sunreach-assets` | Sunreach Heartwood, distant crowns and material maps |
| `make redwood` | Sunreach redwood, using the existing bark and foliage maps |
| `make explorers` | Ranger models, wear and surface atlas |
| `make armory` | Weapons and harness |
| `make sky` or `make surfaces` | Sky EXRs or the surface atlas |
| `make lighting` | Both sky and surface assets |

Sunreach shares [branch knots](game/assets/sunreach/boughs.json) between Blender and Godot. Each row starts with X, Y, Z and radius in metres. Keep the optional marker name on its knot when reshaping a branch. The final object can offset the start of a floor or hint probe relative to that knot. Rebuild the tree after changing its shape.

Use branch and marker names such as `Crest/graze` in [Sunreach’s hint and perch lists](game/scripts/sunreach.gd). Godot projects them onto Heartwood and checks which branch is closest relative to its radius. Run `tools/check.sh sunreach` to replay the crossing and check marker placement.

See [AGENTS.md](AGENTS.md) for generator conventions, movement references and review steps.

## Package and clean

On macOS, install the Godot 4.8 export templates and run `make bundle`. It runs the full suite, signs the app locally and writes the app and ZIP to `build/delivery/`.

Run `make clean-preview` to list disposable outputs. **`make clean` rescans and permanently deletes** matching logs, notices, review captures and default `build/motion/` takes. Move keepers first. [Cleanup rules](tools/clean.py) preserve named evidence and delivery builds.
