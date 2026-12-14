#!/bin/zsh
# Prints the newest change request sent from the app map's edit mode.
#   scripts/map-request.sh            the newest request
#   scripts/map-request.sh --all      every request, oldest first
set -euo pipefail
DATA=$(xcrun simctl get_app_container booted design.prototype.smartcap data 2>/dev/null) || {
  echo "SmartCap isn't installed on a booted simulator." >&2; exit 1; }
if [[ "${1:-}" == "--all" ]]; then
  for f in "$DATA"/Documents/app-map/requests/*.md(N); do cat "$f"; echo "---"; done
else
  cat "$DATA/Documents/app-map/latest-request.md" 2>/dev/null || echo "No request sent yet."
fi
