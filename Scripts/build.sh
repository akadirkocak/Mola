#!/bin/zsh
# Mola'yı derler. Kullanım: Scripts/build.sh [Debug|Release]
set -e
cd "$(dirname "$0")/.."
CONFIG="${1:-Debug}"
xcodegen generate --quiet
# Build numarası: commit sayısı (git yoksa 1).
BUILD_NUMBER=$(git rev-list --count HEAD 2>/dev/null || echo 1)
xcodebuild -project Mola.xcodeproj -scheme Mola -configuration "$CONFIG" \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build CURRENT_PROJECT_VERSION="$BUILD_NUMBER" -quiet build
echo "Tamam: build/Build/Products/$CONFIG/Mola.app"
