package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.FrameDecoderPort
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.MacLinkPort
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat

class ViewerSession(
    private val link: MacLinkPort,
    private val decoder: FrameDecoderPort,
    private val stateListener: ViewerStateListener,
) : MacLinkEvents {
    private val lock = Any()
    private var screen: ScreenSize? = null
    private var reportedScreen: ScreenSize? = null
    private var connected = false
    private var streamFormat: StreamFormat? = null

    fun start() {
        stateListener.onViewerStateChanged(ViewerState.Listening)
        link.open(this)
    }

    fun stop() {
        link.close()
        synchronized(lock) {
            connected = false
            reportedScreen = null
            releaseStream()
        }
    }

    fun updateScreen(newScreen: ScreenSize) {
        synchronized(lock) {
            screen = newScreen
            if (connected) reportScreen(newScreen)
        }
    }

    override fun onConnected() {
        synchronized(lock) {
            connected = true
            reportedScreen = null
            releaseStream()
            stateListener.onViewerStateChanged(ViewerState.Connected)
            screen?.let(::reportScreen)
        }
    }

    override fun onStreamStart(format: StreamFormat) {
        synchronized(lock) {
            if (!connected) return
            decoder.configure(format)
            streamFormat = format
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
            connected = false
            reportedScreen = null
            releaseStream()
            stateListener.onViewerStateChanged(ViewerState.Listening)
        }
    }

    private fun reportScreen(current: ScreenSize) {
        when (reportedScreen) {
            null -> link.sendHello(current)
            current -> return
            else -> link.sendScreenChanged(current)
        }
        reportedScreen = current
    }

    private fun releaseStream() {
        decoder.release()
        streamFormat = null
    }
}
