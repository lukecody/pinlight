#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
./build.sh universal
out=${PINLIGHT_DMG_DIR:-build/download}
mkdir -p "$out"
swift scripts/Installer.swift
uvx --from 'dmgbuild==1.6.7' dmgbuild -s scripts/dmg.py 'Pinlight' "$out/Pinlight.dmg"
cd "$out"
hdiutil verify Pinlight.dmg
mount=$(mktemp -d "$PWD/mount.XXXXXX")
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" Pinlight.dmg
trap 'hdiutil detach "$mount"; rmdir "$mount"' EXIT
app="$mount/Pinlight.app"
test -L "$mount/Applications"
lipo "$app/Contents/MacOS/Pinlight" -verify_arch arm64 x86_64
codesign --verify --deep --strict "$app"
"$app/Contents/MacOS/Pinlight" --capture "$PWD/smoke"
test -s smoke/day.png && test -s smoke/offline.png
if [[ -z "${PINLIGHT_DMG_DIR:-}" ]]; then
  shasum -a 256 Pinlight.dmg > SHA256SUMS
fi
