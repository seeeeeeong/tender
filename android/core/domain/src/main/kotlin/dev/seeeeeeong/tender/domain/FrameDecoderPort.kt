package dev.seeeeeeong.tender.domain

interface FrameDecoderPort {
    fun configure(format: StreamFormat)
    fun decode(frame: EncodedFrame)
    fun release()
}
