# Tender wire protocol (version 2)

The phone is the TCP server and listens on port `7420`. The Mac connects to it, either over Wi-Fi or a hotspot (phone IP), or over USB with `adb forward tcp:7420 tcp:7420` (Mac connects to `127.0.0.1:7420`).

## Connection sequence

1. The Mac opens TCP to the phone and sends AUTH_HELLO.
2. The phone looks up the pairing key for `macId`. Unknown Mac or unsupported version: it sends AUTH_REJECTED and closes. Otherwise it answers AUTH_CHALLENGE.
3. The Mac finds the key for `deviceId`, or, while a pairing QR is open, tries each pending key, and verifies `phoneProof`. On failure it closes. Otherwise it sends AUTH_PROOF and binds a pending key to `deviceId`.
4. The phone verifies `macProof` and closes on failure.
5. From here on every message in both directions is a SEALED message. The phone's first sealed messages are HELLO, DEVICE_NAME and ADDRESSES. Everything below SEALED in this document travels sealed.

Version 1 had no handshake; version 2 peers reject version 1 peers.

## Pairing

The Mac generates a random 32 byte pairing key and a QR code with the URI

```
tender://pair?v=2&mac=<macId, 32 hex chars>&key=<pairing key, base64url without padding>&name=<Mac name, percent-encoded>
```

The phone scans it and stores `(macId, key, name)`. The key never travels over the network. The Mac keeps the key pending until a phone authenticates with it, then stores `(deviceId, key, name, addresses)` in the Keychain. `macId` and `deviceId` are random 16 byte identifiers created once per install.

## Cryptography

- `transcript = macId || deviceId || macNonce || phoneNonce` (96 bytes)
- `phoneProof = HMAC-SHA256(key, "tender v2 phone proof" || transcript)`
- `macProof = HMAC-SHA256(key, "tender v2 mac proof" || transcript)`
- `HKDF-SHA256(ikm = key, salt = macNonce || phoneNonce, info = "tender v2 session", length = 64)`: bytes 0 to 31 are the Mac to phone key, bytes 32 to 63 the phone to Mac key.
- SEALED uses AES-256-GCM with a 12 byte nonce `direction || 00 00 00 || counter (8 bytes)`, where direction is `01` Mac to phone and `02` phone to Mac, no additional data. Each direction's counter starts at 0 and increases by one per message; a receiver rejects any other counter and closes.
- Proofs are compared in constant time. Nonces come from a secure random source.

`protocol-vectors/handshake.json` holds the inputs and every derived value for the vectors below.

## Discovery

The phone advertises Bonjour / NSD service `_tender._tcp` on port 7420 with TXT records `id=<deviceId hex>` and `v=2`. The Mac tries, in parallel and staggered by about 250 ms, every candidate for a paired phone: Bonjour results with a matching `id`, the default gateway (phone hotspot), addresses the phone reported in ADDRESSES (for example Tailscale `100.x`), and `127.0.0.1` (USB with `adb forward`). The Mac sends AUTH_PROOF only on the winning connection: a candidate that verified AUTH_CHALLENGE waits until the race is decided, and every other candidate is closed without a proof. A phone replaces its current Mac only after a new connection authenticates.

## Framing

Every message is:

| Field | Size | Notes |
|---|---|---|
| type | 1 byte | message type |
| length | 4 bytes, big endian | payload length in bytes |
| payload | `length` bytes | |

All integers are big endian and unsigned. A receiver skips unknown types using `length`. A length above 8 MiB (8388608) is a protocol error and closes the connection.

## Messages

### `0x20` AUTH_HELLO (Mac to phone, plain)

| Field | Size |
|---|---|
| protocolVersion | 1 byte (`2`) |
| macId | 16 bytes |
| macNonce | 32 bytes |

### `0x21` AUTH_CHALLENGE (phone to Mac, plain)

| Field | Size |
|---|---|
| deviceId | 16 bytes |
| phoneNonce | 32 bytes |
| phoneProof | 32 bytes |

### `0x22` AUTH_PROOF (Mac to phone, plain)

| Field | Size |
|---|---|
| macProof | 32 bytes |

### `0x23` AUTH_REJECTED (phone to Mac, plain)

| Field | Size |
|---|---|
| reason | 1 byte: `1` unknown Mac, `2` bad proof, `3` unsupported version |

### `0x30` SEALED (both directions)

| Field | Size |
|---|---|
| counter | 8 bytes |
| ciphertext | remaining bytes minus 16, the AES-GCM encryption of one complete inner message (type, length, payload) |
| tag | 16 bytes |

### `0x01` HELLO (phone to Mac)

Sent by the phone right after the connection is accepted.

| Field | Size |
|---|---|
| protocolVersion | 1 byte (`1`) |
| widthPixels | 4 bytes |
| heightPixels | 4 bytes |
| densityDpi | 4 bytes |

Version negotiation happens in AUTH_HELLO. The `protocolVersion` field of HELLO keeps the value `1` for layout compatibility and receivers ignore it.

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

### `0x09` ADDRESSES (phone to Mac)

The phone's current addresses, sent after HELLO and whenever they change.

| Field | Size |
|---|---|
| port | 2 bytes |
| count | 1 byte |
| entries | `count` times: family 1 byte (`4` or `6`), then 4 or 16 address bytes |

### `0x0A` DEVICE_NAME (phone to Mac)

The payload is the phone's display name in UTF-8.

### `0x0B` POINTER_DELTA (phone to Mac)

Relative pointer movement from the trackpad mode (a Fold held half open like a laptop, the lower half used as a trackpad). Units are quarter density independent pixels (1/4 dp) of finger travel; the Mac applies its own acceleration and moves the cursor across all displays.

| Field | Size |
|---|---|
| deltaX | 2 bytes, signed, positive moves right |
| deltaY | 2 bytes, signed, positive moves down |

### `0x0C` CURSOR_BUTTON (phone to Mac)

A button action at the current cursor position. The Mac derives double clicks from timing, as for POINTER.

| Field | Size |
|---|---|
| action | 1 byte: `1` PRIMARY_DOWN, `2` PRIMARY_UP, `3` SECONDARY_CLICK |

### `0x0D` CURSOR_SCROLL (phone to Mac)

A two finger scroll step at the current cursor position.

| Field | Size |
|---|---|
| deltaX | 4 bytes, signed, 1/4 dp, positive moves content right |
| deltaY | 4 bytes, signed, 1/4 dp, positive moves content down |

### `0x0E` NAVIGATE (phone to Mac)

A quick horizontal two finger flick, on the stream or on the trackpad. Like a Mac trackpad, flicking toward the right goes back. The Mac sends the app's back or forward shortcut (command left bracket or command right bracket).

| Field | Size |
|---|---|
| direction | 1 byte: `1` BACK, `2` FORWARD |

### `0x10` STREAM_START (Mac to phone)

Sent before the first frame of a stream and again whenever the stream size changes. The phone (re)configures its decoder. The stream size may have a different aspect ratio than the phone's screen (mirror mode); the phone then fits it inside the screen with black bars and maps input to the content area.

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
| `auth_hello.hex` | AUTH_HELLO with the handshake.json values |
| `auth_challenge.hex` | AUTH_CHALLENGE with the handshake.json values |
| `auth_proof.hex` | AUTH_PROOF with the handshake.json values |
| `auth_rejected.hex` | AUTH_REJECTED, bad proof |
| `addresses.hex` | ADDRESSES, port 7420, `192.168.0.10` and `fd7a:115c:a1e0::1` |
| `device_name.hex` | DEVICE_NAME, `Galaxy Z Fold8` |
| `sealed_stream_start.hex` | SEALED, Mac to phone, counter 0, inner `stream_start.hex` |
| `pointer_delta.hex` | POINTER_DELTA, deltaX -10, deltaY 40 |
| `cursor_button.hex` | CURSOR_BUTTON, PRIMARY_DOWN |
| `cursor_scroll.hex` | CURSOR_SCROLL, deltaX 0, deltaY -80 |
| `navigate.hex` | NAVIGATE, BACK |
| `sealed_keyframe_request.hex` | SEALED, phone to Mac, counter 7, inner `keyframe_request.hex` |
