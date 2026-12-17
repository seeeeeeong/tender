package dev.seeeeeeong.tender

import android.content.Context
import android.net.wifi.WifiManager
import dev.seeeeeeong.tender.adapters.decoder.MediaCodecFrameDecoder
import dev.seeeeeeong.tender.adapters.transport.LowLatencyWifiLock
import dev.seeeeeeong.tender.adapters.transport.TcpMacLink
import dev.seeeeeeong.tender.application.ViewerSession
import dev.seeeeeeong.tender.application.ViewerStateListener

class ViewerComposition(context: Context, stateListener: ViewerStateListener) {
    val decoder = MediaCodecFrameDecoder()
    val session = ViewerSession(
        link = TcpMacLink(port = PORT, wifiLock = wifiLock(context)),
        decoder = decoder,
        stateListener = stateListener,
    )

    fun shutdown() {
        session.stop()
        decoder.shutdown()
    }

    private fun wifiLock(context: Context): LowLatencyWifiLock? =
        context.applicationContext.getSystemService(WifiManager::class.java)?.let(::LowLatencyWifiLock)

    companion object {
        const val PORT: Int = 7420
    }
}
