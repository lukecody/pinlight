#!/bin/zsh
# Build locally by default. Installation is an explicit, separate choice.
set -euo pipefail
cd "${0:A:h}"
mode=${1:-build}
case "$mode" in
  build|install|package|universal) ;;
  *) echo "Usage: ./build.sh [build|install|package|universal]" >&2; exit 64 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/tmp.XXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Office Lamp.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Resources/Info.plist "$app/Contents/"
cp Resources/hue.pem "$app/Contents/Resources/"
cp Resources/OfficeLamp.icns "$app/Contents/Resources/"
cp Resources/lamp-*.webp "$app/Contents/Resources/"
compile_lamp() {
  swiftc -swift-version 5 -O -whole-module-optimization -target "$1-apple-macos13.0" \
    -file-prefix-map "$PWD=." Sources/*.swift -o "$2"
}
exe="$app/Contents/MacOS/OfficeLamp"
if [[ "$mode" == universal ]]; then
  for cpu in arm64 x86_64; do compile_lamp "$cpu" "$work/$cpu"; done
  lipo -create "$work/arm64" "$work/x86_64" -output "$exe"
  lipo "$exe" -verify_arch arm64 x86_64
else
  compile_lamp "$(uname -m)" "$exe"
fi
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$app"
codesign --verify --strict "$app"
dest="$PWD/build/Office Lamp.app"
if [[ "$mode" == universal ]]; then
  mkdir -p build/universal
  dest="$PWD/build/universal/Office Lamp.app"
fi
rm -rf "$dest"
mv "$app" "$dest"
echo "Built $dest"
if [[ "$mode" == install ]]; then
  if pgrep -x OfficeLamp >/dev/null; then
    echo "Quit Office Lamp before installing." >&2
    exit 1
  fi
  mkdir -p "$HOME/Applications"
  target="$HOME/Applications/Office Lamp.app"
  if [[ -e "$target" ]]; then
    mv "$target" "$PWD/build/Previous-$(date +%Y%m%d-%H%M%S).app"
  fi
  ditto "$dest" "$target"
  echo "Installed $target"
elif [[ "$mode" == package ]]; then
  cd build
  zip="Office-Lamp-$(uname -m).zip"
  ditto -c -k --keepParent "Office Lamp.app" "$zip"
  shasum -a 256 "$zip" > "$zip.sha256"
  echo "Packaged build/$zip"
fi
