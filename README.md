# tender

Use an Android phone (Galaxy Z Fold included) as an extended display for a Mac.

## Status

Stage 1 is done: the Mac side can create a virtual display through the private `CGVirtualDisplay` API, place windows on it, and switch its mode at runtime (fold and unfold).

## Run the stage 1 spike

```bash
cd mac
swift build
.build/debug/VirtualDisplaySpike
```

A display named `Tender` appears to the right of the main display for a few seconds, a test window is placed on it, its mode changes from the unfolded size to the cover size, and the program prints `PASS` or `FAIL`.

## Roadmap

1. Virtual display (done)
2. ScreenCaptureKit capture and VideoToolbox H.264 encoding
3. Transport protocol and Android receiver (TCP, MediaCodec, resolution change messages)
4. Latency work (frame dropping, keyframe requests, Wi-Fi low latency lock)
5. Foldable support (posture and rotation changes, HiDPI scale)
6. Touch input
7. Discovery and pairing (Bonjour and NSD, hotspot mode, QR pairing)
