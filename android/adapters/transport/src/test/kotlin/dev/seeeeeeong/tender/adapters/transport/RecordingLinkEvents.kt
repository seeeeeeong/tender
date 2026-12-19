package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.StreamFormat
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

class RecordingLinkEvents : MacLinkEvents {
    sealed interface Event {
        data object Connected : Event
        data class StreamStart(val format: StreamFormat) : Event
        data class Frame(val frame: EncodedFrame) : Event
        data object Disconnected : Event
    }

    private val events = LinkedBlockingQueue<Event>()

    override fun onConnected() {
        events += Event.Connected
    }

    override fun onStreamStart(format: StreamFormat) {
        events += Event.StreamStart(format)
    }

    override fun onFrame(frame: EncodedFrame) {
        events += Event.Frame(frame)
    }

    override fun onDisconnected() {
        events += Event.Disconnected
    }

    fun next(timeoutMillis: Long = 3000): Event? = events.poll(timeoutMillis, TimeUnit.MILLISECONDS)

    fun nothingWithin(timeoutMillis: Long): Boolean = events.poll(timeoutMillis, TimeUnit.MILLISECONDS) == null
}
