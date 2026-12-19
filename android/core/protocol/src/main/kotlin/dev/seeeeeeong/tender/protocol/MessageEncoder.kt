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
        is Message.Addresses -> frame(Wire.TYPE_ADDRESSES, 3 + message.addresses.sumOf { 1 + it.size }) {
            putShort(message.port.toShort())
            put(message.addresses.size.toByte())
            message.addresses.forEach { address ->
                val family = if (address.size == Message.Addresses.IPV4_SIZE) {
                    Message.Addresses.FAMILY_IPV4
                } else {
                    Message.Addresses.FAMILY_IPV6
                }
                put(family.toByte())
                put(address)
            }
        }
        is Message.DeviceName -> {
            val name = message.name.encodeToByteArray()
            frame(Wire.TYPE_DEVICE_NAME, name.size) { put(name) }
        }
        is Message.PointerDelta -> frame(Wire.TYPE_POINTER_DELTA, 4) {
            putShort(message.deltaX.toShort())
            putShort(message.deltaY.toShort())
        }
        is Message.CursorButton -> frame(Wire.TYPE_CURSOR_BUTTON, 1) {
            put(message.action.toByte())
        }
        is Message.CursorScroll -> frame(Wire.TYPE_CURSOR_SCROLL, 8) {
            putInt(message.deltaX)
            putInt(message.deltaY)
        }
        is Message.Navigate -> frame(Wire.TYPE_NAVIGATE, 1) {
            put(message.direction.toByte())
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
        is Message.AuthHello -> frame(Wire.TYPE_AUTH_HELLO, 1 + Wire.ID_SIZE + Wire.NONCE_SIZE) {
            put(message.protocolVersion.toByte())
            put(message.macId)
            put(message.macNonce)
        }
        is Message.AuthChallenge -> frame(Wire.TYPE_AUTH_CHALLENGE, Wire.ID_SIZE + Wire.NONCE_SIZE + Wire.PROOF_SIZE) {
            put(message.deviceId)
            put(message.phoneNonce)
            put(message.phoneProof)
        }
        is Message.AuthProof -> frame(Wire.TYPE_AUTH_PROOF, Wire.PROOF_SIZE) {
            put(message.macProof)
        }
        is Message.AuthRejected -> frame(Wire.TYPE_AUTH_REJECTED, 1) {
            put(message.reason.toByte())
        }
        is Message.Sealed -> frame(Wire.TYPE_SEALED, Wire.COUNTER_SIZE + message.box.size) {
            putLong(message.counter)
            put(message.box)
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
