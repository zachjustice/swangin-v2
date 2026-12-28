import argparse
import csv
import json
import math
from pathlib import Path
import sys
from tempfile import NamedTemporaryFile

from review import analyze, compare_motion, require, validate_fields


def groups(path, case, fields, coords, origins):
    runs = {}
    with path.open(newline="", encoding="utf-8-sig") as stream:
        data = csv.reader(stream)
        header = next(data, [])
        require(header and len(header) == len(set(header)), f"Expected unique column names in {path}")
        needed = ["tick"] + ([case] if case else []) + fields + coords + origins
        missing = sorted(set(needed) - set(header))
        require(not missing, f"Missing {missing} in {path}")
        tick_index = header.index("tick")
        case_index = header.index(case) if case else None
        columns = [header.index(k) for k in fields]
        points = [header.index(k) for k in coords]
        root = [header.index(k) for k in origins]
        for n, row in enumerate(data, 2):
            require(len(header) == len(row), f"Bad row {n} in {path}")
            key = row[case_index].strip() if case else "run"
            tick = int(row[tick_index])
            motion, joints = runs.setdefault(key, ({}, {}))
            require(key and tick >= 0 and tick not in motion, f"Invalid or duplicate {key} tick {tick} in {path}")
            values = [row[i] for i in columns]
            validate_fields(values, tick, path)
            motion[tick] = values
            if points:
                xyz = tuple(float(row[i]) for i in points)
                if root:
                    offset = [float(row[i]) for i in root]
                    xyz = tuple(round(v-offset[j % len(root)], 5) for j, v in enumerate(xyz))
                require(all(map(math.isfinite, xyz)), f"Non-finite joint at tick {tick} in {path}")
                joints[tick] = xyz
    require(runs, f"No data in {path}")
    return runs


def files(root, pattern):
    if pattern is None:
        require(root.is_file(), f"Expected a CSV in {root}. Use --glob for directories.")
        return {"": root}
    require(root.is_dir(), f"Expected a directory in {root}")
    return {p.relative_to(root).as_posix(): p for p in root.glob(pattern) if p.is_file()}


def reference_size(event, rows, bones, width):
    if event["kind"] == "delta":
        return 0.0
    tick = event["tick"]
    start = bones.index(event["joint"]) * width
    indices = range(start, start+width)
    step = [rows[tick][i]-rows[tick-1][i] for i in indices]
    if event["kind"] == "accel":
        step = [value-(rows[tick-1][i]-rows[tick-2][i]) for value, i in zip(step, indices)]
    return math.hypot(*step)


def joint_checks(ticks, current, original, bones, width, limits):
    events = []
    result = analyze(ticks, ticks, current, original, bones, width, limits, events)
    new = []
    for hit in events:
        size = reference_size(hit, original, bones, width)
        hit["reference"] = round(size, 7)
        hit["reference_above"] = size > limits[hit["kind"]]
        if not hit["reference_above"]:
            new.append(hit)
    result["new_crossings"] = len(new)
    if new:
        strongest = max(new, key=lambda p: p["value"]/limits[p["kind"]])
        if strongest not in result["flags"]:
            result["flags"].append(strongest)
    return result


def compare_runs(args):
    fields, bones, axes = args.fields, args.bones, args.axes
    require(fields and len(set(fields)) == len(fields), "Provide distinct --fields")
    require("tick" not in fields and args.case not in fields and args.case != "tick",
            "Keep tick, case and invariant fields distinct")
    require(len(set(bones)) == len(bones) and len(axes) in (2, 3) and len(set(axes)) == len(axes),
            "Use distinct bones and two or three axes")
    limits = {k: v for k, v in vars(args).items() if k in ("step", "accel", "delta") and v is not None}
    require(not limits or (bones and all(math.isfinite(v) and v > 0 for v in limits.values())),
            "Limits need bones and positive finite values")
    coords = [b+a for b in bones for a in axes]
    origins = [args.origin+a for a in axes] if args.origin else []
    allowed = set(args.allow)
    require(allowed < set(fields), "Expected changes must leave at least one invariant")
    protected = [k for k in fields if k not in allowed]
    expected = [k for k in fields if k in allowed]

    sources = [files(folder, args.glob) for folder in (args.before, args.after)]
    paths = sorted(set().union(*sources))
    require(paths, "No matching traces")
    out = args.out.resolve()
    require(all(out != p.resolve() for source in sources for p in source.values()), "Choose a separate report path")
    if out.exists():
        require(out.is_file() and not args.out.is_symlink(), f"Choose a report file for {out}")
        previous = json.loads(out.read_text(encoding="utf8"))
        require(isinstance(previous, dict) and previous.get("format") == "animation-scan-1",
                f"Choose a new report path. {out} is not a scan.")
    cases = []
    for name in paths:
        left, right = [groups(source[name], args.case, fields, coords, origins) if name in source else {}
                       for source in sources]
        for key in sorted(left.keys() | right.keys()):
            label = f"{name} / {key}" if name and args.case else name or key
            result = dict(case=label)
            cases.append(result)
            if key not in left or key not in right:
                result["error"] = "missing reference" if key not in left else "missing candidate"
                continue
            (a, orig), (b, curr) = left[key], right[key]
            if a.keys() != b.keys():
                tick = min(a.keys() ^ b.keys())
                result.update(error="missing reference tick" if tick not in a else "missing candidate tick", tick=tick)
                continue
            ticks = sorted(a)
            gap = next((t+1 for t, u in zip(ticks, ticks[1:]) if t+1 != u), None)
            if gap is not None:
                result.update(error="gap in both traces", tick=gap)
                continue
            result.update(first=ticks[0], last=ticks[-1], ticks=len(ticks))
            result.update(compare_motion(fields, a, b, ticks, allowed))
            if bones:
                result.update(joint_checks(ticks, curr, orig, bones, len(axes), limits))
    return dict(format="animation-scan-1", before=str(args.before.resolve()), after=str(args.after.resolve()),
                fields=protected, allowed=expected, origin=args.origin, bones=bones, axes=axes, limits=limits, cases=cases)


def report(args):
    data = compare_runs(args)
    cases = data["cases"]
    failures = [c for c in cases if "error" in c or c["motion"]["changes"]]
    flags = [c for c in cases if c.get("alerts")]
    clean = next((c for c in cases if not c.get("error") and not c["motion"]["changes"] and not c.get("alerts")), None)
    ticks = sum(c.get("ticks", 0) for c in cases)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(mode="w", encoding="utf8", dir=args.out.parent, delete=False) as temp:
        json.dump(data, temp, indent=2, allow_nan=False)
        temp.write("\n")
    Path(temp.name).replace(args.out)
    status = "peaks only" if data["bones"] else "no joint checks"
    if data["limits"]:
        new = sum(bool(c["new_crossings"]) for c in flags)
        status = f"{len(flags)} cases above limits · {new} with new crossings"
    print(f"{len(cases)} cases · {ticks} aligned ticks · {len(failures)} mismatches · {status} · {args.out}")
    for c in cases:
        if c.get("expected", {}).get("fields"):
            print(c["case"], "allowed difference at tick", c["expected"]["motion"]["first"], *c["expected"]["fields"])
            break
    for c in failures[:2]:
        if "error" in c:
            print(c["case"], c["error"], c.get("tick", ""))
        else:
            print(c["case"], "first difference at tick", c["motion"]["first"], "·", ", ".join(c["fields"][:3]))
    if flags:
        def rank(hit):
            return not hit["reference_above"], hit["value"] / data["limits"][hit["kind"]]
        priority = [(c["case"], max(c["flags"], key=rank)) for c in flags]
        for name, hit in sorted(priority, key=lambda item: rank(item[1]), reverse=True)[:2]:
            print(f"Inspect {name} · {hit['kind']} {hit['joint']} {hit['value']:.4g} at tick {hit['tick']}"
                  f" · reference {hit['reference']:.4g}")
    elif data["bones"]:
        for kind in ("step", "accel", "delta"):
            peaks = [(c["peaks"][kind], c["case"]) for c in cases if kind in c.get("peaks", {})]
            if peaks:
                point, name = max(peaks, key=lambda pair: pair[0]["value"])
                print(f"Peak {kind} {point['joint']} {point['value']:.4g} · {name} at tick {point['tick']}")
    if clean:
        print(f"Sample {clean['case']} · ticks {clean['first']}–{clean['last']}")
    return int(bool(failures))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Screen paired headless traces before rendering selected cases.")
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--out", required=True, type=Path, help="JSON report")
    parser.add_argument("--glob", help="Pair matching relative paths under two folders")
    parser.add_argument("--case", help="Case column for multi-run CSVs")
    parser.add_argument("--origin", help="Joint origin column prefix")
    parser.add_argument("--allow", nargs="+", default=[], help="Expected differences among --fields")
    parser.add_argument("--fields", nargs="+", help="Invariant columns, compared exactly")
    parser.add_argument("--bones", nargs="+", default=[])
    parser.add_argument("--axes", nargs="+", default=["_x", "_y", "_z"])
    for metric in ("step", "accel", "delta"):
        parser.add_argument("--"+metric, type=float, help="Visual inspection threshold")
    try:
        sys.exit(report(parser.parse_args()))
    except (OSError, ValueError, TypeError, OverflowError, csv.Error) as error:
        sys.exit(f"Scan input error: {error}")
