import csv
from hashlib import sha256
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import sys

if __package__:
    from .evidence import ROOT, RUNS, compatible, digest, drills, ffmpeg, lengths, name, summary
else:
    from evidence import ROOT, RUNS, compatible, digest, drills, ffmpeg, lengths, name, summary

BONES = ["left_hand", "right_hand", "left_toe", "right_toe", "hip", "head"]
FIELDS = ["grip", "grounded", "hooked", "brake", "ready", "dashes"] + [
    name+"_"+axis for name in ["feet", "v", "eye", "rotation"] for axis in "xyz"] + ["fov"]


def require(ok, message):
    if not ok:
        raise ValueError(message)


def coverage(meta, required):
    actual = {key: clip["ticks"] for key, clip in meta["clips"].items()}
    missing = [key for key, count in required.items() if actual.get(key) != count]
    require(not missing, f"{meta['name']} missing or incomplete: {', '.join(missing)}")


def load(label, movie=False):
    folder = RUNS/name(label)
    meta = summary(folder, movie)
    trace = folder/("run.csv" if meta["size"] == "headless" else "take.csv")
    observed = drills(trace)
    for key in set(observed) | set(meta["clips"]):
        for field in ("start", "ticks"):
            require(observed.get(key, {}).get(field) == meta["clips"].get(key, {}).get(field),
                    f"Trace disagrees with {key} {field} in {folder}")
    if meta.get("recipe", {}).get("mode") == "observed":
        print(f"{label} is observation only")
    return meta, trace


def tool(script, *args):
    path = ROOT/"tools/vendor/animation/scripts"/(script+".py")
    sys.stdout.flush()
    return subprocess.run([sys.executable, "-B", path, *args]).returncode


def scan(before, after, out, required=None, allow=(), limits=()):
    old, left = load(before)
    new, right = load(after)
    require(left != right, "Choose different runs")
    sizes = lengths()
    keys = required or ([old["drill"]] if old["drill"] else sizes)
    for meta in (old, new):
        coverage(meta, {key: sizes[key] for key in keys})
    require(old["size"] == new["size"] and old["side"] == new["side"], "Match size and view")
    compatible(old, new, allow)
    return tool("scan", left, right, "--case", "drill", "--fields", *FIELDS, "--bones", *BONES,
                "--origin", "feet", "--out", out, *(["--allow", *allow] if allow else []), *limits)


def recording(path, meta, drill):
    clip = meta["clips"][drill]
    with path.open(newline="") as stream:
        rows = [row for row in csv.DictReader(stream) if row["drill"] == drill]
    require(rows and len(rows) == clip["ticks"], f"Incomplete {drill} recording in {path}")
    for tick, row in enumerate(rows):
        require(int(row["tick"]) == tick and int(row.pop("frame")) == clip["start"]+tick+1,
                f"Recording and trace disagree at {tick} in {path}")
    return rows


def frames(movie, target, start, length):
    target.mkdir()
    subprocess.run([ffmpeg(), "-nostdin", "-v", "error", "-xerror", "-i", movie, "-an", "-vf",
                    f"trim=start_frame={start}:end_frame={start+length}", "-fps_mode", "passthrough",
                    "-start_number", "0", "-q:v", "2", target/"%04d.jpg"], check=True)
    require(len(list(target.glob("*.jpg"))) == length, f"Incomplete frames from {movie}")


def traces(folder, rows):
    with (folder/"motion.csv").open("w", newline="") as stream:
        table = csv.DictWriter(stream, ["tick"]+FIELDS, extrasaction="ignore")
        table.writeheader()
        table.writerows(rows)
    with (folder/"joints.csv").open("w", newline="") as stream:
        table = csv.writer(stream)
        table.writerow(["tick"]+[joint+"_"+axis for joint in BONES for axis in "xyz"])
        for row in rows:
            table.writerow([row["tick"]]+[round(float(row[joint+"_"+axis])-float(row["feet_"+axis]),5)
                                        for joint in BONES for axis in "xyz"])


def markers(rows):
    keys = {"hooked": ["Release","Cast"], "grounded":["Air","Ground"], "brake":["Unbrake","Brake"]}
    marks = {0:"Start"}
    for i, (a,b) in enumerate(zip(rows, rows[1:]), start=1):
        labels = [names[int(b[k])] for k,names in keys.items() if a[k] != b[k]]
        if a["dashes"] != b["dashes"]:
            labels.append("Dash")
        if labels:
            marks[i] = " + ".join(labels)
    marks.setdefault(len(rows)-1, "End")
    return marks


def cache_hash(folder):
    files = [folder/"motion.csv", folder/"joints.csv", *sorted((folder/"images").glob("*.jpg"))]
    return sha256("".join(f.name+digest(f) for f in files).encode()).hexdigest()


def extract(path, clip, drill, rows):
    movie = path.with_suffix(".mp4")
    key = digest(movie) + digest(path) + str(clip["start"])
    cache = path.parent/("clip-"+drill)
    if cache.exists():
        require((cache/"source").read_text() == key+cache_hash(cache), f"Changed cache. Move {cache} aside and retry")
        return cache
    with TemporaryDirectory(dir=path.parent) as temp:
        stage = Path(temp)/"clip"
        stage.mkdir()
        frames(movie, stage/"images", clip["start"], len(rows))
        traces(stage, rows)
        (stage/"source").write_text(key+cache_hash(stage))
        stage.rename(cache)
    return cache


def packet(args):
    out = RUNS/name(args.name)
    require(not out.exists(), f"Choose a fresh study name instead of {out}")
    drill = args.drill
    require(args.focus is None or 0 <= args.focus < lengths()[drill], "Focus outside drill")
    takes = []
    references = {}
    sources = {}
    for label, *runs in args.take:
        require(1 <= len(runs) <= 2, "Supply a label and one or two run names per --take")
        views = {}
        previous = None
        for run in runs:
            meta, path = load(run, True)
            coverage(meta, {drill: lengths()[drill]})
            sources[run] = meta.get("recipe", {}).get("mode", "legacy")
            view = "Side" if meta["side"] else "Chase"
            require(view not in views, f"Duplicate {view} for {label}")
            if takes:
                require(view in references, f"Missing reference for {view}")
                ref = references[view]
                require(ref["size"] == meta["size"] and ref["name"] != run, f"Check {view} size and names")
                compatible(ref, meta, args.allow)
            else:
                references[view] = meta
            rows = recording(path, meta, drill)
            if previous:
                require(previous.get("recipe", {}).get("source") == meta.get("recipe", {}).get("source")
                        and rows == prior, f"Mixed builds or different camera traces for {label}")
                require(previous["size"] == meta["size"], f"Mixed camera sizes for {label}")
            previous, prior = meta, rows
            cache = extract(path, meta["clips"][drill], drill, rows)
            base = Path(os.path.relpath(cache, out))
            views[view] = str(base/"images")
        require(views.keys() == references.keys(), f"Missing camera for {label}")
        if not takes:
            marks = markers(rows)
        takes.append(dict(name=label, views=views, joints=str(base/"joints.csv"), motion=str(base/"motion.csv")))
    caveats = ", ".join(f"{run} ({mode})" for run, mode in sources.items() if mode != "asserted")
    scene = dict(id=drill, title=drill.title(), markers=marks, bones=BONES, unit=" m", takes=takes,
                 note="Scripted play at 60 Hz. Reference events. Joints relative to feet in world axes.")
    if args.allow:
        scene["allow"] = args.allow
        scene["note"] += " Allowed changes: "+", ".join(args.allow)+"."
    if caveats:
        scene["note"] += " Coverage caveats: "+caveats
    if args.focus is not None:
        scene["focus"] = args.focus
    out.mkdir(parents=True)
    manifest = out/"takes.json"
    manifest.write_text(json.dumps(dict(title="Canopy Adventure", fps=60, sources=sources, scenes=[scene]), indent=2)+"\n")
    return tool("review", manifest, "--brief", *([] if args.sheets else ["--no-sheets"]))


def brief(args):
    folder = RUNS/name(args.name)
    source = folder/"review"
    if args.refresh:
        source = folder/"takes.json"
        config = json.loads(source.read_text())
        drill = config["scenes"][0]["id"]
        require(drill in lengths(), f"Unknown drill {drill}")
        for run in config["sources"]:
            meta, trace = load(run, True)
            extract(trace, meta["clips"][drill], drill, recording(trace, meta, drill))
    return tool("review", source, "--brief", *(["--no-sheets"] if args.no_sheets else []))


def commands(sub):
    screen = sub.add_parser("scan", help="Compare two saved traces or movies")
    screen.add_argument("before")
    screen.add_argument("after")
    screen.add_argument("--out", type=Path, required=True)
    screen.add_argument("--require", nargs="+", choices=lengths(), help="Required drills, default to baseline selection")
    metrics = ("step", "accel", "delta")
    for metric in metrics:
        screen.add_argument("--"+metric, type=float)
    screen.set_defaults(handler=lambda a: scan(a.before, a.after, a.out, a.require, a.allow,
        [v for k in metrics if getattr(a, k) is not None for v in ("--"+k, str(getattr(a, k)))]))
    study = sub.add_parser("packet", help="Build a synchronized review from saved movies")
    for command in (screen, study):
        command.add_argument("--allow", nargs="+", choices=FIELDS, default=[])
    study.add_argument("name")
    study.add_argument("--drill", required=True, choices=lengths())
    study.add_argument("--take", nargs="+", action="append", required=True, metavar="LABEL_OR_RUN")
    study.add_argument("--focus", type=int, help="Center review on this simulation tick")
    study.add_argument("--no-sheets", dest="sheets", action="store_false")
    study.set_defaults(handler=packet)
    query = sub.add_parser("brief", help="Read cached verdict or refresh after editing takes.json")
    query.add_argument("name")
    query.add_argument("--refresh", action="store_true")
    query.add_argument("--no-sheets", action="store_true")
    query.set_defaults(handler=brief)
