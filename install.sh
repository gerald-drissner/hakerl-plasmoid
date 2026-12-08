#!/bin/bash
# Installs or updates the "Hakerl" Plasma widget (CalDAV tasks) for the current user.
#   bash install.sh            install or update
#   bash install.sh remove     uninstall
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ID="media.drissner.caldavtasks"

fail() { echo "ERROR: $*" >&2; exit 1; }

command -v kpackagetool6 >/dev/null || fail "kpackagetool6 not found. Plasma 6 is required."
command -v python3 >/dev/null || fail "python3 not found. Install it first (sudo apt install python3)."

if [ "${1:-}" = "remove" ]; then
  kpackagetool6 -t Plasma/Applet -r "$ID"
  echo "Removed. Remove the widget from the panel or desktop as well."
  exit 0
fi

[ -f "$HERE/package/metadata.json" ] || fail "package/ is missing next to this script."

if kpackagetool6 -t Plasma/Applet -l 2>/dev/null | tr -d " \t" | grep -Fxq "$ID"; then
  kpackagetool6 -t Plasma/Applet -u "$HERE/package"
  echo "Updated."
  UPDATED=1
else
  kpackagetool6 -t Plasma/Applet -i "$HERE/package"
  echo "Installed."
  UPDATED=0
fi

missing=()
command -v kdialog >/dev/null || missing+=("kdialog")
python3 -c "import dbus" 2>/dev/null || command -v busctl >/dev/null || missing+=("python3-dbus")
if [ ${#missing[@]} -gt 0 ]; then
  echo "Recommended packages are missing: ${missing[*]}"
  echo "  sudo apt install ${missing[*]}"
fi

if [ "$UPDATED" = 1 ]; then
  echo "Plasma keeps the old version in memory until it restarts:"
  echo "  systemctl --user restart plasma-plasmashell"
else
  echo "Add it: right click on the panel or the desktop > Add or manage widgets > \"Hakerl\"."
fi
