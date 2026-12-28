# Tender

[![ci](https://github.com/seeeeeeong/tender/actions/workflows/ci.yml/badge.svg)](https://github.com/seeeeeeong/tender/actions/workflows/ci.yml)
[![license](https://img.shields.io/github/license/seeeeeeong/tender)](LICENSE)

**Your Android phone as a second display for your Mac.**

Tender adds a virtual display to the Mac and streams it to an Android phone, so the phone becomes an extra screen you can touch. It can also mirror the Mac's own screen for use from afar. Pair once with a QR code; after that the Mac finds the phone by itself over Wi-Fi, the phone's hotspot, Tailscale or USB. Latency is 20 to 40 ms on a Fold 8.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/readme/hero-dark.png">
    <img src=".github/readme/hero.png" width="620" alt="On the left, Tender's menu on the Mac: streaming to a Galaxy Z Fold8 at 28 ms, with Extend and Mirror to choose from. On the right, the phone shows two sample windows: a list of what touch does, and a terminal.">
  </picture>
</p>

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

**Mac** (macOS 14 or later, Apple Silicon): download the signed, notarized `.dmg` from [Releases](https://github.com/seeeeeeong/tender/releases/latest), drag Tender to Applications and open it.

**Phone** (Android 11 or later, with Google Play services for the QR scanner): install the `.apk` from the same page.

Open Tender on both, choose **Pair a Phone…** in the menu bar and scan the code with the phone. The Mac asks once for Screen Recording and Accessibility.

From source (Xcode 26, Android SDK 36, JDK 21):

```bash
mac/scripts/build-app.sh && cp -R mac/build/Tender.app /Applications/
cd android && ./gradlew installDebug
```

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

Uses a private macOS API, so a macOS update can break it and it cannot ship on the Mac App Store. Tested on macOS 26 with a Galaxy Z Fold 8 on Android 17. If you try another phone, please [say how it went](https://github.com/seeeeeeong/tender/issues). Video goes over TCP, so a lossy link stalls briefly instead of skipping.

## FAQ

**Does my screen leave my network?** Only to the paired phone, encrypted end to end. There is no server.

**Why a phone app and not a browser?** Browsers cannot decode video on a plain local address, and a native decoder keeps latency low.

## Also by the author

[skiff](https://github.com/seeeeeeong/skiff) sends files and text between a Mac and a phone's browser, and [Tetherless](https://github.com/seeeeeeong/tetherless) lets a computer on an Android phone's hotspot use the phone's own data.

## License

[MIT](LICENSE). Build instructions and code layout are in [AGENTS.md](AGENTS.md).
