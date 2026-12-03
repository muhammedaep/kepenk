#!/bin/bash
# Kepenk.app'i derler:
#   ./build.sh                 (bu Mac'in mimarisi)
#   ./build.sh run             (derle ve çalıştır)
#   ./build.sh --universal     (arm64 + x86_64)
# Geliştirme derlemesi geçici (ad-hoc) imzalanır; yayın imzası release.sh'de.
set -euo pipefail
cd "$(dirname "$0")"

RUN=0; UNIVERSAL=0
for a in "$@"; do
  case "$a" in
    run) RUN=1 ;;
    --universal) UNIVERSAL=1 ;;
    *) echo "bilinmeyen argüman: $a" >&2; exit 2 ;;
  esac
done

scripts/fetch-sparkle.sh >/dev/null

APP="build/Kepenk.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"

compile() {   # $1 = mimari, $2 = çıktı
  swiftc -O -swift-version 5 \
    -target "$1-apple-macos13.0" \
    -F vendor/Sparkle -framework Sparkle \
    -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
    Sources/Core/*.swift Sources/App/*.swift \
    -o "$2"
}

if [[ $UNIVERSAL == 1 ]]; then
  compile arm64 build/Kepenk-arm64
  compile x86_64 build/Kepenk-x86_64
  lipo -create build/Kepenk-arm64 build/Kepenk-x86_64 -output "$APP/Contents/MacOS/Kepenk"
  rm -f build/Kepenk-arm64 build/Kepenk-x86_64
else
  compile "$(uname -m)" "$APP/Contents/MacOS/Kepenk"
fi

cp Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources/tr.lproj" "$APP/Contents/Resources/en.lproj"   # Sparkle dil seçimi için
[[ -f Resources/AppIcon.icns ]] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp CHANGELOG.md "$APP/Contents/Resources/"   # "Yenilikler" penceresi
ditto vendor/Sparkle/Sparkle.framework "$APP/Contents/Frameworks/Sparkle.framework"
codesign --force --sign - "$APP/Contents/Frameworks/Sparkle.framework" >/dev/null 2>&1
codesign --force --sign - "$APP" >/dev/null
echo "✓ $APP hazır"

if [[ $RUN == 1 ]]; then
  pkill -x Kepenk 2>/dev/null || true
  sleep 0.5
  open "$APP"
fi
