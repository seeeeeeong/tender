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
            PayloadParser.parse(type, ByteBuffer.wrap(buffer, start + Wire.HEADER_SIZE, payloadLength.toInt()))
                ?.let(messages::add)
            start += frameLength
        }
        if (start == end) {
            start = 0
            end = 0
        }
        return messages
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

    companion object {
        private const val INITIAL_CAPACITY = 64 * 1024

        fun decodeExactly(bytes: ByteArray): Message? {
            if (bytes.size < Wire.HEADER_SIZE) throw ProtocolException("Message of ${bytes.size} bytes has no complete header")
            val payloadLength = ByteBuffer.wrap(bytes, 1, 4).int.toLong() and 0xFFFFFFFFL
            if (payloadLength != (bytes.size - Wire.HEADER_SIZE).toLong()) {
                throw ProtocolException("Message declares $payloadLength payload bytes but holds ${bytes.size - Wire.HEADER_SIZE}")
            }
            val type = bytes[0].toInt() and 0xFF
            return PayloadParser.parse(type, ByteBuffer.wrap(bytes, Wire.HEADER_SIZE, bytes.size - Wire.HEADER_SIZE))
        }
    }
}
