"""Puts the last few versions' notes from CHANGELOG.md into the panel, which shows them once after an update and keeps them under Session.
Usage: news.py          Writes them into panel/scripts/main.js. pack.py stops if they no longer match."""
import json, os, re

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAIN = os.path.join(root, "panel", "scripts", "main.js")
KEEP = 4
LINE = re.compile(r"^  var NEWS = .*$", re.M)


def line():
    log = open(os.path.join(root, "CHANGELOG.md"), encoding="utf-8").read()
    notes = []
    for version, when, body in re.findall(r"^## (\d+\.\d+\.\d+) \(([^)]*)\)\n(.*?)(?=^## |\Z)", log, re.M | re.S)[:KEEP]:
        items = [re.sub(r"\*\*|`|(?<!\w)\*|\*(?!\w)", "", t).strip() for t in re.findall(r"^- (.*)$", body, re.M)]
        notes.append([version, when if re.match(r"\d", when) else "", items])
    return "  var NEWS = " + json.dumps(notes, separators=(",", ":")) + ";       // from CHANGELOG.md, by tools/news.py"


def matches():
    found = LINE.search(open(MAIN, encoding="utf-8").read())
    return bool(found) and found.group(0) == line()


if __name__ == "__main__":
    text = open(MAIN, encoding="utf-8").read()
    if not LINE.search(text):
        raise SystemExit("main.js has no line for the notes")
    with open(MAIN, "w", encoding="utf-8", newline="\n") as f:
        f.write(LINE.sub(lambda m: line(), text, count=1))
