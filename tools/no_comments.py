import ast
import io
from pathlib import Path
import re
import subprocess
import tokenize


def python_comments(source):
    for token in tokenize.generate_tokens(io.StringIO(source).readline):
        if token.type == tokenize.COMMENT:
            if token.start == (1, 0) and token.string.startswith("#!"):
                continue
            yield token.start[0]
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Expr) and isinstance(node.value, ast.Constant):
            if isinstance(node.value.value, str):
                yield node.lineno


QUOTES = r""" "(?:\\.|[^"\\\n])*" | '(?:\\.|[^'\\\n])*' """
TRIPLES = r'"""(?:\\.|[^\\])*?"""' + "|" + r"'''(?:\\.|[^\\])*?'''"
HASH = r"\#[^\n]*"
SHADER = r"//[^\n]*|/\*"
RULES = {
    ".gd": (TRIPLES + "|" + QUOTES, HASH),
    ".gdshader": (QUOTES, SHADER),
    ".gdshaderinc": (QUOTES, SHADER),
    ".glsl": (QUOTES, SHADER),
    ".html": (QUOTES + r"|`(?:\\.|[^`\\])*`", SHADER + "|<!--"),
    ".js": (QUOTES + r"|`(?:\\.|[^`\\])*`", SHADER),
    ".css": (QUOTES, r"/\*"),
    ".sh": (QUOTES, r"(?<![^\s;|&()])\#[^\n]*"),
    ".command": (QUOTES, r"(?<![^\s;|&()])\#[^\n]*"),
    "Makefile": (QUOTES, r"(?<![\\$])\#[^\n]*"),
    ".godot": (QUOTES, ";"),
    ".cfg": (QUOTES, ";"),
    ".tscn": (QUOTES, ";"),
}


def comments(path, source):
    if path.suffix == ".py":
        yield from python_comments(source)
        return
    quotes, marker = RULES[path.suffix or path.name]
    for match in re.finditer(f"{quotes}|(?P<comment>{marker})", source, re.X | re.S):
        if match["comment"] is None:
            continue
        if path.suffix in (".sh", ".command") and match.start() == 0 and source.startswith("#!"):
            continue
        yield source.count("\n", 0, match.start()) + 1


def main():
    files = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard", "-z"])
    failed = False
    for name in files.decode().split("\0"):
        path = Path(name)
        if (path.suffix or path.name) not in RULES and path.suffix != ".py":
            continue
        if path.is_file() and not path.is_symlink():
            for line in comments(path, path.read_text()):
                print(f"{path}:{line}: code comments are banned")
                failed = True
    return failed


if __name__ == "__main__":
    raise SystemExit(main())
