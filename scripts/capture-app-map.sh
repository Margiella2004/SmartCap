#!/bin/zsh
# Builds SmartCap, opens it in the simulator with `-captureMap YES` so it
# photographs every screen on the app map by itself, then copies the pictures
# to design/app-map/. The app map shows them above each box.
#
#   scripts/capture-app-map.sh [simulator name or UDID]
#
# Default simulator: iPhone 13 mini. Takes about two seconds a screen.
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE="${1:-iPhone 13 mini}"
BUNDLE=design.prototype.smartcap
UDID=$(xcrun simctl list devices available | grep -F "$DEVICE" | head -1 | grep -oE '[0-9A-F-]{36}' || true)
[[ -z "$UDID" ]] && UDID="$DEVICE"

echo "Building…"
xcodebuild -project SmartCap.xcodeproj -scheme SmartCap \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath build/dd build -quiet

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl install "$UDID" build/dd/Build/Products/Debug-iphonesimulator/SmartCap.app
DATA=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)
# Old pictures go first, so screens taken off the map don't come back.
rm -f "$DATA/Documents/app-map/done.txt" "$DATA"/Documents/app-map/*.jpg(N)

echo "Capturing every screen (hands off the simulator)…"
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
xcrun simctl launch "$UDID" "$BUNDLE" -jumpTo home -captureMap YES >/dev/null

for _ in {1..300}; do
  [[ -f "$DATA/Documents/app-map/done.txt" ]] && break
  sleep 1
done
if [[ ! -f "$DATA/Documents/app-map/done.txt" ]]; then
  echo "Timed out waiting for the capture to finish." >&2
  exit 1
fi

mkdir -p design/app-map
cp "$DATA"/Documents/app-map/*.jpg design/app-map/
echo "Done: $(cat "$DATA/Documents/app-map/done.txt" | tr -d '\n'), copied to design/app-map/"
