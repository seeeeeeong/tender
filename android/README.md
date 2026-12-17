# Tender for Android

Receiver app that turns a Galaxy phone into an extended display for the Mac. It listens on TCP port `7420`, reports its render area to the Mac, and decodes the H.264 stream full screen. See `../docs/protocol.md` for the wire protocol.

## Modules

| Module | Kind | Role |
|---|---|---|
| `core:protocol` | Kotlin JVM | Message types, encoder, streaming decoder |
| `core:domain` | Kotlin JVM | `ScreenSize`, `StreamFormat`, `EncodedFrame`, decoder, link and clock ports |
| `core:application` | Kotlin JVM | `ViewerSession` use case |
| `adapters:decoder` | Android library | `MediaCodec` H.264 decoder rendering to a `Surface` |
| `adapters:transport` | Android library | TCP server on port 7420, low latency Wi-Fi lock |
| `app` | Android app | `ViewerActivity`, `ElapsedRealtimeClock`, and the composition root |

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
- Outgoing messages go through a per-connection writer thread, so a slow socket never blocks the decoder. `FRAME_RENDERED` is dropped when 32 messages are already queued; `HELLO`, `SCREEN_CHANGED` and `KEYFRAME_REQUEST` are never dropped.

## Logs

```bash
adb logcat -s TenderLink TenderDecoder
```
