#!/usr/bin/env bash
set -euo pipefail

: "${TENDER_NOTARY_PROFILE:?Set TENDER_NOTARY_PROFILE to a profile saved with xcrun notarytool store-credentials}"

mac_dir="$(cd "$(dirname "$0")/.." && pwd)"
identity="${TENDER_SIGNING_IDENTITY:-Developer ID Application: LEE SINSEONG (3U2U533484)}"
version="$(tr -d '[:space:]' < "$mac_dir/VERSION")"
app="$mac_dir/build/Tender.app"
image="$mac_dir/build/Tender-$version.dmg"

"$mac_dir/scripts/build-app.sh"
codesign --verify --strict "$app"
signature="$(codesign -dvv "$app" 2>&1)"
if [[ "$signature" != *"Authority=Developer ID Application"* ]]; then
    echo "$app has no Developer ID signature, so Apple would refuse to notarize it" >&2
    exit 1
fi

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Tender -srcfolder "$stage" -ov -format UDZO "$image" > /dev/null
codesign --force --timestamp --sign "$identity" "$image"
xcrun notarytool submit "$image" --keychain-profile "$TENDER_NOTARY_PROFILE" --wait
xcrun stapler staple "$image"
echo "Notarized $image"
