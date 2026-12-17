# tender

Use an Android phone (Galaxy Z Fold included) as an extended display for a Mac.

## Status

Stages 1 and 2 are done. The Mac side creates a HiDPI virtual display through the private `CGVirtualDisplay` API, captures it with ScreenCaptureKit, and encodes it to low latency H.264 with VideoToolbox.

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
3. Transport protocol and Android receiver (TCP, MediaCodec, resolution change messages)
4. Latency work (frame dropping, keyframe requests, Wi-Fi low latency lock)
5. Foldable support (posture and rotation changes, HiDPI scale)
6. Touch input
7. Discovery and pairing (Bonjour and NSD, hotspot mode, QR pairing)
