#!/bin/zsh
# Package the staged tree only, then check the archive from a clean directory.
set -euo pipefail
cd "${0:A:h:h}"
git diff --cached --check
tree=$(git write-tree)
mkdir -p build/release
root="$PWD/build/release"
scratch=$(mktemp -d "$PWD/build/export.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
git archive --format=zip --prefix=Pinlight/ -o "$scratch/Pinlight-source.zip" "$tree"
ditto -x -k "$scratch/Pinlight-source.zip" "$scratch"
(
  cd "$scratch/Pinlight"
  ./scripts/test.sh
  ./build.sh package
  cd build
  shasum -a 256 -c "Pinlight-$(uname -m).zip.sha256"
  ditto -x -k "Pinlight-$(uname -m).zip" "$scratch/extracted"
  codesign --verify --deep --strict "$scratch/extracted/Pinlight.app"
  "$scratch/extracted/Pinlight.app/Contents/MacOS/Pinlight" --capture "$scratch/smoke"
  test -s "$scratch/smoke/day.png" && test -s "$scratch/smoke/offline.png"
  cp "Pinlight-$(uname -m).zip" "$scratch/"
)
# A standalone portfolio folder with no development dependencies or build output.
kit="$scratch/Pinlight Portfolio"
mkdir -p "$kit"
cp -R "$scratch/Pinlight/portfolio/"{index.html,case.css,case.js,captures} "$kit/"
# The in-page demonstrations are self-contained. Keep legacy film exports in source only.
mkdir -p "$kit/media"
cp "$scratch/Pinlight/portfolio/media/"{icon.png,desk.jpg,portrait.jpg,lamp.js,lamp.css,lamp-LICENSE.txt} "$kit/media/"
cp "$scratch/Pinlight/output/pdf/Pinlight.pdf" "$kit/"
cp "$scratch/Pinlight/portfolio/stage/kit/LICENSE" "$kit/Stageshow-LICENSE.txt"
(
  cd "$scratch"
  zip -qrX Pinlight-portfolio.zip "Pinlight Portfolio"
  for archive in Pinlight-*.zip; do unzip -tq "$archive"; done
  shasum -a 256 Pinlight-*.zip > SHA256SUMS
  cp Pinlight-*.zip SHA256SUMS "$root/"
)
echo "Verified packages in $root"
