#!/bin/bash
# Kepenk yayını.
#   ./release.sh 1.0.1           tam yayın: derle → imzala → DMG → Apple onayı → appcast → etiket → GitHub (onay sorar)
#   ./release.sh 1.0.1 --local   yalnızca imzalı DMG (Apple onayı, commit ve GitHub yok)
# Herhangi bir adım hata verirse betik durur; GitHub'a hiçbir şey gitmez.
# Gizli bilgi yazdırmaz: Apple kimliği "kepenk-notary" anahtar zinciri profilinde, EdDSA özel anahtarı anahtar zincirinde.
set -euo pipefail
cd "$(dirname "$0")"

IDENTITY="Developer ID Application: MUHAMMED CELEBI (9M92QSDC7M)"
TEAM="9M92QSDC7M"
NOTARY_PROFILE="kepenk-notary"
REPO="muhammedaep/kepenk"
SPARKLE_BIN="vendor/Sparkle/bin"

VERSION="${1:-}"; LOCAL=0
[[ "${2:-}" == "--local" ]] && LOCAL=1
die() { echo "✗ $*" >&2; exit 1; }
step() { echo; echo "▸ $*"; }

# 1. Ön kontroller ------------------------------------------------------------
step "Ön kontroller"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Sürüm X.Y.Z biçiminde olmalı (verilen: '$VERSION')"
LAST_TAG="$(git tag --list 'v*' --sort=-v:refname | awk 'NR==1')"
if [[ -n "$LAST_TAG" ]]; then
  newest="$(printf '%s\n%s\n' "${LAST_TAG#v}" "$VERSION" | sort -V | tail -1)"
  [[ "$newest" == "$VERSION" && "${LAST_TAG#v}" != "$VERSION" ]] || die "$VERSION, son sürümden ($LAST_TAG) büyük olmalı"
fi
if [[ $LOCAL == 0 ]]; then
  [[ -z "$(git status --porcelain)" ]] || die "Çalışma ağacı temiz değil"
  [[ "$(git branch --show-current)" == "main" ]] || die "Yayın yalnızca main dalından yapılır"
  grep -qxF "## $VERSION" CHANGELOG.md || die "CHANGELOG.md içinde '## $VERSION' başlığı yok"
  xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1 \
    || die "'$NOTARY_PROFILE' Apple onay profili yok: xcrun notarytool store-credentials $NOTARY_PROFILE"
  PUB="$("$SPARKLE_BIN/generate_keys" -p 2>/dev/null)" || die "Sparkle EdDSA anahtarı yok: $SPARKLE_BIN/generate_keys"
  [[ "$PUB" == "$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' Info.plist)" ]] \
    || die "Info.plist SUPublicEDKey, anahtar zincirindeki açık anahtarla aynı değil"
fi
./test.sh

# 2. Sürüm numarası -----------------------------------------------------------
PREV_BUILD=0
[[ -n "$LAST_TAG" ]] && PREV_BUILD="$(git show "$LAST_TAG:Info.plist" | plutil -extract CFBundleVersion raw -o - - 2>/dev/null || echo 0)"
BUILD=$((PREV_BUILD + 1))
step "Sürüm $VERSION ($BUILD)"

# 3. Universal derleme --------------------------------------------------------
step "Derleme (arm64 + x86_64)"
./build.sh --universal
OUT="build/release"
rm -rf "$OUT"; mkdir -p "$OUT"
ditto build/Kepenk.app "$OUT/Kepenk.app"
APP="$OUT/Kepenk.app"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$BUILD" "$APP/Contents/Info.plist"

# 4. İmza: içten dışa, hardened runtime, güvenli zaman damgası ----------------
step "İmzalama"
sign() { codesign --force --options runtime --timestamp --sign "$IDENTITY" "$@"; }
SP="$APP/Contents/Frameworks/Sparkle.framework"
sign "$SP/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SP/Versions/B/XPCServices/Downloader.xpc"
sign "$SP/Versions/B/Autoupdate"
sign "$SP/Versions/B/Updater.app"
sign "$SP"
sign "$APP"
codesign --verify --deep --strict "$APP"
SIGINFO="$(codesign -dv "$APP" 2>&1)"   # pipefail + grep -q SIGPIPE tuzağına düşmemek için önce yakala
[[ "$SIGINFO" == *"TeamIdentifier=$TEAM"* ]] || die "Ekip kimliği $TEAM değil"

# 5. DMG ----------------------------------------------------------------------
step "DMG"
DMG="$OUT/Kepenk-$VERSION.dmg"
scripts/make-dmg.sh "$APP" "$DMG"
codesign --force --timestamp --sign "$IDENTITY" "$DMG"

if [[ $LOCAL == 1 ]]; then
  echo; echo "✓ Yerel prova tamam: $DMG (Apple onayı yok, yalnızca bu Mac'te dene)"
  exit 0
fi

# 6-7. Apple onayı ve iliştirme -----------------------------------------------
step "Apple onayı (birkaç dakika sürebilir)"
RESULT="$(xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json || true)"   # hata da aşağıda günlüğüyle raporlanır
STATUS="$(echo "$RESULT" | plutil -extract status raw -o - - 2>/dev/null || echo unknown)"
if [[ "$STATUS" != "Accepted" ]]; then
  ID="$(echo "$RESULT" | plutil -extract id raw -o - - 2>/dev/null || echo "")"
  [[ -n "$ID" ]] && xcrun notarytool log "$ID" --keychain-profile "$NOTARY_PROFILE" || true
  die "Apple onayı alınamadı: $STATUS"
fi
xcrun stapler staple "$DMG"
spctl -a -t open --context context:primary-signature -v "$DMG"

# 8. Appcast ------------------------------------------------------------------
step "Appcast"
FEED="$OUT/feed"; mkdir -p "$FEED"
cp "$DMG" "$FEED/"
awk -v v="## $VERSION" '/^## / { on = ($0 == v); next } on' CHANGELOG.md > "$FEED/Kepenk-$VERSION.md"
"$SPARKLE_BIN/generate_appcast" --embed-release-notes \
  --download-url-prefix "https://github.com/$REPO/releases/download/v$VERSION/" \
  -o "$FEED/appcast.xml" "$FEED"
grep -q "sparkle:edSignature" "$FEED/appcast.xml" || die "appcast EdDSA imzası içermiyor"

# 9. Commit ve etiket (yerel) -------------------------------------------------
step "Commit ve etiket"
plutil -replace CFBundleShortVersionString -string "$VERSION" Info.plist
plutil -replace CFBundleVersion -string "$BUILD" Info.plist
git add Info.plist
git diff --cached --quiet || git commit -m "release: $VERSION"   # sürüm zaten yazılıysa commit gerekmez
git tag -a "v$VERSION" -m "Kepenk $VERSION"

# 10. Taslak release ----------------------------------------------------------
step "Taslak GitHub release"
gh release create "v$VERSION" "$DMG" "$FEED/appcast.xml" --repo "$REPO" --draft --target main \
  --title "Kepenk $VERSION" --notes-file "$FEED/Kepenk-$VERSION.md"

# 11. Onay, push, yayın -------------------------------------------------------
echo
echo "Hazır: v$VERSION (build $BUILD), DMG Apple onaylı, appcast imzalı, release taslak olarak yüklendi."
read -r -p "Push edip yayınlayayım mı? [y/N] " ok
[[ "$ok" == "y" ]] || die "Yayınlanmadı. Taslak GitHub'da duruyor; yerel commit ve etiket geri alınmadı."
git push origin main "v$VERSION"
gh release edit "v$VERSION" --repo "$REPO" --draft=false
echo "✓ Kepenk $VERSION yayında: https://github.com/$REPO/releases/tag/v$VERSION"
