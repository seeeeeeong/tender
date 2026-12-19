package dev.seeeeeeong.tender

import android.content.Context
import android.net.wifi.WifiManager
import android.view.ViewConfiguration
import dev.seeeeeeong.tender.adapters.decoder.MediaCodecFrameDecoder
import dev.seeeeeeong.tender.adapters.transport.LowLatencyWifiLock
import dev.seeeeeeong.tender.adapters.transport.TcpMacLink
import dev.seeeeeeong.tender.application.InputSink
import dev.seeeeeeong.tender.application.KeyboardInput
import dev.seeeeeeong.tender.application.TouchGestureInterpreter
import dev.seeeeeeong.tender.application.ViewerSession
import dev.seeeeeeong.tender.application.ViewerStateListener

class ViewerComposition(context: Context, stateListener: ViewerStateListener) {
    val decoder = MediaCodecFrameDecoder()
    private val clock = ElapsedRealtimeClock()
    val session = ViewerSession(
        link = TcpMacLink(port = PORT, wifiLock = wifiLock(context)),
        decoder = decoder,
        clock = clock,
        stateListener = stateListener,
    )
    private val input = InputSink(session::sendInput)
    val gestures = TouchGestureInterpreter(
        clock = clock,
        sink = input,
        touchSlopPixels = ViewConfiguration.get(context).scaledTouchSlop.toFloat(),
        longPressTimeoutMillis = LONG_PRESS_TIMEOUT_MILLIS,
    )
    val keyboard = KeyboardInput(input)
    val keys = KeyEventForwarder(keyboard)

    fun shutdown() {
        gestures.updateViewport(null)
        session.stop()
        decoder.shutdown()
        clock.shutdown()
    }

    private fun wifiLock(context: Context): LowLatencyWifiLock? =
        context.applicationContext.getSystemService(WifiManager::class.java)?.let(::LowLatencyWifiLock)

    companion object {
        const val PORT: Int = 7420
        private const val LONG_PRESS_TIMEOUT_MILLIS = 500L
    }
}
