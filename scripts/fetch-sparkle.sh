#!/bin/bash
# Sparkle 2.10.1'i vendor/Sparkle altına indirir. Arşivin SHA-256 değeri sabittir; uyuşmazsa durur.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="2.10.1"
SHA256="1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27"   # GitHub asset digest ile doğrulandı
URL="https://github.com/sparkle-project/Sparkle/releases/download/$VERSION/Sparkle-$VERSION.tar.xz"
DEST="vendor/Sparkle"

if [[ -d "$DEST/Sparkle.framework" && -f "$DEST/.version" && "$(cat "$DEST/.version")" == "$VERSION" ]]; then
  echo "✓ Sparkle $VERSION zaten var"; exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL "$URL" -o "$TMP/sparkle.tar.xz"
ACTUAL="$(shasum -a 256 "$TMP/sparkle.tar.xz" | awk '{print $1}')"
if [[ -z "$SHA256" ]]; then
  echo "SHA256 sabiti boş. İndirilen arşivin değeri: $ACTUAL" >&2
  echo "Doğrulayıp scripts/fetch-sparkle.sh içine yaz." >&2
  exit 1
fi
if [[ "$ACTUAL" != "$SHA256" ]]; then
  echo "✗ SHA-256 uyuşmuyor: beklenen $SHA256, gelen $ACTUAL" >&2
  exit 1
fi

rm -rf "$DEST"
mkdir -p "$DEST"
tar -xJf "$TMP/sparkle.tar.xz" -C "$DEST"
echo "$VERSION" > "$DEST/.version"
echo "✓ Sparkle $VERSION → $DEST"
