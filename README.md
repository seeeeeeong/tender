# tender

Use an Android phone (Galaxy Z Fold included) as an extended display for a Mac.

## Status

Stages 1 to 3 are done. The Mac creates a HiDPI virtual display sized from the phone's screen, captures it with ScreenCaptureKit, encodes low latency H.264 with VideoToolbox, and streams it over TCP to the Android app, which decodes it with MediaCodec. Verified on a Galaxy Z Fold 8 over USB and over the phone's hotspot.

## Stream to the phone

Install and open the app (`android/README.md`), then from `mac/`:

```bash
.build/debug/tender-cli stream --host <phone ip>
```

Over USB, run `adb forward tcp:7420 tcp:7420` first and omit `--host`.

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
4. Latency work (frame dropping, keyframe requests, Wi-Fi low latency lock)
5. Foldable support (posture and rotation changes, HiDPI scale)
6. Touch input
7. Discovery and pairing (Bonjour and NSD, hotspot mode, QR pairing)
