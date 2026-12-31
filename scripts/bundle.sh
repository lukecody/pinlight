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
git archive --format=zip --prefix=OfficeLamp/ -o "$scratch/Office-Lamp-source.zip" "$tree"
ditto -x -k "$scratch/Office-Lamp-source.zip" "$scratch"
(
  cd "$scratch/OfficeLamp"
  ./scripts/test.sh
  ./build.sh package
  cd build
  shasum -a 256 -c "Office-Lamp-$(uname -m).zip.sha256"
  ditto -x -k "Office-Lamp-$(uname -m).zip" "$scratch/extracted"
  codesign --verify --deep --strict "$scratch/extracted/Office Lamp.app"
  "$scratch/extracted/Office Lamp.app/Contents/MacOS/OfficeLamp" --capture "$scratch/smoke"
  test -s "$scratch/smoke/day.png" && test -s "$scratch/smoke/offline.png"
  cp "Office-Lamp-$(uname -m).zip" "$scratch/"
)
# A standalone portfolio folder with no development dependencies or build output.
kit="$scratch/Office Lamp Portfolio"
mkdir -p "$kit"
cp -R "$scratch/OfficeLamp/portfolio/"{index.html,case.css,case.js,captures} "$kit/"
# The in-page demonstrations are self-contained. Keep legacy film exports in source only.
mkdir -p "$kit/media"
cp "$scratch/OfficeLamp/portfolio/media/"{icon.png,desk.jpg,portrait.jpg,lamp.js,lamp.css,lamp-LICENSE.txt} "$kit/media/"
cp "$scratch/OfficeLamp/output/pdf/Office-Lamp.pdf" "$kit/"
cp "$scratch/OfficeLamp/portfolio/stage/kit/LICENSE" "$kit/Stageshow-LICENSE.txt"
(
  cd "$scratch"
  zip -qrX Office-Lamp-portfolio.zip "Office Lamp Portfolio"
  for archive in Office-Lamp-*.zip; do unzip -tq "$archive"; done
  shasum -a 256 Office-Lamp-*.zip > SHA256SUMS
  cp Office-Lamp-*.zip SHA256SUMS "$root/"
)
echo "Verified packages in $root"
