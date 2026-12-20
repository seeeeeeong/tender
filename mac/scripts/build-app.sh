#!/usr/bin/env bash
set -euo pipefail

mac_dir="$(cd "$(dirname "$0")/.." && pwd)"
identity="${TENDER_SIGNING_IDENTITY:-Developer ID Application: LEE SINSEONG (3U2U533484)}"
signing_timeout="${TENDER_SIGNING_TIMEOUT:-60}"
version="$(tr -d '[:space:]' < "$mac_dir/VERSION")"
build_number="$(git -C "$mac_dir" rev-list --count HEAD 2>/dev/null || echo 1)"
app="$mac_dir/build/Tender.app"
entitlements="$mac_dir/packaging/Tender.entitlements"

echo "Building Tender $version ($build_number)"
swift build -c release --product Tender --package-path "$mac_dir"
bin_dir="$(swift build -c release --show-bin-path --package-path "$mac_dir")"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/Tender" "$app/Contents/MacOS/Tender"
cp "$mac_dir/packaging/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
sed -e "s/__VERSION__/$version/" -e "s/__BUILD__/$build_number/" \
    "$mac_dir/packaging/Info.plist" > "$app/Contents/Info.plist"
plutil -lint -s "$app/Contents/Info.plist"
printf 'APPL????' > "$app/Contents/PkgInfo"

sign_log="$(mktemp)"
trap 'rm -f "$sign_log"' EXIT
sign_status=0
perl -e 'alarm shift; exec @ARGV' "$signing_timeout" \
    codesign --force --options runtime --timestamp --entitlements "$entitlements" \
    --sign "$identity" "$app" 2> "$sign_log" || sign_status=$?
if [ "$sign_status" -eq 0 ]; then
    echo "Signed with $identity"
else
    echo "Signing with \"$identity\" failed (exit $sign_status):" >&2
    cat "$sign_log" >&2
    if [ "$sign_status" -eq 142 ]; then
        echo "codesign did not finish within ${signing_timeout}s. macOS is most likely waiting for permission to use the signing key: choose Always Allow in the keychain dialog, or grant codesign access once with" >&2
        echo "  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k <login password> ~/Library/Keychains/login.keychain-db" >&2
    fi
    echo "Falling back to ad hoc signing. The app runs on this Mac only, and macOS may ask for permissions again after each build." >&2
    find "$app" -name '*.cstemp' -delete
    codesign --force --options runtime --entitlements "$entitlements" --sign - "$app"
    echo "Signed ad hoc"
fi

echo "Built $app"
