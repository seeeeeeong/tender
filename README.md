# tender

Use an Android phone (Galaxy Z Fold included) as an extended display for a Mac.

## Status

Stages 1 to 4 are done. The Mac creates a HiDPI virtual display sized from the phone's screen, captures it with ScreenCaptureKit, encodes low latency H.264 with VideoToolbox, and streams it over TCP to the Android app, which decodes it with MediaCodec. Verified on a Galaxy Z Fold 8 over USB and over the phone's hotspot.

## Stream to the phone

Install and open the app (`android/README.md`), then from `mac/`:

```bash
.build/debug/tender-cli stream --host <phone ip>
```

Over USB, run `adb forward tcp:7420 tcp:7420` first and omit `--host`.

`--motion` puts a 60 Hz animated test window on the virtual display, `--typing` one that changes every 0.3 s, and `--trace` prints protocol events. The CLI prints latency (capture on the Mac to render on the phone, including the return trip) every 5 seconds.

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
6. Touch input
7. Discovery and pairing (Bonjour and NSD, hotspot mode, QR pairing)
