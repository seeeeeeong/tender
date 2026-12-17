package dev.seeeeeeong.tender.adapters.transport

import android.net.wifi.WifiManager

class LowLatencyWifiLock(wifiManager: WifiManager) {
    private val lock = wifiManager.createWifiLock(WifiManager.WIFI_MODE_FULL_LOW_LATENCY, "tender:link").apply {
        setReferenceCounted(false)
    }

    fun acquire() {
        quietly { lock.acquire() }
    }

    fun release() {
        quietly { if (lock.isHeld) lock.release() }
    }
}
