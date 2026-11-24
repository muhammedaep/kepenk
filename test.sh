#!/bin/bash
# Core mantığını (AppKit'siz) testlerle derleyip çalıştırır.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -swift-version 5 -target "$(uname -m)-apple-macos13.0" \
  Sources/Core/*.swift Tests/*.swift -o build/tests
build/tests
