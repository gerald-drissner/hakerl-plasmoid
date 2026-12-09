#!/usr/bin/env python3
"""Builds po/template.pot and po/<lang>.po from the QML sources and compiles the
.mo files into the package. Fails if a string has no translation in a language.

Each language lives in tools/<lang>.py as a dict named like the language in
capitals (DE, ES, FR, TR): msgid -> msgstr, (msgid, plural) -> [singular, plural],
context strings as "context\\x04msgid"."""
import importlib, json, subprocess, sys, pathlib
import polib

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
DOMAIN = "plasma_applet_media.drissner.caldavtasks"
LANGS = {
    "de": "nplurals=2; plural=(n != 1);",
    "es": "nplurals=2; plural=(n != 1);",
    "fr": "nplurals=2; plural=(n > 1);",
    "tr": "nplurals=2; plural=(n > 1);",
}

entries = json.loads(subprocess.check_output([sys.executable, str(HERE / "extract.py")]))
meta = {"Project-Id-Version": "hakerl", "MIME-Version": "1.0",
        "Content-Type": "text/plain; charset=UTF-8", "Content-Transfer-Encoding": "8bit"}


def unesc(s):
    return json.loads('"' + s + '"')


def key_of(e):
    mid = unesc(e["id"])
    if e["plural"]:
        return (mid, unesc(e["plural"]))
    return ((e["ctx"] + "\x04") if e["ctx"] else "") + mid


pot = polib.POFile()
pot.metadata = dict(meta)
for e in entries:
    occ = [(r.rsplit(":", 1)[0], r.rsplit(":", 1)[1]) for r in e["refs"]]
    plural = unesc(e["plural"]) if e["plural"] else None
    pot.append(polib.POEntry(msgctxt=e["ctx"] or None, msgid=unesc(e["id"]), msgid_plural=plural,
                             msgstr="" if not plural else None,
                             msgstr_plural={0: "", 1: ""} if plural else {}, occurrences=occ))
(ROOT / "po").mkdir(exist_ok=True)
pot.save(str(ROOT / "po" / "template.pot"))

failed = False
wanted = {key_of(e) for e in entries}
for lang, plural_forms in LANGS.items():
    table = getattr(importlib.import_module(lang), lang.upper())
    po = polib.POFile()
    po.metadata = dict(meta, Language=lang, **{"Plural-Forms": plural_forms})
    missing = []
    for e in entries:
        occ = [(r.rsplit(":", 1)[0], r.rsplit(":", 1)[1]) for r in e["refs"]]
        key = key_of(e)
        tr = table.get(key)
        if tr is None:
            missing.append(key)
            continue
        if e["plural"]:
            po.append(polib.POEntry(msgctxt=e["ctx"] or None, msgid=unesc(e["id"]), msgid_plural=unesc(e["plural"]),
                                    msgstr_plural={0: tr[0], 1: tr[1]}, occurrences=occ))
        else:
            po.append(polib.POEntry(msgctxt=e["ctx"] or None, msgid=unesc(e["id"]), msgstr=tr, occurrences=occ))
    unused = sorted(map(str, set(table) - wanted))
    if missing:
        print(f"{lang}: MISSING {len(missing)}:", missing)
        failed = True
        continue
    po.save(str(ROOT / "po" / f"{lang}.po"))
    out = ROOT / "package" / "contents" / "locale" / lang / "LC_MESSAGES"
    out.mkdir(parents=True, exist_ok=True)
    po.save_as_mofile(str(out / f"{DOMAIN}.mo"))
    print(f"{lang}: {len(entries)} strings complete; unused: {unused}")
sys.exit(1 if failed else 0)
