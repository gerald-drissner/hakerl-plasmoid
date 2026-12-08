#!/bin/bash
# Builds translations and the .plasmoid file for the KDE Store / GitHub release.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/gen_cfg_props.py --check >/dev/null || { python3 tools/gen_cfg_props.py --check; exit 1; }
python3 tools/build_po.py
VERSION="$(python3 -c 'import json;print(json.load(open("package/metadata.json"))["KPlugin"]["Version"])')"
grep -q "^VERSION = \"$VERSION\"" package/contents/code/caldav_tasks.py || { echo "Version mismatch with caldav_tasks.py"; exit 1; }
grep -q "version: \"$VERSION\"" package/contents/ui/Texts.qml || { echo "Version mismatch with Texts.qml"; exit 1; }
mkdir -p dist
rm -f dist/*.plasmoid
(cd package && find . -name '__pycache__' -prune -o -type f -print | sort | zip -q -X "../dist/hakerl-$VERSION.plasmoid" -@)
echo "dist/hakerl-$VERSION.plasmoid"
