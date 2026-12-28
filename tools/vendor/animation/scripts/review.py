import argparse
import csv
from hashlib import sha256
import json
import math
import os
from itertools import chain
from pathlib import Path
import re
import sys
from urllib.parse import quote, urlencode


def require(ok, message):
    if not ok:
        raise ValueError(message)


def relative(path, base):
    return quote(Path(os.path.relpath(path, base)).as_posix())


def numbered(folder):
    found = {}
    for path in folder.iterdir():
        if not path.is_file() or path.suffix.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
            continue
        if not path.stem.isascii() or not path.stem.isdigit():
            continue
        tick = int(path.stem)
        require(tick not in found, f"Duplicate tick {tick} in {folder}")
        found[tick] = path
    require(found, f"No numbered images in {folder}")
    return found


def view(folder, out, span):
    files = numbered(folder)
    if span is None:
        span = range(min(files), max(files) + 1)
    require(len(span) > 0, f"Empty interval in {folder}")
    require(len(span) <= len(files), f"Expected {len(span)} frames in {folder}, found {len(files)}")
    sample = files.get(span.start)
    require(sample, f"Missing tick {span.start} in {folder}")
    digits = len(sample.stem)
    for tick in span:
        frame = files.get(tick)
        require(frame and frame.name == f"{tick:0{digits}d}{sample.suffix}", f"Missing or inconsistent tick {tick} in {folder}")
        require(frame.stat().st_size, f"Empty frame {frame}")
    return span, {"path": relative(folder, out), "digits": digits, "ext": sample.suffix}


def validate_fields(values, tick, path):
    require(all(x.strip().lower().strip("+-") not in {"", "nan", "inf", "infinity"} for x in values),
            f"Missing or non-finite field at tick {tick} in {path}")


def samples(path, span, columns=None):
    rows = {}
    with path.open(newline="", encoding="utf-8-sig") as src:
        data = csv.reader(src)
        header = next(data, [])
        require(header, f"Empty trace {path}")
        if columns:
            require(header[0] == "tick" and len(set(header)) == len(header), f"Expected tick and unique joint columns in {path}")
            missing = [c for c in columns if c not in header]
            require(not missing, f"Missing joint columns {missing} in {path}")
            indices = [header.index(c) for c in columns]
        elif header[0] != "tick":
            data = chain([header], data)
        else:
            require(len(set(header)) == len(header) and all(k.strip() for k in header), f"Expected unique fields in {path}")
        for row in data:
            require(len(row) == len(header) and len(row) > 1, f"Bad row in {path}")
            tick = int(row[0])
            if tick not in span:
                continue
            require(tick not in rows, f"Duplicate tick {tick} in {path}")
            rows[tick] = tuple(float(row[i]) for i in indices) if columns else row[1:]
            if columns:
                require(all(map(math.isfinite, rows[tick])), f"Non-finite coordinates at tick {tick} in {path}")
            else:
                validate_fields(rows[tick], tick, path)
    for tick in span:
        require(tick in rows, f"Missing tick {tick} in {path}")
    return rows if columns else (header if header[0]=="tick" else None, rows)


def compare_motion(fields, reference, current, ticks, allow=()):
    if allow:
        require(fields and set(allow) < set(fields), "Expected changes must leave at least one invariant")

        def comparison(allowed):
            keys = [k for k in fields if (k in allow) == allowed]
            indices = [fields.index(k) for k in keys]

            def subset(rows):
                return {t: [rows[t][i] for i in indices] for t in ticks}

            return compare_motion(keys, subset(reference), subset(current), ticks)

        result = comparison(False)
        result["expected"] = comparison(True)
        return result

    first = next((t for t in ticks if current[t] != reference[t]), None)
    changed = sum(current[t] != reference[t] for t in ticks) if first is not None else 0
    result = {"motion": dict(changes=changed, first=first)}
    if first is not None:
        result["fields"] = [fields[i] if fields else f"column {i+2}"
                            for i, (a, b) in enumerate(zip(reference[first], current[first])) if a != b]
    return result


def peak(values, names, width):
    magnitude, name = max((math.hypot(*values[i*width:(i+1)*width]), name) for i, name in enumerate(names))
    return magnitude, name


def analyze(span, window, rows, base, names, width, limits, events):
    peaks = {}
    hits = []
    previous = None
    velocity = None
    for tick in span:
        pos = rows[tick]
        values = {}
        if previous is not None:
            step = [a-b for a, b in zip(pos, previous)]
            values["step"] = step
            if velocity is not None:
                values["accel"] = [a-b for a, b in zip(step, velocity)]
            velocity = step
        if rows is not base:
            values["delta"] = [a-b for a, b in zip(pos, base[tick])]
        previous = pos
        if tick not in window:
            continue
        for key, vector in values.items():
            size, joint = peak(vector, names, width)
            event = dict(tick=tick, frame=tick+1, kind=key, joint=joint, value=round(size, 7))
            if key not in peaks or event["value"] > peaks[key]["value"]:
                peaks[key] = event
            if key in limits and size > limits[key]:
                events.append(event)
                hits.append((size/limits[key], event))
    flags = []
    for _, event in sorted(hits, key=lambda item: -item[0]):
        if all(abs(other["tick"]-event["tick"]) > 3 for other in flags):
            flags.append(event)
        if len(flags) == 4:
            break
    return dict(peaks=peaks, alerts=len(hits), flags=flags)


CONTACT = re.compile(r"\b(plant|land(?:ing)?|ground|touch(?:down)?|contact|impact|catch|grip|release|cast|push|toe[- ]?off)\b", re.I)


def inspection(scene):
    centers = []
    focus = scene["focus"]
    marks = dict(scene["markers"])

    def add(tick, label, index=None):
        if len(centers) < 3 and all(p["tick"] != tick for p in centers):
            centers.append(dict(tick=tick, label=label, take=index))

    takes = scene["takes"]
    changed = [(t["motion"]["first"], i) for i, t in enumerate(takes) if t.get("motion", {}).get("changes")]
    if changed:
        tick, i = min(changed)
        add(tick, "Motion differs", i)
    flags = [(p["value"]/scene["limits"][p["kind"]], i, p)
             for i, t in enumerate(takes) for p in t.get("flags", [])]
    if flags:
        _, i, p = max(flags, key=lambda item: item[0])
        add(p["tick"], f"{p['joint']} {p['kind']}", i)
    add(focus, marks.get(focus, "Focus"))
    contacts = [t for t in marks if CONTACT.search(marks[t])]
    if contacts and focus not in contacts:
        near = min(contacts, key=lambda t: abs(t-focus))
        add(near, marks[near])
    if not flags:
        for metric in ("accel", "step"):
            peaks = [(t["peaks"][metric], i) for i, t in enumerate(takes) if metric in t.get("peaks", {})]
            if peaks:
                p, i = max(peaks, key=lambda pair: pair[0]["value"])
                add(p["tick"], f"{p['joint']} peak", i)
                break
    return centers


def selected_ticks(scene):
    start, end = scene["first"], scene["last"]
    ticks = {p["tick"]+d for p in scene["inspect"] for d in (-1, 0, 1) if start <= p["tick"]+d <= end}
    pool = {tick for tick, _ in scene["markers"]}
    if len(pool) < 4:
        pool.update(round(start+(end-start)*i/5) for i in range(6))
    while pool-ticks and len(ticks) < 7:
        ticks.add(max(sorted(pool-ticks), key=lambda t: min(abs(t-prev) for prev in ticks)))
    return sorted(ticks)


def shown_takes(scene):
    if len(scene["takes"]) <= 3:
        return list(range(len(scene["takes"])))
    focus = [p["take"] for p in scene["inspect"] if p["take"] is not None]
    return list(dict.fromkeys([scene["baseline"], scene["choice"], *focus]))[:3]


def sheet(scene, source, base, output):
    from PIL import Image, ImageDraw, ImageOps
    ticks = scene["sheet_ticks"]
    labels = {p["tick"]: p["label"] for p in scene["inspect"]}
    labels.update(scene["markers"])
    takes = [source["takes"][i] for i in shown_takes(scene)]
    width = min(390, 1640 // len(ticks))
    height = round(width * .62)
    row = height+32
    camera = scene["views"][0]
    page = Image.new("RGB", (width*len(ticks), row*len(takes)+36), "#111b1b")
    pen = ImageDraw.Draw(page)
    for col, tick in enumerate(ticks):
        pen.text((col*width+9, 8), f"{tick+1:04}  {labels.get(tick, '')[:max(6,(width-66)//8)]}", fill="#efe8d7", font_size=14)
    for i, take in enumerate(takes):
        top = i*row+36
        pen.text((9, top+4), f"{take['name']}   /   {camera}", fill="#ffc079", font_size=15)
        folder = base / take["views"][camera]
        files = numbered(folder)
        for col, tick in enumerate(ticks):
            with Image.open(files[tick]) as img:
                tile = ImageOps.contain(img.convert("RGB"), (width-3, height-3))
                page.paste(tile, (col*width+(width-tile.width)//2, top+27+(height-tile.height)//2))
    page.save(output, quality=91)


def scene_data(source, config, base, out, events):
    sid, takes = source["id"], source["takes"]
    require(re.fullmatch("[a-zA-Z0-9_-]+", sid), f"Use a short identifier for {sid!r}")
    names = [t["name"] for t in takes]
    require(names and all(isinstance(n, str) and n.strip() for n in names) and len(set(names)) == len(names), f"Expected distinct take names in {sid}")
    order = [names.index(source.get("baseline", names[0])), names.index(source.get("choice", names[-1]))]
    views = list(takes[0]["views"])
    require(views and all(v.strip() for v in views), f"No views in {sid}")
    fps = source.get("fps", config.get("fps", 60))
    require(math.isfinite(fps) and fps > 0, f"Invalid fps for {sid}")
    interval = source.get("range")
    if interval is not None:
        require(len(interval) == 2 and 0 <= interval[0] <= interval[1], f"Invalid range in {sid}")
    span = range(interval[0], interval[1]+1) if interval is not None else None
    entries = []
    for take in takes:
        require(set(take["views"]) == set(views), f"{sid} needs matching cameras for {take['name']}")
        cameras = {}
        for camera in views:
            folder = (base / take["views"][camera]).resolve()
            current_span, cameras[camera] = view(folder, out, span if interval is not None else None)
            if span is None:
                span = current_span
            require(current_span == span, f"Different frame ranges in {sid}. Trim explicitly to the same source ticks.")
        entries.append(dict(name=take["name"], views=cameras))
    marks = sorted((int(t), label) for t, label in source.get("markers", {}).items())
    require(all(isinstance(m, str) for _, m in marks), f"Use text marker labels in {sid}")
    contact = next((t for t, m in marks if CONTACT.search(m)), None)
    default = contact if contact is not None else (marks[0][0] if marks else span.start)
    focus = source.get("focus", default)
    require(focus in span and all(t in span for t, _ in marks), f"Marker or focus outside clip {sid}")
    result = dict(id=sid, title=source.get("title", sid), note=source.get("note", ""), fps=fps,
                  first=span.start, last=span.stop-1, markers=marks, focus=focus, views=views, takes=entries,
                  baseline=order[0], choice=order[1], slider=source.get("slider", ""), unit=source.get("unit", ""))
    if any("motion" in t for t in takes):
        require(all(t.get("motion") for t in takes),f"Expected matching motion CSVs for every take in {sid}")
        header, original = samples(base / takes[order[0]]["motion"], span)
        for i, take in enumerate(takes):
            fields, trace = (header, original) if i == order[0] else samples(base / take["motion"], span)
            require(fields == header and len(original[span.start]) == len(trace[span.start]),
                    f"Different gameplay fields for {take['name']} in {sid}")
            entries[i].update(compare_motion(header[1:] if header else None, original, trace, span, source.get("allow", ())))
    limits = source.get("limits", {})
    require(set(limits) <= {"step","accel","delta"} and all(math.isfinite(v) and v > 0 for v in limits.values()), f"Invalid limits for {sid}")
    if any("joints" in t for t in takes) or limits or "bones" in source:
        require(all(t.get("joints") for t in takes), f"Expected joint CSVs for every take in {sid}")
        lo, hi = source.get("measure", [span.start, span.stop-1])
        require(lo in span and hi in span and lo <= hi, f"Invalid measurement window for {sid}")
        window = range(lo, hi+1)
        bones = source["bones"]
        result.update(measure=[lo, hi], limits=limits, bones=bones)
        axes = source.get("axes", ["_x","_y","_z"])
        require(bones and len(set(bones)) == len(bones) and len(axes) in [2,3] and len(set(axes)) == len(axes), f"Invalid bones or axes in {sid}")
        columns = [name+suffix for name in bones for suffix in axes]
        original = samples(base / takes[order[0]]["joints"], span, columns)
        for i, take in enumerate(takes):
            rows = original if i == order[0] else samples(base / take["joints"], span, columns)
            hits = []
            entries[i].update(analyze(span, window, rows, original, bones, len(axes), limits, hits))
            events.extend(dict(scene=sid, take=take["name"], **e) for e in hits)
    result["inspect"] = inspection(result)
    result["sheet_ticks"] = selected_ticks(result)
    return result


def evidence(data, manifest, out, sheets):
    packet = [f"# {data['title']}", "", f"[Inputs]({relative(manifest, out)}) · [Measurements](summary.json) · [Threshold crossings](flags.csv)",
              "", "Frame 1 is source tick 0. Match playback to source ticks. Inspect flags in context.", ""]
    failures = []
    ranked = sorted(data["scenes"], key=priority, reverse=True)
    hot = [s for s in ranked if any(priority(s))]
    packet += ["## Inspect first", ""]
    for scene in (hot or ranked[:1])[:3]:
        point = scene["inspect"][0]
        packet.append(f"- [{scene['title']} · {point['label']} · F{point['tick']+1:04}](index.html{target(scene, point)})")
    packet.append("")
    for scene in data["scenes"]:
        sid = scene["id"]
        link = f"index.html#{urlencode({'scene': sid})}"
        packet += [f"## [{scene['title']}]({link})", ""]
        if scene["note"]:
            packet.append(scene["note"])
        if "measure" in scene:
            lo, hi = scene["measure"]
            packet.append(f"Measure ticks {lo}–{hi} on {', '.join(scene['bones'])}.")
            if not scene["limits"]:
                packet.append("Thresholds unset. Peaks only.")
        if sheets:
            packet.append(f"[Key poses]({sid}.jpg)")
        packet.append(" · ".join(f"[{p['label']} F{p['tick']+1:04}](index.html{target(scene, p)})"
                                 for p in scene["inspect"]))
        packet += ["", f"{scene['fps']} Hz · ticks {scene['first']}–{scene['last']} · {', '.join(scene['views'])}", ""]
        for i, take in enumerate(scene["takes"]):
            name = take["name"]
            take_link = f"{link}&{urlencode({'take':name})}"
            parts = [f"[{name}]({take_link})"]
            if len(scene["takes"]) == 1:
                parts.append("single take · no gameplay comparison")
            elif i == scene["baseline"]:
                parts.append("reference")
            if i == scene["choice"] and len(scene["takes"]) > 1:
                parts.append("selected")
            if "motion" in take and i != scene["baseline"]:
                check = take["motion"]
                if check["changes"]:
                    problem = f"motion differs at tick {check['first']} · {', '.join(take['fields'][:3])}"
                    failures.append(f"{sid} / {name} · {problem} ({check['changes']} changed rows)")
                    parts.append(f"[{problem}]({take_link}&tick={check['first']})")
                else:
                    parts.append("matching invariants" if "expected" in take else "matching motion")
                if take.get("expected", {}).get("fields"):
                    parts.append(f"allowed difference at tick {take['expected']['motion']['first']}")
            elif i != scene["baseline"]:
                parts.append("gameplay unverified")
            if "peaks" in take:
                for kind, point in take["peaks"].items():
                    tick = point["tick"]
                    parts.append(f"[{kind} {point['joint']} {point['value']:.4g}{scene['unit']} at {tick+1:04}]({take_link}&tick={tick})")
            packet += ["- " + " · ".join(parts)]
        packet.append("")
    return "\n".join(packet), failures


def priority(scene):
    takes = scene["takes"]
    changes = sum(item.get("motion", {}).get("changes", 0) for item in takes)
    severity = max((p["value"]/scene["limits"][p["kind"]] for t in takes for p in t.get("flags", [])), default=0)
    return (changes > 0, changes, severity)


def target(scene, point):
    params = {"scene": scene["id"], "tick": point["tick"]}
    if point.get("take") is not None:
        params["take"] = scene["takes"][point["take"]]["name"]
    if len(scene["takes"]) == 3 and not scene["slider"]:
        params["mode"] = "all"
    return "#" + urlencode(params)


def brief(scenes, name, out, sheets):
    if name:
        scene = next((s for s in scenes if s["id"] == name), None)
        require(scene is not None, f"Unknown scene {name}")
        point = {"tick": scene["focus"]}
    else:
        scene = max(scenes, key=priority)
        point = scene["inspect"][0]
    tick = point["tick"]
    print((out/"index.html").as_uri()+target(scene, point))
    if sheets:
        print(out/f"{scene['id']}.jpg")
    print(f"{scene['fps']} Hz · {', '.join(scene['views'])} · source tick {tick} = frame {tick+1:04}")
    if scene.get("note"):
        print(scene["note"])
    print("Inspect " + " · ".join(f"F{p['tick']+1:04} {p['label'][:30]}" for p in scene["inspect"]))
    for i in shown_takes(scene):
        item = scene["takes"][i]
        details = [item["name"]]
        if len(scene["takes"]) == 1:
            details.append("single take · no gameplay comparison")
        elif i == scene["baseline"]:
            details.append("reference")
        elif "motion" in item and i != scene["baseline"]:
            check = item["motion"]
            label = "invariant" if "expected" in item else "gameplay"
            details.append(f"{check['changes']} {label} rows differ")
            if item.get("expected", {}).get("fields"):
                details.append(f"allowed difference at tick {item['expected']['motion']['first']}")
            if check["changes"]:
                details.append(f"tick {check['first']} · {', '.join(item['fields'][:3])}")
        elif i != scene["baseline"]:
            details.append("gameplay unverified")
        for key, e in item.get("peaks", {}).items():
            details.append(f"{key} {e['joint']} {e['value']:.4g}{scene['unit']} F{e['frame']:04}")
        print(" · ".join(details))


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def fingerprint(source, fps, base, out, hashes):
    def stamp(path):
        if path not in hashes:
            hashes[path] = digest(path)
        return str(path), hashes[path]

    inputs = [str(base), str(out), stamp(Path(__file__).resolve()), source, fps]
    span = source.get("range")
    for take in source["takes"]:
        for key in ("motion", "joints"):
            if key in take:
                inputs.append(stamp(base/take[key]))
        for folder in take["views"].values():
            files = numbered((base/folder).resolve())
            for tick in sorted(files):
                if span is None or span[0] <= tick <= span[1]:
                    inputs.append(stamp(files[tick]))
    return sha256(json.dumps(inputs, allow_nan=False).encode()).hexdigest()


def prior_results(out, previous):
    scenes, flags = {}, {}
    for name in ("summary.json", "flags.csv"):
        path = out/name
        if not path.is_file() or previous.get(name) != digest(path):
            return {}, {}
    with (out/"flags.csv").open(newline="", encoding="utf8") as src:
        for row in csv.DictReader(src):
            flags.setdefault(row["scene"], []).append(row)
    for scene in json.loads((out/"summary.json").read_text(encoding="utf8"))["scenes"]:
        scenes[scene["id"]] = scene
    return scenes, flags


def build(args):
    from tempfile import TemporaryDirectory
    manifest = args.manifest.resolve()
    if manifest.is_dir():
        require(args.brief is not None and not args.out, "To query a saved review use REVIEW_DIR --brief [SCENE]")
        data = json.loads((manifest/"summary.json").read_text(encoding="utf8"))
        require(data["scenes"] and "inspect" in data["scenes"][0], "Rebuild this older review from its manifest first")
        failures = [t for s in data["scenes"] for t in s["takes"] if t.get("motion", {}).get("changes")]
        brief(data["scenes"], args.brief, manifest, args.sheets and data.get("sheets", False))
        if failures:
            sys.exit(f"Saved review has gameplay differences in {len(failures)} takes")
        return
    base = manifest.parent
    config = json.loads(manifest.read_text(encoding="utf8"))
    out = (args.out or base/"review").resolve()
    marker = out/".animation-review"
    require(base != out, "Keep the manifest outside the generated directory")
    out.mkdir(parents=True, exist_ok=True)
    require(not any(out.iterdir()) or marker.is_file(), f"Choose an empty folder or a previous review for {out}")
    previous = json.loads(marker.read_text() or "{}") if marker.is_file() else {}
    require(isinstance(previous, dict), f"Invalid review marker in {out}")
    old, old_flags = prior_results(out, previous)
    events, scenes, reused = [], [], set()
    fingerprints, hashes = {}, {}
    for item in config["scenes"]:
        sid = item["id"]
        signature = fingerprint(item, config.get("fps", 60), base, out, hashes)
        fingerprints[sid] = signature
        if sid in old and previous.get("inputs", {}).get(sid) == signature:
            scenes.append(old[sid])
            events.extend(old_flags.get(sid, []))
            reused.add(sid)
        else:
            scenes.append(scene_data(item, config, base, out, events))
    require(scenes and len({s["id"].lower() for s in scenes}) == len(scenes), "Provide distinct scene IDs")
    if args.brief:
        require(args.brief in fingerprints, f"Unknown scene {args.brief}")
    data = {"title":config["title"], "scenes":scenes, "sheets":args.sheets}
    packet, failures = evidence(data, manifest, out, args.sheets)
    template = (Path(__file__).resolve().parents[1]/"assets/review.html").read_text(encoding="utf8")
    encoded = json.dumps(data, separators=(",", ":"), allow_nan=False).replace("<", "\\u003c")
    generated = {"inputs": fingerprints}
    with TemporaryDirectory(dir=out) as scratch:
        stage = Path(scratch)
        (stage/"index.html").write_text(template.replace("__DATA__", encoded), encoding="utf8")
        (stage/"summary.json").write_text(json.dumps(data, indent=2, allow_nan=False)+"\n", encoding="utf8")
        (stage/"packet.md").write_text(packet, encoding="utf8")
        with (stage/"flags.csv").open("w", newline="", encoding="utf8") as stream:
            table = csv.DictWriter(stream, ["scene","take","tick","frame","kind","joint","value"])
            table.writeheader()
            table.writerows(events)
        if args.sheets:
            for source, scene in zip(config["scenes"], scenes):
                name = scene["id"]+".jpg"
                if scene["id"] in reused and (out/name).is_file() and previous.get(name) == digest(out/name):
                    generated[name] = previous[name]
                else:
                    sheet(scene, source, base, stage/name)
        for path in stage.iterdir():
            generated[path.name] = digest(path)
        for name in previous.keys()-generated.keys():
            if re.fullmatch(r"[a-zA-Z0-9_-]+[.]jpg", name):
                old_sheet = out/name
                if old_sheet.is_file() and not old_sheet.is_symlink() and digest(old_sheet) == previous[name]:
                    old_sheet.unlink()
        (stage/marker.name).write_text(json.dumps(generated, sort_keys=True))
        for path in sorted(stage.iterdir(), key=lambda p: p.name == marker.name):
            dest = out/path.name
            if not dest.is_file() or digest(path) != digest(dest):
                path.replace(dest)
    measured = sum("measure" in scene for scene in scenes)
    tested = sum(bool(scene.get("limits")) for scene in scenes)
    paired = sum("motion" in t and i != s["baseline"] for s in scenes for i,t in enumerate(s["takes"]))
    scan = f"{len(events)} crossings in {tested} scenes with limits" if tested else "thresholds unset"
    if not measured:
        scan = "no joint traces"
    print(f"{len(scenes)} scenes · {len(reused)} reused · {paired} gameplay comparisons · {len(failures)} mismatches · {scan}")
    print(out/"packet.md")
    if args.brief is not None:
        brief(scenes, args.brief, out, args.sheets)
    else:
        print((out/"index.html").as_uri())
    if failures:
        sys.exit(f"Gameplay mismatch in {len(failures)} takes. First: {failures[0]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build a synchronized offline character review from local captures.")
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--brief", nargs="?", const="", metavar="SCENE", help="Show one comparison, prioritizing mismatches and flags")
    parser.add_argument("--no-sheets", dest="sheets", action="store_false", help="Skip Pillow contact sheets")
    try:
        build(parser.parse_args())
    except ImportError as error:
        sys.exit(f"{error}. Use Python with Pillow 10.1+ or pass --no-sheets.")
    except (OSError, KeyError, TypeError, ValueError, OverflowError, IndexError, csv.Error) as error:
        sys.exit(f"Review input error: {error}")
