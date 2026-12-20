#!/usr/bin/env bash
set -euo pipefail

mac_dir="$(cd "$(dirname "$0")/.." && pwd)"
source_svg="$mac_dir/packaging/AppIcon.svg"
output="$mac_dir/packaging/AppIcon.icns"
rsvg="$(command -v rsvg-convert || echo /opt/homebrew/bin/rsvg-convert)"
canvas=1024
artwork=824

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
padded_svg="$work/AppIcon.svg"
iconset="$work/AppIcon.iconset"
mkdir -p "$iconset"

view_box="$(awk -v c="$canvas" -v a="$artwork" 'BEGIN { v = c * c / a; o = -(v - c) / 2; printf "%.4f %.4f %.4f %.4f", o, o, v, v }')"
sed "s|viewBox=\"0 0 $canvas $canvas\"|viewBox=\"$view_box\"|" "$source_svg" > "$padded_svg"
grep -q "viewBox=\"$view_box\"" "$padded_svg"

render() {
    "$rsvg" --width "$1" --height "$1" --output "$iconset/$2" "$padded_svg"
}

for size in 16 32 128 256 512; do
    render "$size" "icon_${size}x${size}.png"
    render "$((size * 2))" "icon_${size}x${size}@2x.png"
done

iconutil --convert icns --output "$output" "$iconset"
echo "Built $output"
