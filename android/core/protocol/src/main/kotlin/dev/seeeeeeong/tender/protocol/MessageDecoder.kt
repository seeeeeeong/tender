package dev.seeeeeeong.tender.protocol

import java.nio.ByteBuffer

class MessageDecoder {
    private var buffer = ByteArray(INITIAL_CAPACITY)
    private var start = 0
    private var end = 0

    fun feed(bytes: ByteArray, offset: Int = 0, length: Int = bytes.size - offset): List<Message> {
        append(bytes, offset, length)
        val messages = mutableListOf<Message>()
        while (true) {
            val available = end - start
            if (available < Wire.HEADER_SIZE) break
            val type = buffer[start].toInt() and 0xFF
            val payloadLength = readUnsignedInt(start + 1)
            if (payloadLength > Wire.MAX_PAYLOAD_LENGTH) {
                throw ProtocolException("Payload length $payloadLength exceeds ${Wire.MAX_PAYLOAD_LENGTH}")
            }
            val frameLength = Wire.HEADER_SIZE + payloadLength.toInt()
            if (available < frameLength) break
            parsePayload(type, ByteBuffer.wrap(buffer, start + Wire.HEADER_SIZE, payloadLength.toInt()))
                ?.let(messages::add)
            start += frameLength
        }
        if (start == end) {
            start = 0
            end = 0
        }
        return messages
    }

    private fun parsePayload(type: Int, payload: ByteBuffer): Message? = when (type) {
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
        Wire.TYPE_TEXT_INPUT -> Message.TextInput(
            String(payload.array(), payload.arrayOffset() + payload.position(), payload.remaining(), Charsets.UTF_8),
        )
        Wire.TYPE_KEY_INPUT -> payload.requireLength(type, 2) {
            Message.KeyInput(key = unsignedByte(), modifiers = unsignedByte())
        }
        Wire.TYPE_STREAM_START -> payload.requireLength(type, 8) {
            Message.StreamStart(widthPixels = int, heightPixels = int)
        }
        Wire.TYPE_VIDEO_FRAME -> payload.requireMinimumLength(type, 9) {
            val flags = unsignedByte()
            val presentationTimeMicros = long
            val data = ByteArray(remaining()).also(::get)
            Message.VideoFrame(flags, presentationTimeMicros, data)
        }
        else -> null
    }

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

    private fun append(bytes: ByteArray, offset: Int, length: Int) {
        if (length == 0) return
        if (end + length > buffer.size) {
            val pending = end - start
            if (pending + length <= buffer.size) {
                System.arraycopy(buffer, start, buffer, 0, pending)
            } else {
                val grown = ByteArray(maxOf(buffer.size * 2, pending + length))
                System.arraycopy(buffer, start, grown, 0, pending)
                buffer = grown
            }
            start = 0
            end = pending
        }
        System.arraycopy(bytes, offset, buffer, end, length)
        end += length
    }

    private fun readUnsignedInt(index: Int): Long =
        ((buffer[index].toLong() and 0xFF) shl 24) or
            ((buffer[index + 1].toLong() and 0xFF) shl 16) or
            ((buffer[index + 2].toLong() and 0xFF) shl 8) or
            (buffer[index + 3].toLong() and 0xFF)

    private companion object {
        const val INITIAL_CAPACITY = 64 * 1024
    }
}
