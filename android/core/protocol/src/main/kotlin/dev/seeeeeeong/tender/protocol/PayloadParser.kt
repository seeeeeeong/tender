package dev.seeeeeeong.tender.protocol

import java.nio.ByteBuffer

internal object PayloadParser {
    fun parse(type: Int, payload: ByteBuffer): Message? = when (type) {
        Wire.TYPE_HELLO -> payload.requireLength(type, 13) {
            Message.Hello(
                protocolVersion = unsignedByte(),
                widthPixels = int,
                heightPixels = int,
                densityDpi = int,
            )
        }
        Wire.TYPE_SCREEN_CHANGED -> payload.requireLength(type, 12) {
            Message.ScreenChanged(widthPixels = int, heightPixels = int, densityDpi = int)
        }
        Wire.TYPE_FRAME_RENDERED -> payload.requireLength(type, 8) {
            Message.FrameRendered(presentationTimeMicros = long)
        }
        Wire.TYPE_KEYFRAME_REQUEST -> payload.requireLength(type, 0) {
            Message.KeyframeRequest
        }
        Wire.TYPE_POINTER -> payload.requireLength(type, 5) {
            Message.Pointer(action = unsignedByte(), x = unsignedShort(), y = unsignedShort())
        }
        Wire.TYPE_SCROLL -> payload.requireLength(type, 12) {
            Message.Scroll(x = unsignedShort(), y = unsignedShort(), deltaX = int, deltaY = int)
        }
        Wire.TYPE_TEXT_INPUT -> Message.TextInput(payload.utf8())
        Wire.TYPE_KEY_INPUT -> payload.requireLength(type, 2) {
            Message.KeyInput(key = unsignedByte(), modifiers = unsignedByte())
        }
        Wire.TYPE_ADDRESSES -> payload.requireMinimumLength(type, 3) { addresses(type) }
        Wire.TYPE_DEVICE_NAME -> Message.DeviceName(payload.utf8())
        Wire.TYPE_POINTER_DELTA -> payload.requireLength(type, 4) {
            Message.PointerDelta(deltaX = short.toInt(), deltaY = short.toInt())
        }
        Wire.TYPE_CURSOR_BUTTON -> payload.requireLength(type, 1) {
            Message.CursorButton(action = unsignedByte())
        }
        Wire.TYPE_CURSOR_SCROLL -> payload.requireLength(type, 8) {
            Message.CursorScroll(deltaX = int, deltaY = int)
        }
        Wire.TYPE_NAVIGATE -> payload.requireLength(type, 1) {
            Message.Navigate(direction = unsignedByte())
        }
        Wire.TYPE_STREAM_START -> payload.requireLength(type, 8) {
            Message.StreamStart(widthPixels = int, heightPixels = int)
        }
        Wire.TYPE_VIDEO_FRAME -> payload.requireMinimumLength(type, 9) {
            val flags = unsignedByte()
            val presentationTimeMicros = long
            Message.VideoFrame(flags, presentationTimeMicros, bytes(remaining()))
        }
        Wire.TYPE_AUTH_HELLO -> payload.requireLength(type, 1 + Wire.ID_SIZE + Wire.NONCE_SIZE) {
            Message.AuthHello(
                protocolVersion = unsignedByte(),
                macId = bytes(Wire.ID_SIZE),
                macNonce = bytes(Wire.NONCE_SIZE),
            )
        }
        Wire.TYPE_AUTH_CHALLENGE -> payload.requireLength(type, Wire.ID_SIZE + Wire.NONCE_SIZE + Wire.PROOF_SIZE) {
            Message.AuthChallenge(
                deviceId = bytes(Wire.ID_SIZE),
                phoneNonce = bytes(Wire.NONCE_SIZE),
                phoneProof = bytes(Wire.PROOF_SIZE),
            )
        }
        Wire.TYPE_AUTH_PROOF -> payload.requireLength(type, Wire.PROOF_SIZE) {
            Message.AuthProof(macProof = bytes(Wire.PROOF_SIZE))
        }
        Wire.TYPE_AUTH_REJECTED -> payload.requireLength(type, 1) {
            Message.AuthRejected(reason = unsignedByte())
        }
        Wire.TYPE_SEALED -> payload.requireMinimumLength(type, Wire.COUNTER_SIZE + Wire.TAG_SIZE) {
            val counter = long
            Message.Sealed(counter, bytes(remaining()))
        }
        else -> null
    }

    private fun ByteBuffer.addresses(type: Int): Message.Addresses {
        val port = unsignedShort()
        val count = unsignedByte()
        val addresses = List(count) {
            val size = when (val family = if (hasRemaining()) unsignedByte() else -1) {
                Message.Addresses.FAMILY_IPV4 -> Message.Addresses.IPV4_SIZE
                Message.Addresses.FAMILY_IPV6 -> Message.Addresses.IPV6_SIZE
                else -> throw ProtocolException("Message 0x%02x has unknown address family $family".format(type))
            }
            if (remaining() < size) throw ProtocolException("Message 0x%02x ends inside an address".format(type))
            bytes(size)
        }
        if (hasRemaining()) throw ProtocolException("Message 0x%02x has ${remaining()} trailing bytes".format(type))
        return Message.Addresses(port, addresses)
    }

    private fun ByteBuffer.utf8(): String = String(array(), arrayOffset() + position(), remaining(), Charsets.UTF_8)

    private fun ByteBuffer.bytes(count: Int): ByteArray = ByteArray(count).also(::get)

    private fun ByteBuffer.unsignedByte(): Int = get().toInt() and 0xFF

    private fun ByteBuffer.unsignedShort(): Int = short.toInt() and 0xFFFF

    private inline fun <T> ByteBuffer.requireLength(type: Int, length: Int, read: ByteBuffer.() -> T): T {
        if (remaining() != length) {
            throw ProtocolException("Message 0x%02x expects $length payload bytes, got ${remaining()}".format(type))
        }
        return read()
    }

    private inline fun <T> ByteBuffer.requireMinimumLength(type: Int, length: Int, read: ByteBuffer.() -> T): T {
        if (remaining() < length) {
            throw ProtocolException("Message 0x%02x expects at least $length payload bytes, got ${remaining()}".format(type))
        }
        return read()
    }
}
