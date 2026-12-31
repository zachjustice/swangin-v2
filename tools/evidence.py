#!/usr/bin/env python3

import argparse
import csv
from hashlib import sha256
import itertools
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
RUNS = Path("build/evidence")
GALLERY = Path("docs/review")


def name(value):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_.-]*", value):
        raise ValueError(f"Invalid name {value!r}. Use letters, digits, underscores, dots or dashes.")
    return value


def ffmpeg():
    path = shutil.which("ffmpeg")
    if path:
        return path
    try:
        from imageio_ffmpeg import get_ffmpeg_exe
        return get_ffmpeg_exe()
    except ImportError:
        for path in (ROOT / "build/tools/lib").glob("python*/site-packages/imageio_ffmpeg/binaries/ffmpeg-*"):
            if os.access(path, os.X_OK):
                return path
        raise ValueError("Install FFmpeg or use a Python environment with imageio-ffmpeg.") from None


def run(log, command, marker):
    with log.open("w") as output:
        result = subprocess.run(command, stdout=output, stderr=subprocess.STDOUT)
    text = log.read_text(errors="replace")
    error = next((s for s in text.splitlines() if "ERROR:" in s or "SCRIPT ERROR" in s), "")
    if result.returncode or error or marker not in text:
        raise ValueError(f"{error or 'Incomplete run'}. See {log}")
    return text


def digest(path):
    with path.open("rb") as stream:
        value = sha256()
        for chunk in iter(lambda: stream.read(1024*1024), b""):
            value.update(chunk)
        return value.hexdigest()


def snapshot():
    def git(*args):
        return subprocess.check_output(["git", *args], text=True).rstrip("\n")

    paths = ["game", "tests/*.gd", "Makefile", "tools/evidence.py", "tools/motion.py", "blender/*.py"]
    dirty = git("status", "--porcelain", "-uall", "--", *paths).splitlines()
    files = git("ls-files", "-co", "--exclude-standard", "-z", "--", *paths).split("\0")
    hashes = {f: digest(Path(f)) for f in sorted(files) if f and Path(f).is_file()}
    return dict(commit=git("rev-parse", "HEAD"), dirty=dirty,
                source=sha256(json.dumps(hashes).encode()).hexdigest(),
                rig={k: v for k, v in hashes.items() if re.fullmatch("game/assets/models/explorer.*[.]glb", k)},
                scene="game/scenes/main.tscn", inputs={k: hashes[k] for k in (
                    "tests/motion_lab.gd", "tests/capture_input.gd", "game/scripts/playback.gd")})


def summary(folder, movie=True):
    data = json.loads((folder / "summary.json").read_text())
    if data.get("name") != folder.name or (movie and not (folder / "take.mp4").is_file()):
        raise ValueError(f"No matching recording in {folder}")
    if "clips" not in data:
        raise ValueError(f"Expected a movement recording in {folder}")
    if "recipe" in data:
        if data["recipe"]["version"] != 1:
            raise ValueError(f"Unsupported capture recipe in {folder}")
        expected_files = {"run.csv"} if data["size"] == "headless" else {"take.csv", "take.mp4"}
        if set(data["files"]) != expected_files:
            raise ValueError(f"Incomplete capture manifest in {folder}")
        for filename, expected in data["files"].items():
            if digest(folder / filename) != expected:
                raise ValueError(f"Changed evidence in {folder}/{filename}")
    else:
        print(f"{folder.name} is legacy evidence with unknown provenance", file=sys.stderr)
    trace = folder/("run.csv" if data["size"] == "headless" else "take.csv")
    observed = drills(trace)
    for key in set(observed) | set(data["clips"]):
        for field in ("start", "ticks"):
            if observed.get(key, {}).get(field) != data["clips"].get(key, {}).get(field):
                raise ValueError(f"Trace disagrees with {key} {field} in {folder}")
    return data


def lengths():
    source = (ROOT / "tests/motion_lab.gd").read_text()
    lab = source.partition("const LENGTH := {")[2].partition("}")[0]
    if not lab:
        raise ValueError("Missing drill lengths in tests/motion_lab.gd")
    return json.loads("{"+lab.rstrip().rstrip(",")+"}")


def drills(path):
    result = {}
    with path.open(newline="") as stream:
        for key, group in itertools.groupby(csv.DictReader(stream), lambda row: row["drill"]):
            rows = list(group)
            start = int(rows[0]["frame"])
            if key in result or len(rows) < 2 or start < 1:
                raise ValueError(f"Invalid sequence in {key}")
            for i, row in enumerate(rows):
                if int(row["tick"]) != i or int(row["frame"]) != start + i:
                    raise ValueError(f"Missing tick or frame in {key}")
            eyes = [[float(r["eye_" + a]) for a in "xyz"] for r in rows]
            jumps = [math.dist(a, b) for a, b in zip(eyes, eyes[1:])]
            largest = max(jumps)
            result[name(key)] = dict(start=start - 1, ticks=len(rows),
                                     eye_step_m=round(largest, 3), eye_tick=jumps.index(largest) + 1)
    if not result:
        raise ValueError(f"No movement samples in {path}")
    return result


def record(args, folder, old):
    movie = args.action == "record"
    encoder = ffmpeg() if movie else None
    if old:
        if movie == (old["size"] == "headless"):
            raise ValueError("Repeat a trace with trace or a movie with record")
        if args.drill or args.side:
            raise ValueError("--before already selects the drill and view")
        args.drill, args.side = old["drill"], old["side"]
    flags = "--side" if args.side else ""
    if args.drill:
        flags += " --drill=" + name(args.drill)
    if args.observe:
        flags += " --observe"
    folder.mkdir(parents=True)
    source = snapshot()
    command = ["make", "motion-record" if movie else "playtest", f"MOTION_DIR={folder}", f"ARGS={flags}"]
    if movie:
        if old and not re.fullmatch(r"\d+x\d+", old["size"]):
            raise ValueError("Expected a movie resolution")
        command.append("RESOLUTION=" + (old["size"] if old else "1920x1080"))
    log = run(folder / "record.log", command,
              "Motion observations  " if args.observe else "Motion lab  ")
    if snapshot()["source"] != source["source"]:
        raise ValueError(f"Capture inputs changed during {args.name}")
    trace = "take.csv" if movie else "run.csv"
    clips = drills(folder / trace)
    sizes = lengths()
    required = {args.drill: sizes[args.drill]} if args.drill else sizes
    if {key: item["ticks"] for key, item in clips.items()} != required:
        raise ValueError(f"Unexpected drill coverage in {folder}")
    displays = {}
    for item in re.findall(r"^Capture (.+)$", log, re.M):
        display = json.loads(item)
        displays[display.pop("drill")] = display
    if displays.keys() != clips.keys() or any(
            d["view"] != ("side" if args.side else "chase") or d["hz"] != 60 for d in displays.values()):
        raise ValueError(f"Unexpected camera or rate in {folder}/record.log")
    engine = next((line for line in log.splitlines() if line.startswith("Godot Engine")), "")
    if not engine:
        raise ValueError(f"Missing engine identification in {folder}/record.log")
    seeds = re.search(r"^Motion seeds (\d+) (\d+)$", log, re.M)
    if not seeds:
        raise ValueError(f"Missing seeds in {folder}/record.log")
    recipe = dict(version=1, command=command, **source, displays=displays, seed=int(seeds[1]), bot_seed=int(seeds[2]),
                  mode="observed" if args.observe else "asserted", frame="CSV frame minus one, zero-based movie",
                  engine=engine)
    files = {trace: digest(folder / trace)}
    size = "headless"
    if movie:
        dimensions = re.search(r"recording movie in (\d+)[×x](\d+) @ 60 FPS", log)
        if not dimensions:
            raise ValueError(f"Missing 60 Hz movie in {folder}/record.log")
        size = "x".join(dimensions.groups())
        raw = folder / "take.avi"
        encoded = run(folder / "encode.log", [encoder, "-nostdin", "-xerror", "-progress", "pipe:1", "-nostats",
            "-i", raw, "-c:v", "libx264", "-crf", "17",
            "-preset", "veryfast", "-pix_fmt", "yuv420p", "-g", "30", "-c:a", "aac",
            "-movflags", "+faststart", folder / "take.mp4"], "progress=end")
        counts = re.findall(r"^frame=\s*(\d+)$", encoded, re.M)
        if not counts or int(counts[-1]) < max(c["start"] + c["ticks"] for c in clips.values()):
            raise ValueError(f"Incomplete video. Kept the original at {raw}")
        raw.unlink()
        files["take.mp4"] = digest(folder / "take.mp4")
    result = next(line for line in log.splitlines() if line.startswith(("Motion lab ", "Motion observations ")))
    data = dict(name=args.name, drill=args.drill, side=args.side, size=size, result=result, clips=clips, recipe=recipe, files=files)
    (folder / "summary.json").write_text(json.dumps(data, indent=2) + "\n")
    return data


def compatible(old, data, allow=()):
    a, b = old.get("recipe"), data.get("recipe")
    if b and b.get("mode") == "observed":
        raise ValueError(f"{data['name']} is observation only. Use it as a baseline or recapture without --observe")
    if not a or not b:
        return

    def setting(recipe, key):
        if key != "displays" or "fov" not in allow:
            return recipe[key]
        return {drill: dict(display, fov=None) for drill, display in recipe[key].items()}

    for key in ("inputs", "engine", "scene", "seed", "bot_seed", "displays"):
        if setting(a, key) != setting(b, key):
            raise ValueError(f"Unmatched {key} in {old['name']} and {data['name']}")
    if a["rig"] != b["rig"]:
        print("Rig changed. Check intended model differences.")


def render(args, folder):
    folder.mkdir(parents=True)
    source = snapshot()
    command = ["make", args.action, f"REVIEW_DIR={folder.resolve()}", f"STUDIO_DIR={folder.resolve()}", "RESOLUTION=1920x1080"]
    marker, count = {"character": ("Explorer passed", 4), "turntables": ("Blender quit", 8),
                     "review": ("Saved basin", 15)}[args.action]
    log = run(folder / "render.log", command, marker)
    if args.action == "review" and ("Explorer passed" not in log or "Motion blur review passed" not in log):
        raise ValueError(f"Incomplete world review. See {folder}/render.log")
    gallery = folder / "gallery"
    files = {p.name: digest(p) for p in gallery.glob("*.jpg")}
    if len(files) != count or source["source"] != snapshot()["source"]:
        raise ValueError(f"Incomplete or mixed render in {folder}")
    stills = {p.name: digest(p) for p in folder.glob("*.png")}
    data = dict(name=args.name, command=command, **source, gallery=files, stills=stills)
    (folder / "summary.json").write_text(json.dumps(data, indent=2)+"\n")
    print(f"{folder}/gallery · {len(files)} images")


def sheet(args):
    try:
        from PIL import Image, ImageDraw, ImageOps
    except ImportError:
        raise ValueError("Use Python with Pillow 10.1+ for sheets") from None
    views = [name(v) for v in args.views]
    runs = [name(k) for k in args.runs]
    sizes = {}
    board = Image.new("RGB", (480*len(runs), 300*len(views)), "#161e1b")
    draw = ImageDraw.Draw(board)
    files = {}
    for column, run_name in enumerate(runs):
        folder = RUNS/run_name
        data = json.loads((folder/"summary.json").read_text())
        if data.get("name") != run_name or "gallery" not in data:
            raise ValueError(f"Expected a named character render in {folder}")
        for row, view in enumerate(views):
            path = folder/(view+".png")
            files[str(path)] = digest(path)
            if "stills" in data and files[str(path)] != data["stills"].get(path.name):
                raise ValueError(f"Changed still in {path}")
            x, y = column*480, row*300
            with Image.open(path) as image:
                if sizes.setdefault(view, image.size) != image.size:
                    raise ValueError(f"Unmatched size in {path}")
                tile = ImageOps.contain(image, (480, 270))
                board.paste(tile, (x+(480-tile.width)//2, y+30))
            draw.text((x+8, y+7), run_name+" / "+view, font_size=15)
    out = RUNS/name(args.name)
    out.mkdir(parents=True)
    board.save(out/"sheet.jpg", quality=92)
    (out/"summary.json").write_text(json.dumps(dict(runs=runs, views=views, files=files), indent=2)+"\n")
    print(out/"sheet.jpg")


def publish(folder):
    data = json.loads((folder / "summary.json").read_text())
    gallery = folder / "gallery"
    files = {p.name: digest(p) for p in gallery.glob("*.jpg")}
    if not files or files != data.get("gallery") or data["name"] != folder.name:
        raise ValueError(f"Missing or changed gallery in {folder}")
    target = GALLERY
    target.mkdir(parents=True, exist_ok=True)
    for filename in files:
        if (target / filename).is_symlink() or (gallery / filename).is_symlink():
            raise ValueError(f"Unexpected gallery symlink for {filename}")
    for filename in files:
        shutil.copyfile(gallery / filename, target / filename)
    print(f"Updated {len(files)} images in {target}")


def report(folder, data, old):
    def layout(run):
        return run["size"], run["side"], {k: v["ticks"] for k, v in run["clips"].items()}

    if old:
        if old["name"] == data["name"] or layout(old) != layout(data):
            raise ValueError("Choose two different runs with the same drills, view and size")
        compatible(old, data)
        data["before"] = old["name"]
        (folder / "summary.json").write_text(json.dumps(data, indent=2) + "\n")
    template = Path(__file__).with_name("evidence.html").read_text()
    payload = json.dumps([old, data] if old else [data]).replace("<", "\\u003c")
    (folder / "index.html").write_text(template.replace("__RECORDINGS__", payload))
    print(f"{data['result']}\nSee {folder}/index.html and {folder}/summary.json")


def frames(args, folder):
    data = summary(folder)
    runs = [data]
    if "before" in data:
        runs.insert(0, summary(RUNS / name(data["before"])))
        compatible(runs[0], data)
    command = [ffmpeg(), "-nostdin", "-loglevel", "error", "-y"]
    filters = []
    for i, take in enumerate(runs):
        clip = take["clips"].get(args.drill)
        if not clip or not 0 <= args.tick <= clip["ticks"] - 4:
            raise ValueError("Pick a recorded drill and a starting tick with four frames available")
        start = clip["start"] + args.tick
        command.extend(["-i", RUNS / name(take["name"]) / "take.mp4"])
        filters.append(f"[{i}:v]trim=start_frame={start}:end_frame={start+4},scale=480:-2,tile=4x1[row{i}]")
    if len(runs) == 2:
        filters.append("[row0][row1]vstack[out]")
    path = folder / f"{name(args.drill)}-{args.tick}.jpg"
    subprocess.run(command + ["-filter_complex", ";".join(filters), "-map",
        "[out]" if len(runs) == 2 else "[row0]", "-frames:v", "1", "-q:v", "2", path], check=True)
    print(path)


def profile(folder, scene=None):
    folder.mkdir(parents=True)
    data = {}
    if shutil.which("pmset"):
        data["power"] = subprocess.check_output(["pmset", "-g", "batt"], text=True).splitlines()[0]
    for test in ((scene,) if scene else ("stress", "match")):
        target = folder / test
        flags = f"--no-save --profile-dir=res://../{target}"
        if test != "stress":
            flags += f" --{test}"
        log = run(folder / f"{test}.log", ["make", "profile", "RESOLUTION=1920x1080 --no-focus --always-on-top",
                                         f"ARGS={flags}"], "Samples written to ")
        with (target / "frames.csv").open() as stream:
            times = sorted(float(r["frame_ms"]) for r in csv.DictReader(stream))
        if not times:
            raise ValueError(f"No samples in {target}")
        n = len(times)
        data[test] = dict(display=next(s for s in log.splitlines() if s.startswith("Resolution ")),
                          frames=n, fps=round(1000*n / sum(times), 1), p95_ms=round(times[int(.95*n)], 2),
                          over_25_ms=sum(t > 25 for t in times))
        print(f"{test}  {data[test]['fps']} FPS  p95 {data[test]['p95_ms']} ms  {data[test]['over_25_ms']} over 25 ms")
    (folder / "summary.json").write_text(json.dumps(data, indent=2) + "\n")
    print(folder / "summary.json")


def list_drills():
    viewer = (ROOT / "tools/animations.gd").read_text().partition("const CLIPS := {")[2].partition("}")[0]
    labels = json.loads("{"+viewer.rstrip().rstrip(",")+"}")
    for key, ticks in sorted(lengths().items()):
        print(f"{key:12} {ticks:4}  {labels.get(key, '')}")


def main():
    if __package__:
        from . import motion
    else:
        import motion
    os.chdir(ROOT)
    parser = argparse.ArgumentParser(description='Keep named gameplay captures and live frame timings under build/evidence/.')
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("character", help="Render imported rangers into a fresh named folder").add_argument("name")
    sub.add_parser("turntables", help="Render Blender turntables and stage a gallery").add_argument("name")
    sub.add_parser("review", help="Render the world and imported cast and stage a gallery").add_argument("name")
    sub.add_parser("publish", help="Copy a verified named gallery to docs/review").add_argument("name")
    sub.add_parser("drills", help="List drill IDs, ticks and animation viewer names").set_defaults(handler=lambda _: list_drills())
    grid = sub.add_parser("sheet", help="Compare saved character PNGs in a grid with Pillow")
    grid.add_argument("name")
    grid.add_argument("runs", nargs="+")
    grid.add_argument("--views", nargs="+", default=["cast", "hand-grip", "hang-back"])
    grid.set_defaults(handler=sheet)
    motion.commands(sub)
    for action, description in [("trace", "Save motion data without rendering or compare it with --before"), ("record", "Capture a movie")]:
        capture = sub.add_parser(action, help=description)
        capture.add_argument("name")
        mode = capture.add_mutually_exclusive_group()
        mode.add_argument("--before")
        mode.add_argument("--observe", action="store_true", help="Keep a baseline even if assertions differ")
        capture.add_argument("--drill", choices=lengths())
        capture.add_argument("--side", action="store_true")
    page = sub.add_parser("report", help="Rebuild a viewer from saved recordings")
    page.add_argument("name")
    page.add_argument("--before")
    strip = sub.add_parser("frames", help="Extract four consecutive frames, earlier run on top")
    strip.add_argument("name")
    strip.add_argument("drill")
    strip.add_argument("tick", type=int)
    timing = sub.add_parser("profile", help="Time a live stress test and match at 1080p")
    timing.add_argument("name")
    location = timing.add_mutually_exclusive_group()
    location.add_argument("--violet", dest="scene", action="store_const", const="violet", help="Time two live crossings of Violet Reach")
    location.add_argument("--sunreach", dest="scene", action="store_const", const="sunreach", help="Time two circuits of the Sunreach tree")
    args = parser.parse_args()
    if hasattr(args, "handler"):
        return args.handler(args)
    folder = RUNS / name(args.name)
    if args.action in ("character", "review", "turntables"):
        return render(args, folder)
    if args.action == "publish":
        return publish(folder)
    if args.action == "frames":
        frames(args, folder)
    elif args.action == "profile":
        profile(folder, args.scene)
    else:
        data = summary(folder) if args.action == "report" else {}
        before = args.before or data.get("before")
        old = summary(RUNS / name(before), args.action != "trace") if before else None
        if args.action in ("trace", "record"):
            data = record(args, folder, old)
        if args.action == "trace":
            print(data["result"], folder / "summary.json", flush=True)
            if old:
                return motion.scan(before, args.name, folder / "scan.json")
        else:
            report(folder, data, old)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (KeyError, TypeError, csv.Error, OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
