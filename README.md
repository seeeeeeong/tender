# tender

Use an Android phone (Galaxy Z Fold included) as an extended display for a Mac.

## Status

Stages 1 to 4 are done, and the Mac side of stage 6 (touch input) is in place. A menu bar app connects, reconnects and shows status without a terminal. The Mac creates a HiDPI virtual display sized from the phone's screen, captures it with ScreenCaptureKit, encodes low latency H.264 with VideoToolbox, and streams it over TCP to the Android app, which decodes it with MediaCodec. Verified on a Galaxy Z Fold 8 over USB and over the phone's hotspot.

## Menu bar app

Build the app bundle from the repository root:

```bash
mac/scripts/build-app.sh
open mac/build/Tender.app
```

The script builds a release binary, assembles `mac/build/Tender.app` (a menu bar only app, bundle id `dev.seeeeeeong.tender`, version from `mac/VERSION`), and signs it with the `Developer ID Application: LEE SINSEONG (3U2U533484)` identity and the hardened runtime. Set `TENDER_SIGNING_IDENTITY` to sign with another identity. If signing fails or does not finish within `TENDER_SIGNING_TIMEOUT` seconds (60 by default, usually a keychain dialog asking to let `codesign` use the key), the script says why and signs ad hoc instead. The app is not notarized. Copy it to `/Applications` before turning on Launch at Login.

Open the Tender app on the phone, then click the Tender icon in the menu bar:

- Type the phone's IP address (or `host:port`, the default port is 7420) and press Connect. Over USB, run `adb forward tcp:7420 tcp:7420` once and connect to `127.0.0.1`.
- The status line shows the stream size and the latency median and p95 while streaming.
- If the phone is not reachable yet or the connection drops, Tender keeps retrying after 1, 2 and then every 5 seconds until you press Disconnect.
- Recent phones are listed below the address field, most recent first.
- Screen Recording and Accessibility show whether they are allowed, with a button that opens the right System Settings pane. Grant both to `Tender`, not to the terminal.
- Launch at Login starts Tender when you log in.

## Stream to the phone from the command line

`tender-cli` stays as a development tool with test windows and protocol tracing.

Install and open the app (`android/README.md`), then from `mac/`:

```bash
.build/debug/tender-cli stream --host <phone ip>
```

Over USB, run `adb forward tcp:7420 tcp:7420` first and omit `--host`.

`--motion` puts a 60 Hz animated test window on the virtual display, `--typing` one that changes every 0.3 s, and `--trace` prints protocol events. The CLI prints latency (capture on the Mac to render on the phone, including the return trip) every 5 seconds.

## Input and windows

The Mac turns POINTER, SCROLL, TEXT_INPUT and KEY_INPUT messages from the phone into mouse, scroll wheel and keyboard events on the Tender display. Two quick taps within 0.4 s and 4 points of each other become a double click. Scroll deltas are converted from stream pixels to points.

While streaming, two global shortcuts move windows:

| Shortcut | Action |
|---|---|
| control + option + command + right | Move the focused window to the Tender display |
| control + option + command + left | Move it back where it came from |

Full screen windows leave full screen before they move. A window keeps its relative position and is shrunk to fit the target display. When the stream ends, every window on the Tender display goes back to where it came from, or to the main display if Tender did not move it there.

Input and window moves need the Accessibility permission for the Tender app, or for the terminal app when you use `tender-cli`. `tender-cli stream` asks for it on start and keeps streaming without it.

## Measured latency (Galaxy Z Fold 8, motion test window)

| Link | Screen | Median | p95 |
|---|---|---|---|
| USB | cover 1248 x 1972 | 23 ms | 31 ms |
| Hotspot | cover 1248 x 1972 | 26 ms | 35 ms |
| USB | unfolded 2448 x 1848 | 28 ms | 37 ms |
| Hotspot | unfolded 2448 x 1848 | 33 ms | 42 ms |
| Hotspot | unfolded, `--typing` | 31 to 44 ms | 45 to 86 ms |

The phone's hardware decoder holds one frame until the next input arrives. When the screen goes idle for 20 ms the Mac re-encodes the last image twice to push the final frame out. These repeat frames are left out of the latency statistics.

## Record from the virtual display

```bash
cd mac
swift build
.build/debug/tender-cli record --seconds 5 --output capture.h264
ffplay capture.h264
```

A display named `Tender` appears to the right of the main display, a motion test window runs on it, and the stream is written as an Annex B H.264 file. The terminal app needs the Screen Recording permission.

## Tests

```bash
cd mac
swift test
```

## Roadmap

1. Virtual display (done)
2. ScreenCaptureKit capture and VideoToolbox H.264 encoding (done)
3. Transport protocol and Android receiver (TCP, MediaCodec, resolution change messages) (done)
4. Latency work (frame dropping, keyframe requests, Wi-Fi low latency lock) (done)
5. Foldable support (posture and rotation changes, HiDPI scale)
6. Touch input (Mac side done)
7. Discovery and pairing (Bonjour and NSD, hotspot mode, QR pairing)
