package dev.seeeeeeong.tender.protocol

object Wire {
    const val PORT: Int = 7420
    const val PROTOCOL_VERSION: Int = 1
    const val HEADER_SIZE: Int = 5
    const val MAX_PAYLOAD_LENGTH: Long = 8L * 1024 * 1024

    const val TYPE_HELLO: Int = 0x01
    const val TYPE_SCREEN_CHANGED: Int = 0x02
    const val TYPE_FRAME_RENDERED: Int = 0x03
    const val TYPE_KEYFRAME_REQUEST: Int = 0x04
    const val TYPE_POINTER: Int = 0x05
    const val TYPE_SCROLL: Int = 0x06
    const val TYPE_TEXT_INPUT: Int = 0x07
    const val TYPE_KEY_INPUT: Int = 0x08
    const val TYPE_STREAM_START: Int = 0x10
    const val TYPE_VIDEO_FRAME: Int = 0x11
}
