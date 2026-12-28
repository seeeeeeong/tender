#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly APK=${1:-$HERE/../app/build/outputs/apk/release/app-release.apk}
readonly PACKAGE=dev.seeeeeeong.tender
readonly PORT=7420
readonly VECTORS=$HERE/../../protocol-vectors
readonly ARTIFACTS=$HERE/artifacts
readonly UNKNOWN_MAC=230000000101

picture() {
  adb exec-out screencap -p >"$ARTIFACTS/$1.png"
}

fail() {
  echo "FAIL: $1"
  picture failure || true
  adb logcat -d -s AndroidRuntime:E TenderLink TenderDecoder TenderDiscovery TenderPairing
  exit 1
}

eventually() {
  local label=$1 deadline=$((SECONDS + 60))
  shift
  until "$@"; do
    ((SECONDS < deadline)) || fail "$label"
    sleep 1
  done
  echo "ok: $label"
}

window() {
  adb shell uiautomator dump /sdcard/window.xml >/dev/null 2>&1 || return 0
  adb exec-out cat /sdcard/window.xml | tr '>' '\n'
}

tap() {
  local left top right bottom
  read -r left top right bottom < <(window | sed -nE "s/.*text=\"$1\".*bounds=\"\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]\".*/\1 \2 \3 \4/p") || return 1
  adb shell input tap $(((left + right) / 2)) $(((top + bottom) / 2))
}

wait_for_a_slow_launcher() {
  tap "Wait" || true
}

shows() {
  wait_for_a_slow_launcher
  [[ $(window) == *"text=\"$1\""* ]]
}

press() {
  wait_for_a_slow_launcher
  tap "$1"
}

open_app() {
  adb shell am start -W -n "$PACKAGE/.ViewerActivity" >/dev/null
}

runs() {
  [[ -n $(adb shell pidof "$PACKAGE") ]]
}

answer_to() {
  tr -d '[:space:]' <"$VECTORS/$1.hex" | xxd -r -p | nc -w 3 127.0.0.1 "$PORT" | xxd -p
}

turns_away_an_unknown_mac() {
  [[ $(answer_to auth_hello) == "$UNKNOWN_MAC" ]]
}

never_crashed() {
  [[ -z $(adb logcat -d -s AndroidRuntime:E | grep "$PACKAGE" || true) ]]
}

mkdir -p "$ARTIFACTS"
adb install "$APK" >/dev/null
adb forward "tcp:$PORT" "tcp:$PORT" >/dev/null
adb shell settings put secure immersive_mode_confirmations confirmed
open_app
eventually "a new phone asks to be paired" shows "Pair with your Mac"
picture not-paired
eventually "a Mac that was never paired is turned away" turns_away_an_unknown_mac
eventually "the pairing button can be pressed" press "Scan pairing code"
sleep 5
picture scanner
eventually "it survives opening the code scanner" runs
adb shell input keyevent KEYCODE_HOME
open_app
eventually "it listens again when it is opened again" turns_away_an_unknown_mac
never_crashed || fail "it never crashed"
echo "ok: it never crashed"
