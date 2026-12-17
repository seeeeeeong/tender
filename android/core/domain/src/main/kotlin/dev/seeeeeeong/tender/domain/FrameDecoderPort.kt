package dev.seeeeeeong.tender.domain

interface FrameDecoderPort {
    fun bind(events: FrameDecoderEvents)
    fun configure(format: StreamFormat)
    fun decode(frame: EncodedFrame)
    fun release()
}

interface FrameDecoderEvents {
    fun onFrameRendered(presentationTimeMicros: Long)
    fun onKeyframeNeeded()
}
