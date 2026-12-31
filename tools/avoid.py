from pathlib import Path
import re
import subprocess


def rules(glossary):
    for block in re.split(r"^\*\*(?=.+?\*\*:$)", glossary, flags=re.M)[1:]:
        preferred = block.split("**:", 1)[0]
        for line in re.findall(r"^_Avoid_:\s*(.+)$", block, re.M):
            for item in line.split(","):
                term = item.partition("(")[0].strip().lower()
                plural = "es" if term.endswith(("ch", "sh", "s", "x")) else "s"
                pattern = re.escape(term).replace(r"\ ", r"\s+")
                yield term, preferred, re.compile(rf"\b{pattern}(?:{plural})?\b", re.I)


def applies(term, before, after):
    if term == "shield":
        return not before.endswith("spawn ")
    if term == "match":
        return not (re.match(r"(the|a|an|each|these|those|your|code)\b", after)
                    or re.search(r"\b(inputs|criteria|settings|values|versions) $", before))
    if term == "grip":
        return bool(re.search(r"\b(grapple|target|next|candidate|current|forward|high) $", before)
                    or re.match(r"(?:for (?:a |the )?grapple|to cast)\b", after))
    if term in ("point", "fall"):
        scoring = r"\b(?:score[sd]?|earn(?:ed|s)?|award(?:ed|s)?|count(?:s|ed)?|gain(?:ed|s)?) (?:a |one |\d+ )?$"
        return re.search(scoring, before) or re.match(r"(?:per (?:death|ko)|count|total|limit|to win)\b", after)
    return True


def violations(source, checks):
    fence = None
    for number, line in enumerate(source.splitlines(), 1):
        marker = re.match(r"^\s*(`{3,}|~{3,})", line)
        if fence:
            if line.strip().rstrip(fence[0]) == "" and len(line.strip()) >= len(fence):
                fence = None
            continue
        if marker:
            fence = marker[1]
            continue
        if line.startswith("_Avoid_:"):
            continue
        prose = re.sub(r"(`+).*?\1|[\w./-]+\.(?:py|gd|gdshader|md|mp4|png|jpg)\b|\]\([^)]*\)|<[^>]+>|https?://\S+", " CODE ", line).replace("*", "")
        for term, preferred, pattern in checks:
            for hit in pattern.finditer(prose):
                before = prose[:hit.start()].lower()
                after = prose[hit.end():].lower().lstrip()
                if applies(term, before, after):
                    yield number, hit[0], preferred


def main():
    checks = list(rules(Path("GLOSSARY.md").read_text()))
    files = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard", "-z", "*.md"])
    failed = False
    for name in files.decode().split("\0"):
        path = Path(name)
        if path.is_file() and not path.is_symlink():
            for line, term, preferred in violations(path.read_text(), checks):
                print(f"{path}:{line}: avoid '{term}', use '{preferred}'")
                failed = True
    return failed


if __name__ == "__main__":
    raise SystemExit(main())
