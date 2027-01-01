"""Sends one add-on file to its CurseForge page. It does nothing until there is a key, and never sends a version that is already there.
Usage: curseforge.py PROJECT NAME VERSION ADDON.ZIP CHANGELOG.md [--look]
The key comes from CF_API_KEY and is only ever sent to CurseForge. --look says what would be sent, and sends nothing.
How CurseForge takes files: https://support.curseforge.com/en/support/solutions/articles/9000197321"""
import json, os, re, sys, urllib.error, urllib.request, uuid, zipfile

SITE, LISTED = os.environ.get("CF_SITE", "https://wow.curseforge.com"), os.environ.get("CF_LISTED", "https://www.curseforge.com")
FOREVER = 88568                                            # CurseForge's number for the game: World of Warcraft: Forever


def ask(url, key=None, data=None, kind=None):
    headers = {"User-Agent": "addon-release", "Accept": "application/json"}
    if key: headers["X-Api-Token"] = key
    if kind: headers["Content-Type"] = kind
    with urllib.request.urlopen(urllib.request.Request(url, data, headers), timeout=60) as r:
        return json.load(r)


def notes(path, version):
    text = open(path, encoding="utf-8").read()
    m = re.search(r"(?ms)^## v?%s\b[^\n]*\n(.*?)(?=^## |\Z)" % re.escape(version), text)
    if not m or not m.group(1).strip(): sys.exit("%s says nothing about %s" % (path, version))
    return m.group(1).strip()


def patches(file, version):
    """The game versions the add-on says it is for: 16001 is 1.60.1. Every add-on in the file must carry this version."""
    found = []
    with zipfile.ZipFile(file) as z:
        for toc in [n for n in z.namelist() if re.fullmatch(r"[^/]+/[^/]+\.toc", n)]:
            text = z.read(toc).decode("utf-8-sig")
            said = re.search(r"(?m)^## Version:\s*(\S+)", text)
            if not said or said.group(1) != version: sys.exit("%s says %s, not %s" % (toc, said and said.group(1), version))
            for n in re.findall(r"\d+", re.search(r"(?m)^## Interface:(.*)$", text).group(1)):
                name = "%d.%d.%d" % (int(n) // 10000, int(n) // 100 % 100, int(n) % 100)
                if name not in found: found.append(name)
    return found or sys.exit("no add-on in " + file)


def main(project, name, version, file, changes, look=False):
    label, wanted, changed = "%s %s" % (name, version), patches(file, version), notes(changes, version)
    print("%s, for %s: %s, %d bytes, %d lines of changes" % (label, " and ".join(wanted), os.path.basename(file), os.path.getsize(file), len(changed.splitlines())))
    key = os.environ.get("CF_API_KEY", "").strip()
    if look or not key: return print("Nothing was sent: " + ("only looking." if look else "there is no CurseForge key, so this is switched off."))
    try:
        there = ask("%s/api/v1/mods/%s/files?pageSize=50" % (LISTED, project))["data"]
    except (OSError, ValueError, KeyError) as e:
        sys.exit("Nothing was sent: could not read what is on CurseForge already (%s)" % e)
    if any(f.get("displayName") == label or f.get("fileName") == os.path.basename(file) for f in there): return print("Nothing was sent: it is there already.")
    try:
        known = {v["name"]: v["id"] for v in ask(SITE + "/api/game/versions", key) if v.get("gameVersionTypeID") == FOREVER}
        ids = [known[w] for w in wanted if w in known]
        for w in wanted:
            if w not in known: print("CurseForge does not know %s yet" % w)
        if not ids: sys.exit("Nothing was sent: CurseForge knows none of these versions of the game.")
        about = {"displayName": label, "gameVersions": ids, "releaseType": "release", "changelog": changed, "changelogType": "markdown"}
        edge = uuid.uuid4().hex
        body = ("--%s\r\nContent-Disposition: form-data; name=\"metadata\"\r\nContent-Type: application/json\r\n\r\n%s\r\n" % (edge, json.dumps(about))
                + "--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"%s\"\r\nContent-Type: application/zip\r\n\r\n" % (edge, os.path.basename(file))).encode() \
            + open(file, "rb").read() + ("\r\n--%s--\r\n" % edge).encode()
        done = ask("%s/api/projects/%s/upload-file" % (SITE, project), key, body, "multipart/form-data; boundary=" + edge)
    except urllib.error.HTTPError as e:
        sys.exit("CurseForge said no (%d): %s" % (e.code, e.read(600).decode("utf-8", "replace").replace(key, "(key)")))
    except OSError as e:                                   # it may have arrived all the same, so it is not sent twice
        sys.exit("No answer from CurseForge (%s). Look at the project's files there before trying again." % e)
    print("Sent. CurseForge's number for it: %s. It shows once they have checked it." % done.get("id"))


if __name__ == "__main__":
    rest = [a for a in sys.argv[1:] if a != "--look"]
    if len(rest) != 5: sys.exit(__doc__)
    main(*rest, look="--look" in sys.argv)
