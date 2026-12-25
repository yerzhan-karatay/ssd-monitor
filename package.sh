#!/bin/zsh
# Build a universal, drag-to-Applications disk image. No release without Apple verification.
set -euo pipefail
cd "${0:A:h}"
preview=false
case "${1:-}" in
  --preview) preview=true ;;
  --release)
    : "${SIGN_IDENTITY:?Set SIGN_IDENTITY to the Developer ID Application identity}"
    : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool Keychain profile}"
    ;;
  *) echo "Usage: ./package.sh --preview | --release" >&2; exit 2 ;;
esac
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ssd-dmg.XXXXXXXX")
mkdir "$tmp/image"
./build.sh --universal | tee "$tmp/build.log"
app="$tmp/image/SSD Monitor.app"
ditto --noextattr --noqtn "$(tail -1 "$tmp/build.log")" "$app"
ln -s /Applications "$tmp/image/Applications"
name="SSDMonitor-$version"
if $preview; then
  name="$name-local-preview"
else
  codesign --force --timestamp --options runtime --sign "$SIGN_IDENTITY" "$app"
  details=$(codesign -dv --verbose=4 "$app" 2>&1)
  grep -q '^Authority=Developer ID Application:' <<< "$details"
fi
codesign --verify --strict --all-architectures "$app"
dmg="$tmp/$name.dmg"
hdiutil create -volname "SSD Monitor" -srcfolder "$tmp/image" -fs HFS+ -format UDZO "$dmg"
if ! $preview; then
  codesign --timestamp --sign "$SIGN_IDENTITY" "$dmg"
  xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  codesign --verify --strict "$dmg"
  spctl --assess --type open --context context:primary-signature -v "$dmg"
fi
hdiutil verify "$dmg"
mkdir -p build
cp -X "$dmg" build/
cd build
shasum -a 256 "$name.dmg" | tee "$name.dmg.sha256"
