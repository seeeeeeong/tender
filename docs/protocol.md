# Tender wire protocol (version 1)

The phone is the TCP server and listens on port `7420`. The Mac connects to it, either over Wi-Fi or a hotspot (phone IP), or over USB with `adb forward tcp:7420 tcp:7420` (Mac connects to `127.0.0.1:7420`).

## Framing

Every message is:

| Field | Size | Notes |
|---|---|---|
| type | 1 byte | message type |
| length | 4 bytes, big endian | payload length in bytes |
| payload | `length` bytes | |

All integers are big endian and unsigned. A receiver skips unknown types using `length`. A length above 8 MiB (8388608) is a protocol error and closes the connection.

## Messages

### `0x01` HELLO (phone to Mac)

Sent by the phone right after the connection is accepted.

| Field | Size |
|---|---|
| protocolVersion | 1 byte (`1`) |
| widthPixels | 4 bytes |
| heightPixels | 4 bytes |
| densityDpi | 4 bytes |

`widthPixels` and `heightPixels` are the size of the area the phone renders the stream into (its full screen surface in the current posture and rotation).

### `0x02` SCREEN_CHANGED (phone to Mac)

Sent when the render area changes (fold, unfold, rotation). Same fields as HELLO without `protocolVersion`.

| Field | Size |
|---|---|
| widthPixels | 4 bytes |
| heightPixels | 4 bytes |
| densityDpi | 4 bytes |

### `0x03` FRAME_RENDERED (phone to Mac)

Sent when the phone releases a decoded frame to its surface. The Mac compares the echoed timestamp with its own clock to measure latency (capture to render plus the return trip).

| Field | Size |
|---|---|
| presentationTimeMicros | 8 bytes, the value from the VIDEO_FRAME |

### `0x04` KEYFRAME_REQUEST (phone to Mac)

Empty payload. Sent when the phone cannot continue decoding without a keyframe: the decoder was (re)started, a frame was dropped, or the surface came back. The Mac answers with a keyframe as soon as possible, re-encoding the last captured image if the screen is static. The phone sends at most one request per second.

### `0x05` POINTER (phone to Mac)

A pointer action at a position on the stream. The phone recognizes gestures and sends their result: a tap is PRIMARY_DOWN then PRIMARY_UP, a drag is PRIMARY_DOWN, MOVEs, PRIMARY_UP, a long press is SECONDARY_CLICK. The Mac derives double clicks from timing and distance.

| Field | Size |
|---|---|
| action | 1 byte: `0` MOVE, `1` PRIMARY_DOWN, `2` PRIMARY_UP, `3` SECONDARY_CLICK |
| x | 2 bytes, `0..65535` across the stream width |
| y | 2 bytes, `0..65535` across the stream height |

### `0x06` SCROLL (phone to Mac)

A two finger scroll step.

| Field | Size |
|---|---|
| x | 2 bytes, normalized like POINTER |
| y | 2 bytes, normalized like POINTER |
| deltaX | 4 bytes, signed, stream pixels, positive moves content right |
| deltaY | 4 bytes, signed, stream pixels, positive moves content down |

### `0x07` TEXT_INPUT (phone to Mac)

The payload is UTF-8 text committed by the phone keyboard. The Mac types it into the focused app.

### `0x08` KEY_INPUT (phone to Mac)

| Field | Size |
|---|---|
| key | 1 byte: `1` BACKSPACE, `2` ENTER, `3` TAB, `4` ESCAPE, `5` LEFT, `6` RIGHT, `7` UP, `8` DOWN, `9` FORWARD_DELETE |
| modifiers | 1 byte bitmask: `1` shift, `2` control, `4` option, `8` command |

### `0x10` STREAM_START (Mac to phone)

Sent before the first frame of a stream and again whenever the stream size changes. The phone (re)configures its decoder.

| Field | Size |
|---|---|
| widthPixels | 4 bytes |
| heightPixels | 4 bytes |

### `0x11` VIDEO_FRAME (Mac to phone)

| Field | Size |
|---|---|
| flags | 1 byte, bit 0 = keyframe |
| presentationTimeMicros | 8 bytes |
| data | remaining bytes, H.264 Annex B |

Keyframes carry SPS and PPS in-band before the IDR slice. The first frame after STREAM_START is always a keyframe.

`presentationTimeMicros` is the capture time on the Mac host clock. The phone treats it as opaque and only echoes it in FRAME_RENDERED.

## Backpressure

When the Mac's send queue backs up, it drops frames instead of queueing them, then sends a keyframe once the queue drains. The phone never sees a P-frame whose reference was dropped.

## Test vectors

`protocol-vectors/*.hex` hold one message each as hex text (whitespace ignored). Both the Mac and Android test suites decode and re-encode them.

| File | Message |
|---|---|
| `hello.hex` | HELLO, version 1, 2184 x 1968, 374 dpi |
| `screen_changed.hex` | SCREEN_CHANGED, 2520 x 1080, 374 dpi |
| `stream_start.hex` | STREAM_START, 2184 x 1968 |
| `video_frame.hex` | VIDEO_FRAME, keyframe, 1000000 us, data `00 00 00 01 65` |
| `frame_rendered.hex` | FRAME_RENDERED, 1000000 us |
| `keyframe_request.hex` | KEYFRAME_REQUEST |
| `pointer.hex` | POINTER, PRIMARY_DOWN at x 32768, y 16384 |
| `scroll.hex` | SCROLL at x 32768, y 32768, deltaX -10, deltaY 40 |
| `text_input.hex` | TEXT_INPUT, `한abc` |
| `key_input.hex` | KEY_INPUT, ENTER with shift and command |
