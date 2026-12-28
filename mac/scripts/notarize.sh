#!/usr/bin/env bash
set -euo pipefail

mac_dir="$(cd "$(dirname "$0")/.." && pwd)"
team="${TENDER_TEAM_ID:-3U2U533484}"
version="$(tr -d '[:space:]' < "$mac_dir/VERSION")"
app="$mac_dir/build/Tender.app"
image="$mac_dir/build/Tender-$version.dmg"
patience_seconds=1800

plist_value() {
    plutil -extract "$1" raw "$app/Contents/Info.plist"
}

add_app_details() {
    local info="$1" key
    plutil -create xml1 "$info"
    plutil -insert ArchiveVersion -integer 2 "$info"
    plutil -insert Name -string Tender "$info"
    plutil -insert SchemeName -string Tender "$info"
    plutil -insert CreationDate -date "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$info"
    plutil -insert ApplicationProperties -dictionary "$info"
    plutil -insert ApplicationProperties.ApplicationPath -string Applications/Tender.app "$info"
    plutil -insert ApplicationProperties.SigningIdentity -string "Developer ID Application" "$info"
    plutil -insert ApplicationProperties.Team -string "$team" "$info"
    for key in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion; do
        plutil -insert "ApplicationProperties.$key" -string "$(plist_value "$key")" "$info"
    done
}

write_upload_options() {
    plutil -create xml1 "$1"
    plutil -insert method -string developer-id "$1"
    plutil -insert destination -string upload "$1"
    plutil -insert signingStyle -string manual "$1"
    plutil -insert signingCertificate -string "Developer ID Application" "$1"
    plutil -insert teamID -string "$team" "$1"
}

wait_for_apple() {
    local deadline=$((SECONDS + patience_seconds))
    until xcodebuild -exportNotarizedApp -archivePath "$1" -exportPath "$2" > "$work/answer.log" 2>&1; do
        if ! grep -q "is processing" "$work/answer.log" || ((SECONDS > deadline)); then
            cat "$work/answer.log" >&2
            return 1
        fi
        rm -rf "$2"
        sleep 15
    done
}

"$mac_dir/scripts/build-app.sh"
codesign --verify --strict "$app"
signature="$(codesign -dvv "$app" 2>&1)"
if [[ "$signature" != *"Authority=Developer ID Application"* ]]; then
    echo "$app has no Developer ID signature, so Apple would refuse to notarize it" >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
archive="$work/Tender.xcarchive"
mkdir -p "$archive/Products/Applications" "$work/image"
ditto "$app" "$archive/Products/Applications/Tender.app"
add_app_details "$archive/Info.plist"
write_upload_options "$work/upload.plist"

echo "Sending Tender $version to Apple"
if ! xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$work/upload.plist" \
    -exportPath "$work/upload" > "$work/upload.log" 2>&1; then
    cat "$work/upload.log" >&2
    exit 1
fi
wait_for_apple "$archive" "$work/approved"

ditto "$work/approved/Tender.app" "$work/image/Tender.app"
xcrun stapler validate "$work/image/Tender.app"
spctl --assess --type execute --verbose "$work/image/Tender.app"
ln -s /Applications "$work/image/Applications"
hdiutil create -volname Tender -srcfolder "$work/image" -ov -format UDZO "$image" > /dev/null
echo "Notarized $image"
