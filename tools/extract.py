#!/usr/bin/env python3
"""Extracts i18n strings from the QML sources into po/template.pot (JSON dump for checks)."""
import json, re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent / "package"
STR = r'"((?:[^"\\]|\\.)*)"'
pat = re.compile(r'\bi18n(c|p|cp)?\(\s*' + STR + r'(?:\s*,\s*' + STR + r')?(?:\s*,\s*' + STR + r')?')
entries = {}
for f in sorted(ROOT.rglob("*.qml")):
    text = f.read_text(encoding="utf-8")
    for m in pat.finditer(text):
        kind, a, b, c = m.group(1) or "", m.group(2), m.group(3), m.group(4)
        line = text.count("\n", 0, m.start()) + 1
        if kind == "":
            key = ("", a, None)
        elif kind == "c":
            key = (a, b, None)
        elif kind == "p":
            key = ("", a, b)
        else:
            key = (a, b, c)
        entries.setdefault(key, []).append(f"{f.relative_to(ROOT)}:{line}")
json.dump([{"ctx": k[0], "id": k[1], "plural": k[2], "refs": v} for k, v in entries.items()],
          sys.stdout, ensure_ascii=False, indent=1)
