#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
./build.sh universal
mkdir -p build/download
swift scripts/Installer.swift
uvx --from 'dmgbuild==1.6.7' dmgbuild -s scripts/dmg.py 'Office Lamp' build/download/Office-Lamp.dmg
cd build/download
hdiutil verify Office-Lamp.dmg
mount=$(mktemp -d "$PWD/mount.XXXXXX")
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" Office-Lamp.dmg
trap 'hdiutil detach "$mount"; rmdir "$mount"' EXIT
app="$mount/Office Lamp.app"
test -L "$mount/Applications"
lipo "$app/Contents/MacOS/OfficeLamp" -verify_arch arm64 x86_64
codesign --verify --deep --strict "$app"
"$app/Contents/MacOS/OfficeLamp" --capture "$PWD/smoke"
test -s smoke/day.png && test -s smoke/offline.png
shasum -a 256 Office-Lamp.dmg > SHA256SUMS
