import argparse
from fnmatch import fnmatchcase
import os
from pathlib import Path
import stat

BUILD = Path(__file__).resolve().parents[1] / "build"

OUTPUTS = {
    ".": ("*.log", "Notices.txt"),
    "checks": ("*.log", "results.tsv"),
    "motion": ("run.csv", "take.csv", "take.avi", "rally.avi", "violet.avi"),
    "gauntlet": ("bout.avi", "canyon.avi", "frames.csv", "basin[0-9].png"),
    "gauntlet/screens": (),
    "traversal": (),
    "explorer": (),
    "review": (),
    "gauntlet/match": ("frame-*.png",),
    "gauntlet/recovery": ("frame-*.png",),
    "gauntlet/kite": ("kite-*.png",),
    "gauntlet/relics": ("*-*.png",),
    "gauntlet/cost": ("*.png",),
    "gauntlet/scenery": ("*.png",),
    "forest": ("*.png",),
    "forest/arena": ("*.png",),
    "forest/specimens": ("*.png",),
    "forest/nursery": ("plants-*.png",),
    "line-review": ("*.png",),
    "review/arena": ("*.png",),
    "review/play": ("frame-*.png",),
    "review/runner": ("*.png",),
    **{f"explorer/{name}": ("*.png",) for name in
       ("engine", "ranger", "panda", "hunter", "scout", "iris")},
}


def patterns(folder):
    if folder.parent == Path("gauntlet/screens"):
        width, _, height = folder.name.partition("x")
        if width.isdecimal() and height.isdecimal():
            return ("*.png",)
    if folder.parent == Path("traversal"):
        return ("[0-9][0-9][0-9][0-9].jpg",)
    return OUTPUTS.get(str(folder))


def walk_error(error):
    raise error


def clean(preview):
    if BUILD.is_symlink() or (BUILD.exists() and not BUILD.is_dir()):
        raise SystemExit("Refusing to clean a linked or non-directory build path.")
    count = size = 0
    if BUILD.exists():
        for root, dirs, files, fd in os.fwalk(BUILD, follow_symlinks=False, onerror=walk_error):
            folder = Path(root).relative_to(BUILD)
            dirs[:] = sorted(d for d in dirs if patterns(folder / d) is not None)
            allowed = patterns(folder)
            for name in sorted(files):
                if not any(fnmatchcase(name, pattern) for pattern in allowed):
                    continue
                info = os.stat(name, dir_fd=fd, follow_symlinks=False)
                if not stat.S_ISREG(info.st_mode):
                    continue
                if preview:
                    print(Path("build") / folder / name)
                else:
                    os.unlink(name, dir_fd=fd)
                count += 1
                size += info.st_size
    print(f"{'Would remove' if preview else 'Removed'} {count} files ({size / 1048576:.2f} MiB)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description='Remove reproducible local output. Never accept a caller-supplied deletion root.')
    parser.add_argument("--preview", action="store_true")
    clean(parser.parse_args().preview)
