# Tender

[![ci](https://github.com/seeeeeeong/tender/actions/workflows/ci.yml/badge.svg)](https://github.com/seeeeeeong/tender/actions/workflows/ci.yml)
[![license](https://img.shields.io/github/license/seeeeeeong/tender)](LICENSE)

**Your Galaxy phone as a second display for your Mac.**

Tender adds a virtual display to the Mac and streams it to an Android phone, so a Galaxy Z Fold becomes an extra screen you can touch. It can also mirror the Mac's own screen for use from afar. Pair once with a QR code; after that the Mac finds the phone by itself over Wi-Fi, the phone's hotspot, Tailscale or USB. Latency is 20 to 40 ms on a Fold 8.

```text
⌃⌥⌘→   move the focused window to the phone
⌃⌥⌘←   bring it back
```

## How it works

```
Mac ─▶ virtual display ─▶ ScreenCaptureKit ─▶ H.264 ─▶ encrypted TCP ─▶ Android MediaCodec
Mac ◀─ mouse and keyboard events ◀──────── touch, keys ◀─────────────── phone
```

The Mac creates the display with the private `CGVirtualDisplay` API at the phone's size and HiDPI, encodes with VideoToolbox in low latency mode, and drops frames instead of queueing them when the link backs up. Every connection is authenticated with the key from the QR code and encrypted with AES-GCM. Folding, unfolding and rotating the phone resize the display on the fly.

## Install

Until the first release, build from source (Xcode 26, Android SDK 36, JDK 21):

```bash
mac/scripts/build-app.sh && cp -R mac/build/Tender.app /Applications/
cd android && ./gradlew installDebug
```

Open Tender on both, choose **Pair a Phone…** in the menu bar and scan the code with the phone. The Mac asks once for Screen Recording and Accessibility.

## Use

| On the phone | Does |
|---|---|
| Tap, drag | Click, drag |
| Long press | Right click |
| Two finger drag | Scroll |
| Pinch | Zoom the phone's view, taps stay exact |
| Quick two finger flick sideways | Back or forward |
| Corner dot | Keyboard, reset zoom, disconnect |

The menu bar switches between **Extend** (a second display) and **Mirror** (show this Mac), and sets the text size.

## Limits

Uses a private macOS API, so a macOS update can break it and it cannot ship on the Mac App Store. Tested on macOS 26 with a Galaxy Z Fold 8 on Android 17; Android 11 or later is required. Video goes over TCP, so a lossy link stalls briefly instead of skipping.

## FAQ

**Does my screen leave my network?** Only to the paired phone, encrypted end to end. There is no server.

**Why a phone app and not a browser?** Browsers cannot decode video on a plain local address, and a native decoder keeps latency low.

## License

[MIT](LICENSE). Build instructions and code layout are in [AGENTS.md](AGENTS.md).
