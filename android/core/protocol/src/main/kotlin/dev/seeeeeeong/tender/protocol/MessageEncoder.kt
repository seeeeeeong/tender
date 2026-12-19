package dev.seeeeeeong.tender.protocol

import java.nio.ByteBuffer

object MessageEncoder {
    fun encode(message: Message): ByteArray = when (message) {
        is Message.Hello -> frame(Wire.TYPE_HELLO, 13) {
            put(message.protocolVersion.toByte())
            putInt(message.widthPixels)
            putInt(message.heightPixels)
            putInt(message.densityDpi)
        }
        is Message.ScreenChanged -> frame(Wire.TYPE_SCREEN_CHANGED, 12) {
            putInt(message.widthPixels)
            putInt(message.heightPixels)
            putInt(message.densityDpi)
        }
        is Message.FrameRendered -> frame(Wire.TYPE_FRAME_RENDERED, 8) {
            putLong(message.presentationTimeMicros)
        }
        Message.KeyframeRequest -> frame(Wire.TYPE_KEYFRAME_REQUEST, 0) {}
        is Message.Pointer -> frame(Wire.TYPE_POINTER, 5) {
            put(message.action.toByte())
            putShort(message.x.toShort())
            putShort(message.y.toShort())
        }
        is Message.Scroll -> frame(Wire.TYPE_SCROLL, 12) {
            putShort(message.x.toShort())
            putShort(message.y.toShort())
            putInt(message.deltaX)
            putInt(message.deltaY)
        }
        is Message.TextInput -> {
            val text = message.text.encodeToByteArray()
            frame(Wire.TYPE_TEXT_INPUT, text.size) { put(text) }
        }
        is Message.KeyInput -> frame(Wire.TYPE_KEY_INPUT, 2) {
            put(message.key.toByte())
            put(message.modifiers.toByte())
        }
        is Message.StreamStart -> frame(Wire.TYPE_STREAM_START, 8) {
            putInt(message.widthPixels)
            putInt(message.heightPixels)
        }
        is Message.VideoFrame -> frame(Wire.TYPE_VIDEO_FRAME, 9 + message.data.size) {
            put(message.flags.toByte())
            putLong(message.presentationTimeMicros)
            put(message.data)
        }
    }

    private inline fun frame(type: Int, payloadLength: Int, writePayload: ByteBuffer.() -> Unit): ByteArray {
        val buffer = ByteBuffer.allocate(Wire.HEADER_SIZE + payloadLength)
        buffer.put(type.toByte())
        buffer.putInt(payloadLength)
        buffer.writePayload()
        check(!buffer.hasRemaining()) { "Payload shorter than declared length" }
        return buffer.array()
    }
}
