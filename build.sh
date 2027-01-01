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
app="$work/Pinlight.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Resources/Info.plist "$app/Contents/"
cp Resources/hue.pem "$app/Contents/Resources/"
cp Resources/Pinlight.icns "$app/Contents/Resources/"
cp Resources/lamp-*.webp "$app/Contents/Resources/"
compile_lamp() {
  swiftc -swift-version 5 -O -whole-module-optimization -target "$1-apple-macos13.0" \
    -file-prefix-map "$PWD=." Sources/*.swift -o "$2"
}
exe="$app/Contents/MacOS/Pinlight"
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
dest="$PWD/build/Pinlight.app"
if [[ "$mode" == universal ]]; then
  mkdir -p build/universal
  dest="$PWD/build/universal/Pinlight.app"
fi
rm -rf "$dest"
mv "$app" "$dest"
echo "Built $dest"
if [[ "$mode" == install ]]; then
  if pgrep -x Pinlight >/dev/null || pgrep -x OfficeLamp >/dev/null; then
    echo "Quit Pinlight before installing." >&2
    exit 1
  fi
  mkdir -p "$HOME/Applications"
  target="$HOME/Applications/Pinlight.app"
  legacy="$HOME/Applications/Office Lamp.app"
  if [[ ! -e "$target" && -d "$legacy" ]] &&
      [[ "$(plutil -extract CFBundleIdentifier raw "$legacy/Contents/Info.plist" 2>/dev/null)" == local.officelamp ]]; then
    mv "$legacy" "$PWD/build/Previous-$(date +%Y%m%d-%H%M%S).app"
  fi
  if [[ -e "$target" ]]; then
    mv "$target" "$PWD/build/Previous-$(date +%Y%m%d-%H%M%S).app"
  fi
  ditto "$dest" "$target"
  echo "Installed $target"
elif [[ "$mode" == package ]]; then
  cd build
  zip="Pinlight-$(uname -m).zip"
  ditto -c -k --keepParent "Pinlight.app" "$zip"
  shasum -a 256 "$zip" > "$zip.sha256"
  echo "Packaged build/$zip"
fi
