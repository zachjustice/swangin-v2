#!/usr/bin/env python3
"""Keep named gameplay captures and live frame timings under build/evidence/."""

import argparse
import csv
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
        # The project tools environment may have its own bundled encoder.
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


def summary(folder):
    data = json.loads((folder / "summary.json").read_text())
    if data.get("name") != folder.name or not (folder / "take.mp4").is_file():
        raise ValueError(f"No matching recording in {folder}")
    return data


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
            # Godot counts the current process frame. The movie starts at frame zero.
            largest = max(jumps)
            result[name(key)] = dict(start=start - 1, ticks=len(rows),
                                     eye_step_m=round(largest, 3), eye_tick=jumps.index(largest) + 1)
    if not result:
        raise ValueError(f"No movement samples in {path}")
    return result


def record(args, folder, old):
    encoder = ffmpeg()
    if old:
        if args.drill or args.side:
            raise ValueError("--before already selects the drill and view")
        args.drill, args.side = old["drill"], old["side"]
    flags = "--side" if args.side else ""
    if args.drill:
        flags += " --drill=" + name(args.drill)
    if args.observe:
        flags += " --observe"
    folder.mkdir(parents=True)
    log = run(folder / "record.log", ["make", "motion-record", f"MOTION_DIR={folder}", f"ARGS={flags}"],
              "Motion observations  " if args.observe else "Motion lab  ")
    movie = re.search(r"recording movie in (\d+)[×x](\d+) @ 60 FPS", log)
    if not movie:
        raise ValueError(f"Missing 60 Hz movie in {folder}/record.log")
    size = "x".join(movie.groups())
    clips = drills(folder / "take.csv")
    raw = folder / "take.avi"
    encoded = run(folder / "encode.log", [encoder, "-nostdin", "-xerror", "-progress", "pipe:1", "-nostats",
        "-i", raw, "-c:v", "libx264", "-crf", "17",
        "-preset", "veryfast", "-pix_fmt", "yuv420p", "-g", "30", "-c:a", "aac",
        "-movflags", "+faststart", folder / "take.mp4"], "progress=end")
    counts = re.findall(r"^frame=\s*(\d+)$", encoded, re.M)
    if not counts or int(counts[-1]) < max(c["start"] + c["ticks"] for c in clips.values()):
        raise ValueError(f"Incomplete video. Kept the original at {raw}")
    raw.unlink()
    result = next(line for line in log.splitlines() if line.startswith("Motion "))
    data = dict(name=args.name, drill=args.drill, side=args.side, size=size, result=result, clips=clips)
    (folder / "summary.json").write_text(json.dumps(data, indent=2) + "\n")
    return data


def report(folder, data, old):
    def layout(run):
        return run["size"], run["side"], {k: v["ticks"] for k, v in run["clips"].items()}

    if old:
        if old["name"] == data["name"] or layout(old) != layout(data):
            raise ValueError("Choose two different runs with the same drills, view and size")
        data["before"] = old["name"]
        (folder / "summary.json").write_text(json.dumps(data, indent=2) + "\n")
    template = Path(__file__).with_name("evidence.html").read_text()
    payload = json.dumps([old, data] if old else [data]).replace("<", "\\u003c")
    (folder / "index.html").write_text(template.replace("/*RECORDINGS*/", payload))
    print(f"{data['result']}\nSee {folder}/index.html and {folder}/summary.json")


def frames(args, folder):
    data = summary(folder)
    runs = [data]
    if "before" in data:
        runs.insert(0, summary(RUNS / name(data["before"])))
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


def profile(folder):
    folder.mkdir(parents=True)
    data = {}
    if shutil.which("pmset"):
        data["power"] = subprocess.check_output(["pmset", "-g", "batt"], text=True).splitlines()[0]
    for test in ("stress", "match"):
        target = folder / test
        flags = f"--no-save --profile-dir=res://../{target}" + (" --match" if test == "match" else "")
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


def main():
    os.chdir(ROOT)
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    capture = sub.add_parser("record", help="Capture movement or repeat a previous run for comparison")
    capture.add_argument("name")
    capture.add_argument("--before")
    capture.add_argument("--drill")
    capture.add_argument("--side", action="store_true")
    capture.add_argument("--observe", action="store_true", help="Keep a baseline even if assertions differ")
    page = sub.add_parser("report", help="Rebuild a viewer from saved recordings")
    page.add_argument("name")
    page.add_argument("--before")
    strip = sub.add_parser("frames", help="Extract four consecutive frames, earlier run on top")
    strip.add_argument("name")
    strip.add_argument("drill")
    strip.add_argument("tick", type=int)
    sub.add_parser("profile", help="Time a live stress test and match at 1080p").add_argument("name")
    args = parser.parse_args()
    folder = RUNS / name(args.name)
    if args.action == "frames":
        frames(args, folder)
    elif args.action == "profile":
        profile(folder)
    else:
        data = summary(folder) if args.action == "report" else {}
        before = args.before or data.get("before")
        old = summary(RUNS / name(before)) if before else None
        if args.action == "record":
            data = record(args, folder, old)
        report(folder, data, old)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
