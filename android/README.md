# Tender for Android

Receiver app that turns a Galaxy phone into an extended display for the Mac. It listens on TCP port `7420`, accepts only Macs it has been paired with, reports its render area to the Mac over an encrypted channel, decodes the H.264 stream to fit the screen, and sends touch and keyboard input back. See `../docs/protocol.md` for the wire protocol (version 2).

## Modules

| Module | Kind | Role |
|---|---|---|
| `core:protocol` | Kotlin JVM | Message types, encoder, streaming decoder, `PhoneHandshake`, `SecureChannel` (AES-256-GCM), HKDF-SHA256 and HMAC-SHA256 over `javax.crypto` |
| `core:domain` | Kotlin JVM | `ScreenSize`, `StreamFormat`, `EncodedFrame`, `InputEvent`, `NavigationDirection`, `StreamViewport`, `StreamZoom`, `PixelBounds`, `MacId`, `DeviceId`, `PairingKey`, `Pairing`, `NetworkAddress`, decoder, link, pairing store and clock ports |
| `core:application` | Kotlin JVM | `ViewerSession` use case, `PairingRegistry`, `PairingUri` parser, `TouchGestureInterpreter`, `FlickRule`, `KeyboardInput` |
| `adapters:decoder` | Android library | `MediaCodec` H.264 decoder rendering to a `Surface` |
| `adapters:transport` | Android library | TCP server on port 7420 with the phone side of the handshake and sealed framing, low latency Wi-Fi lock |
| `adapters:pairing` | Android library | `KeystorePairingStore` (pairing records encrypted with an Android Keystore AES key), `PreferencesDeviceIdentity` |
| `adapters:network` | Android library | `LocalAddresses`, `AddressWatcher` (connectivity callbacks plus a 5 s poll), `NsdAdvertiser` |
| `app` | Android app | `ViewerActivity`, `StreamFrame` (letterboxed, zoomable `SurfaceView`), the status screen (`StatusContent`, `StatusLayout`, `StatusPanel`, `PulseRings`, `DetailsSheet`), the streaming controls (`ControlsState`, `ControlCorner`, `ControlAction`, `StreamControls`, `CornerButton`, `ControlCornerStore`), `PairingScanner` (Google code scanner), keyboard view and input connection, touch and key event conversion, `ElapsedRealtimeClock`, and the composition root. The pure classes (`StatusContent`, `StatusLayout`, `ControlsState`, `ControlCorner`, `ControlAction`) have no Android imports and are unit tested |

Dependencies point inward: `app` to adapters and application, adapters to domain (transport and network also to protocol), application to domain.

## Build

Requires JDK 21 and the Android SDK (compileSdk 36). Create `local.properties` with `sdk.dir=/path/to/Android/sdk` if `ANDROID_HOME` is not set.

```bash
cd android
./gradlew test assembleDebug
```

The APK is written to `app/build/outputs/apk/debug/app-debug.apk`.

### Release

```bash
./gradlew assembleRelease
```

Release builds are shrunk and optimized by R8 with resource shrinking. The Play services and ML Kit libraries ship their own keep rules, so the app adds none. To sign, create `android/keystore.properties` (gitignored, as are `*.jks` and `*.keystore`):

```properties
storeFile=/absolute/or/android-relative/path/to/tender.jks
storePassword=...
keyAlias=tender
keyPassword=...
```

With the file present the output is `app/build/outputs/apk/release/app-release.apk`; without it the release build is left unsigned as `app-release-unsigned.apk`.

## Install and run

```bash
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n dev.seeeeeeong.tender/.ViewerActivity
```

Pair first: on the Mac, choose Pair a Phone to show the pairing QR code; on the phone, tap "Scan pairing code" and scan it. After that the app waits for the Mac; Details lists the paired Macs, the addresses it listens on and the USB command. The Mac finds the phone through Bonjour, the hotspot gateway, the addresses the phone reported, or over USB:

```bash
adb forward tcp:7420 tcp:7420
```

and connect the Mac to `127.0.0.1:7420`.

## Behavior

- One Mac connection at a time. A new connection replaces the current one only after it authenticates; connections still in the handshake never disturb the current Mac.
- Each accepted socket runs the handshake on its own thread (at most 8 at once) and is closed if it does not finish within 5 seconds. Unknown Macs get `AUTH_REJECTED` with reason 1, other protocol versions reason 3, a wrong `macProof` reason 2. Any plain message after the handshake, a failed tag, or an unexpected counter closes the connection.
- Message types the app does not know, including the reserved `0x0B` to `0x0D`, are skipped by their length.
- The status screen is described in [Status screen](#status-screen). It is hidden while streaming.
- The screen stays on only while streaming; otherwise the system dims and locks it as usual.
- On connect the phone sends `HELLO` with the full stream area size in pixels and the display density, then `DEVICE_NAME` (`Settings.Global.DEVICE_NAME`, falling back to `Build.MODEL`) and `ADDRESSES`. All of them, and everything after, travel inside `SEALED`. `HELLO` still carries `protocolVersion` `1` as documented; the protocol version that matters is the one in `AUTH_HELLO`.
- `ADDRESSES` lists every non-loopback, non-link-local IPv4 and IPv6 address (Wi-Fi first, then hotspot, then the Tailscale `tun` interface, then the rest) and is sent again whenever the set changes.
- Fold, unfold, and rotation do not recreate the Activity. Stream area size changes are debounced for 500 ms and sent as `SCREEN_CHANGED`. The stream area is the whole window, never the letterboxed content, so the Mac can fit to it.
- When the `STREAM_START` size has a different aspect ratio than the stream area (for example a mirrored Mac display), the video is scaled to fit, centered, with black bars. The `SurfaceView` is laid out at that rect, so the decoder never stretches the picture.
- `STREAM_START` (re)creates the decoder. After a (re)start the decoder drops frames until a keyframe arrives.
- When a Mac disconnects the server keeps listening, the decoder is released, and the app returns to the waiting screen. When the app comes back from the background the surface is recreated at the same letterboxed rect, and the decoder restarts on it with the last stream size and asks for a keyframe.
- Every frame released to the surface is echoed to the Mac as `FRAME_RENDERED` with its `presentationTimeMicros`, so the Mac can measure latency.
- The phone sends `KEYFRAME_REQUEST` when the decoder starts or restarts (including when the surface comes back), when a non-key frame arrives while it waits for a keyframe, and when it drops frames (more than 4 queued, or a frame larger than the input buffer). Requests are throttled to one per second; a request inside the window is deferred to the end of the window, not lost.
- Outgoing messages go through a per-connection writer thread, so a slow socket never blocks the decoder. `FRAME_RENDERED` is dropped when 32 messages are already queued; `HELLO`, `SCREEN_CHANGED`, `KEYFRAME_REQUEST` and all input messages (including `NAVIGATE`) are never dropped.

### Input

Input is sent only while streaming. Touches on the stream are recognized as gestures on the phone and sent as `POINTER`, `SCROLL` and `NAVIGATE`:

| Gesture | Sent |
|---|---|
| Tap | `MOVE`, `PRIMARY_DOWN`, `PRIMARY_UP` at the touch down point |
| One finger drag past the touch slop | `MOVE` and `PRIMARY_DOWN` at the start point, `MOVE`s, `PRIMARY_UP` at the lift point |
| Long press (500 ms without leaving the slop) | `SECONDARY_CLICK` at the touch down point; the rest of that touch is ignored |
| Two finger drag at 1x | `SCROLL` steps with the movement of the finger centroid in stream pixels, including the travel inside the slop; no clicks. Horizontal steps are held back as described in [Flicks](#flicks) |
| Quick horizontal two finger flick at 1x | `NAVIGATE` `BACK` when flicked toward the right, `FORWARD` toward the left; no `SCROLL` for the horizontal travel |
| Two finger pinch | Nothing; zooms the phone's view between 1x and 4x around the pinch point |
| Two finger drag while zoomed | Nothing; pans the zoomed view |
| Two finger double tap | Nothing; resets the zoom to 1x |
| Second finger during a drag | `PRIMARY_UP`, then the two finger gesture |
| Touch cancelled by the system | `PRIMARY_UP` if a drag was active |

- The touch slop is the platform's scaled touch slop. A long press fires from a timer, or from the next touch sample's timestamp if that arrives first.
- View pixels map to `0..65535` through `StreamViewport.fitting`, composed with the current `StreamZoom`. Touches anywhere in the stream area count, and points in the black bars are clamped to the nearest content edge. Scroll deltas are converted with the content scale and keep their fractional remainder between steps.
- Lifting fingers until one is left ends a scroll; the remaining finger does nothing until it lifts.

### Zoom

Zoom is local to the phone: nothing about it is sent to the Mac, and the Mac keeps streaming the same frames.

- A two finger gesture stays undecided until either the finger distance changes by more than the pinch slop (twice the touch slop) or the finger centroid travels past the touch slop. A distance change first makes it a pinch for the rest of the gesture; centroid travel first makes it a scroll at 1x or a pan while zoomed.
- A pinch scales the view by the ratio of the finger distance to its distance when the gesture started, between 1x and 4x, and keeps the stream point that was under the fingers under their centroid, so moving the fingers while pinching also pans.
- Pans and pinches are clamped so the zoomed content always covers the stream area on an axis where it is larger than the area, and stays centered on an axis where it still fits (a letterboxed stream at low zoom).
- While zoomed, taps, drags and long presses go to the Mac as usual, mapped through the zoom, so the click lands under the finger.
- Two finger taps (fingers lifted within 250 ms, inside both slops) twice within the double tap timeout reset the zoom. While zoomed the zoom button in the [streaming controls](#streaming-controls) does the same. The reset is animated for 160 ms.
- The zoom resets when the stream area changes size (fold, unfold, rotation), when the stream format changes, on every `STREAM_START`, and when streaming ends.
- The `SurfaceView` is laid out at the zoomed content rect inside `StreamFrame`, so its surface may extend past the stream area. The decoder keeps rendering the same buffers and the compositor scales them to the new rect, with no extra copy. Outside the stream area the window is opaque, which hides the part of the surface that extends past it.
- The stream area asks for system gesture exclusion over its whole area so edge drags reach the Mac. Android honors at most 200 dp per edge.

### Keyboard

The Keyboard button in the [streaming controls](#streaming-controls) shows or hides the soft keyboard. Controls in a bottom corner move up with the keyboard.

- Committed text is sent as `TEXT_INPUT`; line breaks inside it become `ENTER`. Composing text (for example a Korean syllable being built) is not sent until the keyboard commits it or finishes composing.
- Backspace (`deleteSurroundingText` or `KEYCODE_DEL`) is sent as `BACKSPACE`, a forward delete as `FORWARD_DELETE`, and the IME action as `ENTER`.
- Tab, Escape, arrows, Enter, Backspace and Forward Delete from the soft keyboard or a hardware keyboard are sent as `KEY_INPUT` with Shift, Ctrl, Alt (option) and Meta (command) mapped from the meta state. Other printable hardware keys are sent as text unless Ctrl or Meta is held. Back and volume keys stay with Android.
- The window uses `adjustNothing`, so showing the keyboard never resizes the stream or sends `SCREEN_CHANGED`.

### Flicks

A two finger scroll on the stream at 1x (not a pinch, not a pan while zoomed) can end as a back or forward flick. `FlickRule` decides it from the travel of the finger centroid in dp:

- When the scroll ends (fewer than two fingers left), it is a flick if the horizontal travel is at least 80 dp, at least 2.5 times the vertical travel, and the average horizontal speed over the last 100 ms before the lift is at least 600 dp/s. Fingers that stop before lifting are not a flick. Toward the right sends `NAVIGATE` `BACK`, toward the left `FORWARD`.
- To keep a flick from scrolling the page sideways first, horizontal scroll travel is held back from the moment the scroll passes the slop. Vertical travel is sent at once as usual.
- The hold ends, and the gesture becomes a plain scroll that can no longer be a flick, when 250 ms have passed since the scroll started, or when the vertical travel reaches 24 dp while the gesture is not mostly horizontal (less than 2.5 times the vertical travel). The held travel is then sent in one step and the rest follows normally, so a slow horizontal drag scrolls sideways after a short delay.
- If the gesture ends while still held and is not a flick, the held travel is sent as a scroll on lift. A flick drops it.
- The thresholds are `FlickRule` constructor parameters, set in `ViewerComposition`.

### Status screen

A centered screen on a dark radial glow: an icon inside two amber rings, a title, one line, outlined pill buttons, and the phone's name small at the bottom.

| State | Title | Line | Buttons |
|---|---|---|---|
| Not paired | Pair with your Mac | Open Tender on your Mac and choose Pair a Phone… | Scan pairing code |
| Paired, listening | Looking for your Mac | Open Tender on the first paired Mac's name, and how it connects | Pair another Mac, Details |
| Connected, before `STREAM_START` | Connecting to the Mac's name… | none | none |

- The rings pulse slowly while looking for or connecting to a Mac. The pulse is off when the system disables animations (animator duration scale 0 or Remove animations).
- `StatusLayout` picks the sizes from the window in dp: below 480 dp wide or 560 dp tall the icon and text are smaller, and below 420 dp wide (the folded cover screen) the buttons stack. The screen scrolls when it does not fit.
- Details is a bottom sheet with the paired Macs (each with Forget behind a confirmation), this phone's name and IPv4 addresses with the port, and the `adb forward` command for USB. Addresses and adb never appear on the main screen. The sheet updates while open and closes when the state leaves waiting.

### Streaming controls

While streaming, a small frosted dot sits in a corner (bottom right at first).

- The dot fades to 30% after 3 s without interaction.
- Tapping it opens up to three 42 dp glass buttons stacked away from the corner, with labels beside them for 2 s, and turns the dot into a white close button. Keyboard toggles the soft keyboard. Reset zoom shows the current scale (such as `2×`) in amber and only appears while zoomed; it resets to 1×. Disconnect asks for confirmation, then closes the current Mac connection; the server keeps listening, so the Mac may reconnect on its own.
- Tapping a button, the close button, or anywhere outside closes the controls. While they are open, touches outside are not sent to the Mac.
- Long pressing the dot and dragging it moves it; on release it snaps to the nearest of the four corners, which is kept in app preferences.
- Touches on the dot and the buttons never reach the Mac. While the controls are closed, every other touch goes to the stream as before (gestures, pinch, flicks).

### Launcher icon

The adaptive icon is the open fold: a warm ivory gradient background, and a foreground with the blue and amber panels and the glowing fold line, scaled to stay inside the 66 dp safe zone. Blur in the source SVG (`../design/app-icon.svg`) is approximated with gradients. The monochrome layer for themed icons is the two panel outlines and the fold line.

### Pairing and discovery

- The device id is 16 random bytes created on first launch and kept in app preferences.
- Pairing records (`macId`, key, Mac name) live in `noBackupFilesDir/pairings.bin`, encrypted with AES-256-GCM under the Android Keystore key `tender.pairings`. If the file cannot be decrypted the app starts with no pairings.
- Scanning uses the Google code scanner from Play services, so the app needs no camera permission. Scanning the code of an already paired Mac replaces its key and name.
- Forget (in Details, after a confirmation) removes the record and closes the connection if that Mac is connected.
- While the app is in the foreground it advertises `_tender._tcp` on port 7420 with TXT `id=<deviceId hex>` and `v=2`, and registers again when its addresses change.

## Logs

```bash
adb logcat -s TenderLink TenderDecoder TenderPairing TenderDiscovery
```
