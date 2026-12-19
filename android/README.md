# Tender for Android

Receiver app that turns a Galaxy phone into an extended display for the Mac. It listens on TCP port `7420`, reports its render area to the Mac, decodes the H.264 stream full screen, and sends touch and keyboard input back. See `../docs/protocol.md` for the wire protocol.

## Modules

| Module | Kind | Role |
|---|---|---|
| `core:protocol` | Kotlin JVM | Message types, encoder, streaming decoder |
| `core:domain` | Kotlin JVM | `ScreenSize`, `StreamFormat`, `EncodedFrame`, `InputEvent`, `StreamViewport`, decoder, link and clock ports |
| `core:application` | Kotlin JVM | `ViewerSession` use case, `TouchGestureInterpreter`, `KeyboardInput` |
| `adapters:decoder` | Android library | `MediaCodec` H.264 decoder rendering to a `Surface` |
| `adapters:transport` | Android library | TCP server on port 7420, low latency Wi-Fi lock |
| `app` | Android app | `ViewerActivity`, keyboard view and input connection, touch and key event conversion, `ElapsedRealtimeClock`, and the composition root |

Dependencies point inward: `app` to adapters and application, adapters to domain (transport also to protocol), application to domain.

## Build

Requires JDK 21 and the Android SDK (compileSdk 36). Create `local.properties` with `sdk.dir=/path/to/Android/sdk` if `ANDROID_HOME` is not set.

```bash
cd android
./gradlew test assembleDebug
```

The APK is written to `app/build/outputs/apk/debug/app-debug.apk`.

## Install and run

```bash
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n dev.seeeeeeong.tender/.ViewerActivity
```

The app shows the addresses it listens on. Point the Mac at one of them on port 7420, or over USB:

```bash
adb forward tcp:7420 tcp:7420
```

and connect the Mac to `127.0.0.1:7420`.

## Behavior

- One Mac connection at a time. A new connection replaces the current one.
- On connect the phone sends `HELLO` with the SurfaceView size in pixels and the display density.
- Fold, unfold, and rotation do not recreate the Activity. Surface size changes are debounced for 500 ms and sent as `SCREEN_CHANGED`.
- `STREAM_START` (re)creates the decoder. After a (re)start the decoder drops frames until a keyframe arrives.
- Every frame released to the surface is echoed to the Mac as `FRAME_RENDERED` with its `presentationTimeMicros`, so the Mac can measure latency.
- The phone sends `KEYFRAME_REQUEST` when the decoder starts or restarts (including when the surface comes back), when a non-key frame arrives while it waits for a keyframe, and when it drops frames (more than 4 queued, or a frame larger than the input buffer). Requests are throttled to one per second; a request inside the window is deferred to the end of the window, not lost.
- Outgoing messages go through a per-connection writer thread, so a slow socket never blocks the decoder. `FRAME_RENDERED` is dropped when 32 messages are already queued; `HELLO`, `SCREEN_CHANGED`, `KEYFRAME_REQUEST` and all input messages are never dropped.

### Input

Input is sent only while streaming. Touches on the stream are recognized as gestures on the phone and sent as `POINTER` and `SCROLL`:

| Gesture | Sent |
|---|---|
| Tap | `MOVE`, `PRIMARY_DOWN`, `PRIMARY_UP` at the touch down point |
| One finger drag past the touch slop | `MOVE` and `PRIMARY_DOWN` at the start point, `MOVE`s, `PRIMARY_UP` at the lift point |
| Long press (500 ms without leaving the slop) | `SECONDARY_CLICK` at the touch down point; the rest of that touch is ignored |
| Two finger drag | `SCROLL` steps with the movement of the finger centroid in stream pixels; no clicks |
| Second finger during a drag | `PRIMARY_UP`, then scrolling |
| Touch cancelled by the system | `PRIMARY_UP` if a drag was active |

- The touch slop is the platform's scaled touch slop. A long press fires from a timer, or from the next touch sample's timestamp if that arrives first.
- View pixels map to `0..65535` through `StreamViewport`. The stream currently fills the view; a letterboxed content rect is supported, and points outside it are clamped to its edge. Scroll deltas keep their fractional remainder between steps.
- Lifting fingers until one is left ends a scroll; the remaining finger does nothing until it lifts.
- The stream view asks for system gesture exclusion over its whole area so edge drags reach the Mac. Android honors at most 200 dp per edge.

The keyboard button in the bottom right corner (shown only while streaming) shows or hides the soft keyboard. It moves up with the keyboard.

- Committed text is sent as `TEXT_INPUT`; line breaks inside it become `ENTER`. Composing text (for example a Korean syllable being built) is not sent until the keyboard commits it or finishes composing.
- Backspace (`deleteSurroundingText` or `KEYCODE_DEL`) is sent as `BACKSPACE`, a forward delete as `FORWARD_DELETE`, and the IME action as `ENTER`.
- Tab, Escape, arrows, Enter, Backspace and Forward Delete from the soft keyboard or a hardware keyboard are sent as `KEY_INPUT` with Shift, Ctrl, Alt (option) and Meta (command) mapped from the meta state. Other printable hardware keys are sent as text unless Ctrl or Meta is held. Back and volume keys stay with Android.
- The window uses `adjustNothing`, so showing the keyboard never resizes the stream or sends `SCREEN_CHANGED`.

## Logs

```bash
adb logcat -s TenderLink TenderDecoder
```
