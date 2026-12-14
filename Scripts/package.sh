#!/bin/zsh
# Başkasına vermek için Mola'yı paketler: build/dist/Mola-<sürüm>.dmg
# DMG açılınca Mola, yanındaki "Applications" kısayoluna sürüklenir.
# Apple Silicon + Intel için tek paket (universal) derlenir.
set -e
cd "$(dirname "$0")/.."

xcodegen generate --quiet
# Build numarası: commit sayısı (git yoksa 1).
BUILD_NUMBER=$(git rev-list --count HEAD 2>/dev/null || echo 1)
xcodebuild -project Mola.xcodeproj -scheme Mola -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/dist-build \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CURRENT_PROJECT_VERSION="$BUILD_NUMBER" -quiet build

APP="build/dist-build/Build/Products/Release/Mola.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
OUT="build/dist/Mola-$VERSION.dmg"

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/Mola.app"
ln -s /Applications "$STAGE/Applications"

mkdir -p build/dist
rm -f "$OUT"
hdiutil create -volname "Mola" -srcfolder "$STAGE" -ov -format UDZO -quiet "$OUT"
echo "Paket: $OUT ($(du -h "$OUT" | cut -f1))"
