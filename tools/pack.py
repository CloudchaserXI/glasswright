"""Makes the downloads: the addon with its Touch buttons, the same without them, the helper with the Companion inside it, and the Edge Panel for iCUE.
Usage: pack.py VERSION HELPER.EXE OUTDIR    It stops if any file still carries another version number."""
import hashlib, os, re, sys, zipfile

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
version, exe, out = sys.argv[1:4]
STAMPS = {"addon/Glasswright/Glasswright.toc": r"## Version: (\S+)", "addon/Glasswright_Polestar/Glasswright_Polestar.toc": r"## Version: (\S+)",
          "touch/Glasswright_Touch/Glasswright_Touch.toc": r"## Version: (\S+)", "touch/Glasswright_Touch/Touch.lua": r'VERSION = "([^"]+)"',
          "addon/Glasswright/Core.lua": r'LL\.VERSION = "([^"]+)"', "panel/manifest.json": r'"version": "([^"]+)"',
          "panel/scripts/main.js": r'VERSION = "([^"]+)"', "helper/Strip.cs": r'Version = "([^"]+)"', "helper/Program.cs": r'AssemblyVersion\("([^"]+)\.0"\)'}


def files(folder, skip=()):
    for at, dirs, names in os.walk(os.path.join(root, folder)):
        dirs[:] = sorted(d for d in dirs if d not in skip and d != "__pycache__")
        for name in sorted(names):
            full = os.path.join(at, name)
            if name not in skip:
                yield full, os.path.relpath(full, os.path.join(root, folder)).replace(os.sep, "/")


def pack(name, entries, folders=False):
    seen = set()
    with zipfile.ZipFile(os.path.join(out, name), "w", zipfile.ZIP_DEFLATED) as z:
        for full, inside in entries:
            parent = os.path.dirname(inside)
            if folders and parent and parent not in seen:          # iCUE wants an entry for each folder
                seen.add(parent)
                z.writestr(zipfile.ZipInfo(parent + "/"), "")
            z.write(full, inside)


for path, pattern in STAMPS.items():
    found = re.search(pattern, open(os.path.join(root, path), encoding="utf-8").read())
    if not found or found.group(1) != version:
        sys.exit("%s says %s, not %s" % (path, found and found.group(1), version))

os.makedirs(out, exist_ok=True)
pack("glasswright-addon-%s.zip" % version, list(files("addon")) + list(files("touch")))
pack("glasswright-addon-display-only-%s.zip" % version, files("addon"))
pack("glasswright-helper-%s.zip" % version,
     [(exe, "Glasswright helper.exe"), (os.path.join(root, "tools", "Read me first.txt"), "Read me first.txt"), (os.path.join(root, "LICENSE"), "LICENSE.txt")]
     + [(full, "panel/" + inside) for full, inside in files("panel", ("manifest.json", "translation.json"))])
FIRST = ("index.html", "manifest.json", "translation.json")
panel = list(files("panel", ("tall",)))                            # the tall pictures are only for the Companion
pack("glasswright-edge-panel-%s.icuewidget" % version, sorted(panel, key=lambda f: (FIRST.index(f[1]) if f[1] in FIRST else 9, f[1])), folders=True)

lines = []
for full in [exe] + sorted(os.path.join(out, n) for n in os.listdir(out) if n.endswith((".zip", ".icuewidget"))):
    lines.append("%s  %s" % (hashlib.sha256(open(full, "rb").read()).hexdigest(), os.path.basename(full)))
with open(os.path.join(out, "checksums.txt"), "w", newline="\n") as f:
    f.write("\n**SHA-256**\n\n```\n" + "\n".join(lines) + "\n```\n")
