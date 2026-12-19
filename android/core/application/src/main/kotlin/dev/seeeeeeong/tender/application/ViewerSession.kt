package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.FrameDecoderEvents
import dev.seeeeeeong.tender.domain.FrameDecoderPort
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.MacLinkPort
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat

class ViewerSession(
    private val link: MacLinkPort,
    private val decoder: FrameDecoderPort,
    clock: ClockPort,
    private val stateListener: ViewerStateListener,
    private val deviceName: String,
) {
    private val lock = Any()
    private var screen: ScreenSize? = null
    private var reportedScreen: ScreenSize? = null
    private var addresses: List<NetworkAddress> = emptyList()
    private var reportedAddresses: List<NetworkAddress>? = null
    private var connected = false
    private var streamFormat: StreamFormat? = null
    private val keyframeRequests = KeyframeRequestThrottle(clock, lock, KEYFRAME_REQUEST_INTERVAL_MILLIS) {
        if (connected && streamFormat != null) link.sendKeyframeRequest()
    }

    fun start() {
        stateListener.onViewerStateChanged(ViewerState.Listening)
        decoder.bind(decoderEvents)
        link.open(linkEvents)
    }

    fun stop() {
        link.close()
        synchronized(lock) {
            endConnection()
        }
    }

    fun updateScreen(newScreen: ScreenSize) {
        synchronized(lock) {
            screen = newScreen
            if (connected) reportScreen(newScreen)
        }
    }

    fun updateAddresses(newAddresses: List<NetworkAddress>) {
        synchronized(lock) {
            addresses = newAddresses
            if (connected && reportedScreen != null) reportAddresses()
        }
    }

    fun sendInput(event: InputEvent) {
        synchronized(lock) {
            if (connected && streamFormat != null) link.sendInput(event)
        }
    }

    private val linkEvents = object : MacLinkEvents {
        override fun onConnected() {
            synchronized(lock) {
                endConnection()
                connected = true
                stateListener.onViewerStateChanged(ViewerState.Connected)
                screen?.let(::reportScreen)
            }
        }

        override fun onStreamStart(format: StreamFormat) {
            synchronized(lock) {
                if (!connected) return
                streamFormat = format
                decoder.configure(format)
                stateListener.onViewerStateChanged(ViewerState.Streaming(format))
            }
        }

        override fun onFrame(frame: EncodedFrame) {
            synchronized(lock) {
                if (streamFormat != null) decoder.decode(frame)
            }
        }

        override fun onDisconnected() {
            synchronized(lock) {
                endConnection()
                stateListener.onViewerStateChanged(ViewerState.Listening)
            }
        }
    }

    private val decoderEvents = object : FrameDecoderEvents {
        override fun onFrameRendered(presentationTimeMicros: Long) {
            synchronized(lock) {
                if (connected && streamFormat != null) link.sendFrameRendered(presentationTimeMicros)
            }
        }

        override fun onKeyframeNeeded() {
            synchronized(lock) {
                if (connected && streamFormat != null) keyframeRequests.request()
            }
        }
    }

    private fun reportScreen(current: ScreenSize) {
        when (reportedScreen) {
            null -> introduce(current)
            current -> return
            else -> link.sendScreenChanged(current)
        }
        reportedScreen = current
    }

    private fun introduce(current: ScreenSize) {
        link.sendHello(current)
        link.sendDeviceName(deviceName)
        reportAddresses()
    }

    private fun reportAddresses() {
        if (addresses == reportedAddresses) return
        link.sendAddresses(addresses)
        reportedAddresses = addresses
    }

    private fun endConnection() {
        connected = false
        reportedScreen = null
        reportedAddresses = null
        keyframeRequests.reset()
        decoder.release()
        streamFormat = null
    }

    private companion object {
        const val KEYFRAME_REQUEST_INTERVAL_MILLIS = 1000L
    }
}
