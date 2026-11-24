#!/bin/bash
# DMG üretir: Kepenk.app + /Applications kısayolu.
#   scripts/make-dmg.sh <Kepenk.app> <çıktı.dmg>
set -euo pipefail
APP="$1"; DMG="$2"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/Kepenk.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname Kepenk -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null
echo "✓ $DMG"
