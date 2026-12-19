package dev.seeeeeeong.tender.protocol

object Wire {
    const val PORT: Int = 7420
    const val PROTOCOL_VERSION: Int = 2
    const val HELLO_VERSION: Int = 1
    const val HEADER_SIZE: Int = 5
    const val MAX_PAYLOAD_LENGTH: Long = 8L * 1024 * 1024

    const val ID_SIZE: Int = 16
    const val NONCE_SIZE: Int = 32
    const val PROOF_SIZE: Int = 32
    const val KEY_SIZE: Int = 32
    const val COUNTER_SIZE: Int = 8
    const val TAG_SIZE: Int = 16

    const val TYPE_HELLO: Int = 0x01
    const val TYPE_SCREEN_CHANGED: Int = 0x02
    const val TYPE_FRAME_RENDERED: Int = 0x03
    const val TYPE_KEYFRAME_REQUEST: Int = 0x04
    const val TYPE_POINTER: Int = 0x05
    const val TYPE_SCROLL: Int = 0x06
    const val TYPE_TEXT_INPUT: Int = 0x07
    const val TYPE_KEY_INPUT: Int = 0x08
    const val TYPE_ADDRESSES: Int = 0x09
    const val TYPE_DEVICE_NAME: Int = 0x0A
    const val TYPE_POINTER_DELTA: Int = 0x0B
    const val TYPE_CURSOR_BUTTON: Int = 0x0C
    const val TYPE_CURSOR_SCROLL: Int = 0x0D
    const val TYPE_NAVIGATE: Int = 0x0E
    const val TYPE_STREAM_START: Int = 0x10
    const val TYPE_VIDEO_FRAME: Int = 0x11
    const val TYPE_AUTH_HELLO: Int = 0x20
    const val TYPE_AUTH_CHALLENGE: Int = 0x21
    const val TYPE_AUTH_PROOF: Int = 0x22
    const val TYPE_AUTH_REJECTED: Int = 0x23
    const val TYPE_SEALED: Int = 0x30
}
