#!/usr/bin/env bash
set -euo pipefail

mode="${1:-}"
if [[ "$mode" != "install" && "$mode" != "upgrade" ]]; then
  echo "Usage: $0 install|upgrade" >&2
  exit 2
fi

if ! command -v kpackagetool6 >/dev/null 2>&1; then
  echo "kpackagetool6 not found; install KDE Plasma 6/KPackage tools first." >&2
  exit 1
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 "$root/scripts/build.py"
version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1],encoding="utf-8"))["KPlugin"]["Version"])' "$root/plasmoid/metadata.json")"
package="$root/dist/plasma-prayer-times-v${version}.plasmoid"

kpackagetool6 --type Plasma/Applet "--$mode" "$package"
echo "Done. If the panel still shows old content, reload Plasma with:"
echo "  systemctl --user restart plasma-plasmashell.service"
