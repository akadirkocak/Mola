#!/bin/zsh
# Mola'yı Release olarak derler, /Applications içine kurar ve açar.
set -e
cd "$(dirname "$0")/.."

Scripts/build.sh Release
APP="build/Build/Products/Release/Mola.app"

# Çalışan Mola varsa kapat (yalnızca adı tam "Mola" olan süreç).
pkill -x Mola 2>/dev/null || true
sleep 1

rm -rf /Applications/Mola.app
ditto "$APP" /Applications/Mola.app
open /Applications/Mola.app
echo "Kuruldu: /Applications/Mola.app"
