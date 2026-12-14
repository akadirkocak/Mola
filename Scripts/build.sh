#!/bin/zsh
# Mola'yı derler. Kullanım: Scripts/build.sh [Debug|Release]
set -e
cd "$(dirname "$0")/.."
CONFIG="${1:-Debug}"
xcodegen generate --quiet
xcodebuild -project Mola.xcodeproj -scheme Mola -configuration "$CONFIG" \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build -quiet build
echo "Tamam: build/Build/Products/$CONFIG/Mola.app"
