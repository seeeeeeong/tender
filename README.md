# tender

Use an Android phone (Galaxy Z Fold included) as an extended display for a Mac.

## Status

The Mac creates a HiDPI virtual display sized from the phone's screen, or mirrors its main display, captures it with ScreenCaptureKit, encodes low latency H.264 with VideoToolbox, and streams it to the Android app, which decodes it with MediaCodec. The phone sends touch and keyboard input back. Phones pair once with a QR code; every connection is authenticated and encrypted, and the Mac finds a paired phone on the local network, on the phone's hotspot, over Tailscale or over USB.

Verified on a Galaxy Z Fold 8: streaming, folding, latency (20 to 40 ms), QR pairing, the encrypted link, automatic reconnection over the phone's hotspot and USB, tap, drag, long press, two finger scroll, Korean and English typing, mirror mode, text size, and the window shortcuts with windows returning when the link drops.

## Menu bar app

Build the app bundle from the repository root:

```bash
mac/scripts/build-app.sh
open mac/build/Tender.app
```

The script builds a release binary, assembles `mac/build/Tender.app` (a menu bar only app, bundle id `dev.seeeeeeong.tender`, version from `mac/VERSION`), and signs it with the `Developer ID Application: LEE SINSEONG (3U2U533484)` identity and the hardened runtime. Set `TENDER_SIGNING_IDENTITY` to sign with another identity. If signing fails or does not finish within `TENDER_SIGNING_TIMEOUT` seconds (60 by default, usually a keychain dialog asking to let `codesign` use the key), the script says why and signs ad hoc instead. The app is not notarized. Copy it to `/Applications` before turning on Launch at Login.

Open the Tender app on the phone, then click the Tender icon in the menu bar.

### Pair a phone

1. Choose **Pair a Phone…**. A window shows a QR code.
2. Scan it with the Tender app on the phone. The code holds a one time pairing key, this Mac's id and its name; the key never travels over the network.
3. The Mac looks for the phone on the local network, on the phone's hotspot and over USB, and finishes pairing the first time the phone proves it holds the key. The window then says **Paired with** and the phone's name.

Pairing again replaces the key of a phone that was already paired. **Forget** next to a phone removes it from this Mac; pair again to use it. Paired phones (id, key, name, last known addresses, last connection) are stored in the login Keychain under `dev.seeeeeeong.tender`.

While a phone is streaming, a new phone finishes pairing once that stream ends.

### Connect

Tender connects on its own: at launch and after every drop it searches for paired phones and connects to the first one that answers. Every connection is authenticated with the pairing key and encrypted (`docs/protocol.md`). It tries these candidates at the same time, each started 250 ms after the previous one:

1. Phones found with Bonjour (`_tender._tcp`) whose id matches a paired phone.
2. The default gateway, which is the phone when the Mac is on the phone's hotspot.
3. Addresses the phone reported last time, for example a Tailscale `100.x` address.
4. `127.0.0.1`, for USB after `adb forward tcp:7420 tcp:7420`.

- The status line shows the phone's name, the route, the stream size and the latency median and p95 while streaming.
- If no phone answers or the connection drops, Tender keeps retrying after 1, 2 and then every 5 seconds until you press Disconnect. Connect starts the search again.
- The phone list shows each paired phone with Streaming, its last connection, or Never connected.
- **Connect to an Address** takes a phone IP address (or `host:port`, the default port is 7420) for networks where discovery does not reach the phone. The phone still has to be paired. Recent addresses are listed below the field.
- Screen Recording and Accessibility show whether they are allowed, with a button that opens the right System Settings pane. Grant both to `Tender`, not to the terminal. macOS also asks once for Local Network access, which Bonjour needs.
- Launch at Login starts Tender when you log in.

### Extend or mirror

The **Phone** switch chooses what the phone shows. Tender remembers the choice.

- **Extend** (the default): the phone is a separate display named `Tender` next to the Mac's displays. The window shortcuts below move windows onto it.
- **Mirror**: the phone shows the Mac's main display, which suits remote use (for example over Tailscale) where nobody sits at the Mac. No virtual display is created. The stream keeps the main display's aspect ratio, fitted inside the phone's screen (never more pixels than the main display has, even width and height), and the phone letterboxes it. Touches land on the main display. The window shortcuts do nothing, since there is no Tender display.

Switching while streaming restarts the stream on the same connection: the Mac sends a new STREAM_START and a keyframe, without searching for the phone again.

### Text size

In Extend mode, **Text** sets how large things look on the phone, like the Displays settings of a Mac:

| Choice | Phone pixels per point | Unfolded Fold 8 (2448 x 1848) | Cover screen (1248 x 1972) |
|---|---|---|---|
| Larger text | 2.5 | 979 x 739 points | 525 x 829 points |
| Default | 2 | 1224 x 924 points | 624 x 986 points |
| More space | 1.5 | 1632 x 1232 points | 832 x 1314 points |

Default makes things look about as large as on a MacBook: the Fold's screens have about 1.6 times the pixel density of a MacBook screen (around 400 against 254 pixels per inch) and are held at about 0.6 times the distance. Larger text makes everything 25 % larger, More space fits a third more on each axis. The virtual display always runs a 2x HiDPI mode of that point size, and the stream stays at the phone's pixel size, so ScreenCaptureKit scales the display's pixels to the phone's (down for More space, slightly up for Larger text).

macOS (measured on macOS 26) only accepts a 2x mode for a virtual display whose shorter side is at least 525 points and whose longer side is at least 800 points; smaller modes fail and the display would fall back to 1x. Tender never goes below that size, so Larger text on the cover screen stops at 525 x 829 points (about 2.38 pixels per point) instead of 499 x 788. If macOS still refuses the mode, the session ends with an error instead of streaming a 1x display.

Changing the text size while streaming resizes the Tender display in place. Tender remembers the choice. Rotating or folding the phone (SCREEN_CHANGED) resizes the display, or refits the mirrored stream, in both modes.

An app signed ad hoc gets a new code signature with every build, so macOS may ask again for Keychain access to the paired phones after a rebuild.

### Show Phone Screen

**Show Phone Screen** in the menu opens the phone's own screen in a Mac window with [scrcpy](https://github.com/Genymobile/scrcpy), for example to use phone apps while the phone serves as a display or trackpad. Tender looks for `scrcpy` in `/opt/homebrew/bin`, `/usr/local/bin` and then `PATH`, and for `adb` in the same places plus `~/Library/Android/sdk/platform-tools`, and passes the `adb` it found to scrcpy through `ADB`.

- If scrcpy is missing the row says **scrcpy is not installed** with a button that copies `brew install scrcpy`; if adb is missing it offers `brew install --cask android-platform-tools`.
- The phone has to be connected over USB with USB debugging on; otherwise the row says so. With several devices, the button becomes a menu of their serial numbers.
- The window is titled `Phone` and is placed on the Mac's main display (`--window-x`, `--window-y`, `--window-height` inside its frame), or on the first other display when the Tender display is the main one; never on the Tender display, where a mirror of the phone would show itself without end.
- While streaming in Mirror mode the row says **Unavailable while mirroring** for the same reason, and switching to Mirror closes a scrcpy window that is open.
- `adb devices` gets 3 seconds; a probe that takes longer is killed and counts as no device.
- If scrcpy quits on its own within 5 seconds (for example while the phone still asks to allow USB debugging), the row shows scrcpy's last error line until the next attempt.
- **Hide Phone Screen** and quitting Tender stop scrcpy. If the scrcpy window is closed or the phone is unplugged, the row returns to **Show Phone Screen**.

## Stream to the phone from the command line

`tender-cli` stays as a development tool with test windows and protocol tracing.

Install and open the app (`android/README.md`), then from `mac/`:

```bash
.build/debug/tender-cli pair
.build/debug/tender-cli stream
.build/debug/tender-cli stream --host <phone ip>
.build/debug/tender-cli stream --mirror
.build/debug/tender-cli stream --text larger
.build/debug/tender-cli phones
.build/debug/tender-cli forget <phone id>
```

`pair` prints the pairing QR code in the terminal and the `tender://pair` URI, waits until a phone authenticates with it, and prints the phone's name. `stream` without `--host` searches for paired phones like the app; with `--host` it connects to that address only. `phones` lists paired phones with their ids, `forget` removes one.

The CLI uses the same Keychain items as the app. Set `TENDER_KEYCHAIN_SERVICE` to another name to keep development pairings apart from the app's.

`--mirror` streams the main display instead of a virtual display, and `--text larger | default | more-space` sets the text size; the CLI does not read or change the app's remembered choices. `--motion` puts a 60 Hz animated test window on the virtual display, `--typing` one that changes every 0.3 s, and `--trace` prints protocol events after decryption. The CLI prints latency (capture on the Mac to render on the phone, including the return trip) every 5 seconds.

## Input and windows

The Mac turns POINTER, SCROLL, TEXT_INPUT and KEY_INPUT messages from the phone into mouse, scroll wheel and keyboard events on the Tender display, or on the main display in Mirror mode. Positions are fractions of the stream, so they land on the same spot whatever the text size or letterboxing. Two quick taps within 0.4 s and 4 points of each other become a double click. Scroll deltas are converted from stream pixels to points of the display being shown, so content follows the finger at every text size.

A quick horizontal two finger flick, on the stream or on the trackpad, sends NAVIGATE. The Mac presses command [ for back (flick toward the right, as on a Mac trackpad) or command ] for forward, using the bracket key positions so it works with any keyboard layout. This works in Extend and Mirror mode and needs no display, since key presses go to the focused app.

### Trackpad mode

With the Fold held half open like a laptop, the phone can use its lower half as a trackpad. It then sends relative movement (POINTER_DELTA), buttons (CURSOR_BUTTON) and two finger scrolling (CURSOR_SCROLL) instead of positions, and the Mac moves its own cursor across all displays, in Extend and Mirror mode alike. The cursor stops at the edges of the displays (the union of their frames), buttons and scrolling act where the cursor is, a held button followed by movement drags, and two quick clicks become a double click as with touches.

Finger travel arrives in quarter dp. The Mac turns it into points with an acceleration curve that depends on the finger's speed, measured from the time between samples:

| Parameter | Value |
|---|---|
| Gain at or below 40 dp/s | 0.8 points per dp |
| Gain at or above 1600 dp/s | 4.5 points per dp |
| Between them | `0.8 + 3.7 * t^1.3`, `t` the position of the speed between 40 and 1600 dp/s |
| Time between samples | clamped to 8 to 50 ms, so bursts after network jitter and the first sample after a pause stay gentle |
| Scrolling | 2 points per dp, no acceleration, same sign as SCROLL |

Slow movement maps one dp of finger travel (about 0.16 mm) to less than one point for precise targeting; a quick flick across the trackpad half crosses a MacBook screen. All values live in `TrackpadTuning.standard` (`mac/Sources/TenderDomain/TrackpadTuning.swift`).

### Window shortcuts

While streaming in Extend mode, two global shortcuts move windows:

| Shortcut | Action |
|---|---|
| control + option + command + right | Move the focused window to the Tender display |
| control + option + command + left | Move it back where it came from |

Full screen windows leave full screen before they move. A window keeps its relative position and is shrunk to fit the target display. When the stream ends or switches to Mirror, every window on the Tender display goes back to where it came from, or to the main display if Tender did not move it there.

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
5. Foldable support (posture and rotation changes, HiDPI scale; Mac side: rotation in both modes, text size)
6. Touch input (Mac side done)
7. Discovery and pairing (Bonjour and NSD, hotspot mode, QR pairing, authenticated and encrypted link) (Mac side done)

## License

MIT, see `LICENSE`.
