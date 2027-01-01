#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
mkdir -p build
cp Resources/lamp-*.webp build/
swiftc -target "$(uname -m)-apple-macos13.0" Sources/Lamp.swift scripts/Icon.swift -o build/Icon
build/Icon
iconutil -c icns build/Pinlight.iconset -o Resources/Pinlight.icns
cp build/Pinlight.iconset/icon_256x256.png portfolio/media/icon.png
