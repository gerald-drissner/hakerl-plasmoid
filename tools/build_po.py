#!/usr/bin/env python3
"""Builds po/template.pot and po/de.po from the QML sources, compiles de.mo into the package.
Fails if a string has no German translation."""
import json, subprocess, sys, pathlib, datetime
import polib
HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
from de import DE
DOMAIN = "plasma_applet_media.drissner.caldavtasks"
entries = json.loads(subprocess.check_output([sys.executable, str(HERE / "extract.py")]))
meta = {"Project-Id-Version": "caldav-tasks 1.0.0", "MIME-Version": "1.0",
        "Content-Type": "text/plain; charset=UTF-8", "Content-Transfer-Encoding": "8bit"}
pot = polib.POFile(); pot.metadata = dict(meta)
po = polib.POFile(); po.metadata = dict(meta, Language="de", **{"Plural-Forms": "nplurals=2; plural=(n != 1);"})
missing = []
def unesc(s): return json.loads('"' + s + '"')
for e in entries:
    ctx, mid, plural = e["ctx"] or None, unesc(e["id"]), (unesc(e["plural"]) if e["plural"] else None)
    occ = [(r.rsplit(":", 1)[0], r.rsplit(":", 1)[1]) for r in e["refs"]]
    pot.append(polib.POEntry(msgctxt=ctx, msgid=mid, msgid_plural=plural, msgstr="" if not plural else None,
                             msgstr_plural={0: "", 1: ""} if plural else {}, occurrences=occ))
    key = (mid, plural) if plural else ((ctx + "\x04" + mid) if ctx else mid)
    tr = DE.get(key)
    if tr is None:
        missing.append(key); continue
    if plural:
        po.append(polib.POEntry(msgctxt=ctx, msgid=mid, msgid_plural=plural, msgstr_plural={0: tr[0], 1: tr[1]}, occurrences=occ))
    else:
        po.append(polib.POEntry(msgctxt=ctx, msgid=mid, msgstr=tr, occurrences=occ))
unused = set(DE) - {((unesc(e["id"]), unesc(e["plural"])) if e["plural"] else (((e["ctx"] + "\x04") if e["ctx"] else "") + unesc(e["id"]))) for e in entries}
if missing:
    print("MISSING:", missing); sys.exit(1)
(ROOT / "po").mkdir(exist_ok=True)
pot.save(str(ROOT / "po" / "template.pot")); po.save(str(ROOT / "po" / "de.po"))
out = ROOT / "package" / "contents" / "locale" / "de" / "LC_MESSAGES"; out.mkdir(parents=True, exist_ok=True)
po.save_as_mofile(str(out / f"{DOMAIN}.mo"))
print(f"{len(entries)} strings, de complete; unused translations: {sorted(map(str, unused))}")
