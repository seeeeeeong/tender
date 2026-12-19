package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.FrameDecoderEvents
import dev.seeeeeeong.tender.domain.FrameDecoderPort
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.MacLinkPort
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingStorePort
import dev.seeeeeeong.tender.domain.ScheduledTask
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.domain.StreamZoom
import dev.seeeeeeong.tender.domain.TrackpadSettingPort

class FakeMacLink : MacLinkPort {
    sealed interface Sent {
        data class Hello(val screen: ScreenSize) : Sent
        data class ScreenChanged(val screen: ScreenSize) : Sent
        data class DeviceName(val name: String) : Sent
        data class Addresses(val addresses: List<NetworkAddress>) : Sent
        data class FrameRendered(val presentationTimeMicros: Long) : Sent
        data object KeyframeRequest : Sent
        data class Input(val event: InputEvent) : Sent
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

    override fun sendDeviceName(name: String) {
        sent += Sent.DeviceName(name)
    }

    override fun sendAddresses(addresses: List<NetworkAddress>) {
        sent += Sent.Addresses(addresses)
    }

    override fun sendFrameRendered(presentationTimeMicros: Long) {
        sent += Sent.FrameRendered(presentationTimeMicros)
    }

    override fun sendKeyframeRequest() {
        sent += Sent.KeyframeRequest
    }

    override fun sendInput(event: InputEvent) {
        sent += Sent.Input(event)
    }
}

class FakeFrameDecoder : FrameDecoderPort {
    sealed interface Call {
        data class Configure(val format: StreamFormat) : Call
        data class Decode(val frame: EncodedFrame) : Call
        data object Release : Call
    }

    var events: FrameDecoderEvents? = null
    val calls = mutableListOf<Call>()

    override fun bind(events: FrameDecoderEvents) {
        this.events = events
    }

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

class FakeClock : ClockPort {
    private class Pending(val dueAtMillis: Long, val action: () -> Unit, var cancelled: Boolean = false)

    private val pending = mutableListOf<Pending>()
    private var now = 0L

    val scheduledCount: Int get() = pending.count { !it.cancelled }

    override fun nowMillis(): Long = now

    override fun schedule(delayMillis: Long, action: () -> Unit): ScheduledTask {
        val task = Pending(now + delayMillis, action)
        pending += task
        return ScheduledTask { task.cancelled = true }
    }

    fun advanceBy(millis: Long) {
        val target = now + millis
        while (true) {
            val next = pending.filter { !it.cancelled && it.dueAtMillis <= target }.minByOrNull { it.dueAtMillis } ?: break
            pending -= next
            now = next.dueAtMillis
            next.action()
        }
        pending.removeAll { it.cancelled }
        now = target
    }
}

class RecordingStateListener : ViewerStateListener {
    val states = mutableListOf<ViewerState>()

    override fun onViewerStateChanged(state: ViewerState) {
        states += state
    }
}

class RecordingInputSink : InputSink {
    val events = mutableListOf<InputEvent>()

    override fun send(event: InputEvent) {
        events += event
    }
}

class FakePairingStore(initial: List<Pairing> = emptyList()) : PairingStorePort {
    var stored: List<Pairing> = initial
    var saves = 0
    var failSaves = false

    override fun load(): List<Pairing> = stored

    override fun save(pairings: List<Pairing>) {
        if (failSaves) throw IllegalStateException("Store unavailable")
        saves++
        stored = pairings
    }
}

class FakeTrackpadSetting(var stored: Boolean) : TrackpadSettingPort {
    override fun isEnabled(): Boolean = stored

    override fun setEnabled(enabled: Boolean) {
        stored = enabled
    }
}

class RecordingZoomListener : ZoomListener {
    val zooms = mutableListOf<StreamZoom>()

    override fun onZoomChanged(zoom: StreamZoom) {
        zooms += zoom
    }
}
