#!/bin/zsh
# Use the existing local Keychain. Keep preview artifacts and the installed app intact.
set -euo pipefail
cd "${0:A:h:h}"
if [[ $# != 2 || "$1" != "Developer ID Application: "* || -z "$2" ]]; then
  echo "Usage: $0 'Developer ID Application: Name (TEAMID)' 'notarytool-profile'" >&2
  exit 64
fi
identity=$1
profile=$2
security find-identity -v -p codesigning | grep -Fq "\"$identity\"" || {
  echo "A valid Developer ID Application certificate and private key are required." >&2
  exit 1
}
xcrun notarytool history --keychain-profile "$profile" >/dev/null
export SIGN_IDENTITY="$identity"
mkdir -p build
work=$(mktemp -d "$PWD/build/notary.XXXXXX")
export PINLIGHT_DMG_DIR="$work"
./scripts/dmg.sh
dmg="$work/Pinlight.dmg"
codesign --force --timestamp --sign "$identity" "$dmg"
codesign --verify --strict "$dmg"
xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait --output-format plist >"$work/result.plist"
if [[ $(plutil -extract status raw "$work/result.plist") != Accepted ]]; then
  echo "Notarisation failed. Check the submission ID in $work/result.plist" >&2
  exit 1
fi
xcrun stapler staple "$dmg"
xcrun stapler validate "$dmg"
spctl --assess --type open --context context:primary-signature -v "$dmg"
hdiutil verify "$dmg"
mount=$(mktemp -d "$work/mount.XXXXXX")
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$dmg"
trap 'hdiutil detach "$mount"; rmdir "$mount"' EXIT
codesign --verify --deep --strict "$mount/Pinlight.app"
spctl --assess --type execute -v "$mount/Pinlight.app"
cd "$work"
shasum -a 256 Pinlight.dmg > SHA256SUMS
shasum -a 256 -c SHA256SUMS
echo "Verified DMG and SHA256SUMS in $work. Publish only these two files under a new version."
