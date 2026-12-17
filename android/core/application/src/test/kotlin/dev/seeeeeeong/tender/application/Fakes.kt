package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.FrameDecoderPort
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.MacLinkPort
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat

class FakeMacLink : MacLinkPort {
    sealed interface Sent {
        data class Hello(val screen: ScreenSize) : Sent
        data class ScreenChanged(val screen: ScreenSize) : Sent
    }

    var events: MacLinkEvents? = null
    var closed = false
    val sent = mutableListOf<Sent>()

    override fun open(events: MacLinkEvents) {
        this.events = events
    }

    override fun close() {
        closed = true
    }

    override fun sendHello(screen: ScreenSize) {
        sent += Sent.Hello(screen)
    }

    override fun sendScreenChanged(screen: ScreenSize) {
        sent += Sent.ScreenChanged(screen)
    }
}

class FakeFrameDecoder : FrameDecoderPort {
    sealed interface Call {
        data class Configure(val format: StreamFormat) : Call
        data class Decode(val frame: EncodedFrame) : Call
        data object Release : Call
    }

    val calls = mutableListOf<Call>()

    override fun configure(format: StreamFormat) {
        calls += Call.Configure(format)
    }

    override fun decode(frame: EncodedFrame) {
        calls += Call.Decode(frame)
    }

    override fun release() {
        calls += Call.Release
    }
}

class RecordingStateListener : ViewerStateListener {
    val states = mutableListOf<ViewerState>()

    override fun onViewerStateChanged(state: ViewerState) {
        states += state
    }
}
