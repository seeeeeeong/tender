package dev.seeeeeeong.tender

import android.content.Context
import android.net.wifi.WifiManager
import android.view.ViewConfiguration
import dev.seeeeeeong.tender.adapters.decoder.MediaCodecFrameDecoder
import dev.seeeeeeong.tender.adapters.network.AddressWatcher
import dev.seeeeeeong.tender.adapters.network.NsdAdvertiser
import dev.seeeeeeong.tender.adapters.pairing.KeystorePairingStore
import dev.seeeeeeong.tender.adapters.pairing.PreferencesDeviceIdentity
import dev.seeeeeeong.tender.adapters.posture.PreferencesTrackpadSetting
import dev.seeeeeeong.tender.adapters.transport.LowLatencyWifiLock
import dev.seeeeeeong.tender.adapters.transport.TcpMacLink
import dev.seeeeeeong.tender.application.InputSink
import dev.seeeeeeong.tender.application.KeyboardInput
import dev.seeeeeeong.tender.application.PairingRegistry
import dev.seeeeeeong.tender.application.TouchGestureInterpreter
import dev.seeeeeeong.tender.application.TrackpadInterpreter
import dev.seeeeeeong.tender.application.TrackpadMode
import dev.seeeeeeong.tender.application.ViewerSession
import dev.seeeeeeong.tender.application.ViewerStateListener
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing
import java.io.File

class ViewerComposition(
    context: Context,
    stateListener: ViewerStateListener,
    private val onAddressesChanged: (List<NetworkAddress>) -> Unit,
) {
    private val deviceId = PreferencesDeviceIdentity(context).deviceId()
    val deviceName: String = DeviceNames.current(context)
    private val pairings = PairingRegistry(KeystorePairingStore(File(context.noBackupFilesDir, PAIRINGS_FILE)))
    private val link = TcpMacLink(deviceId = deviceId, pairings = pairings, port = PORT, wifiLock = wifiLock(context))
    val decoder = MediaCodecFrameDecoder()
    private val clock = ElapsedRealtimeClock()
    val session = ViewerSession(
        link = link,
        decoder = decoder,
        clock = clock,
        stateListener = stateListener,
        deviceName = deviceName,
    )
    private val input = InputSink(session::sendInput)
    val gestures = TouchGestureInterpreter(
        clock = clock,
        sink = input,
        touchSlopPixels = ViewConfiguration.get(context).scaledTouchSlop.toFloat(),
        longPressTimeoutMillis = LONG_PRESS_TIMEOUT_MILLIS,
    )
    val trackpadMode = TrackpadMode(PreferencesTrackpadSetting(context))
    val trackpad = TrackpadInterpreter(
        clock = clock,
        sink = input,
        pixelsPerDp = context.resources.displayMetrics.density,
        touchSlopDp = ViewConfiguration.get(context).scaledTouchSlop / context.resources.displayMetrics.density,
        tapTimeoutMillis = TAP_TIMEOUT_MILLIS,
        tapDragWindowMillis = TAP_DRAG_WINDOW_MILLIS,
        coalesceIntervalMillis = POINTER_COALESCE_INTERVAL_MILLIS,
    )
    val keyboard = KeyboardInput(input)
    val keys = KeyEventForwarder(keyboard)
    private val advertiser = NsdAdvertiser(context, deviceId, deviceName, PORT)
    private val addressWatcher = AddressWatcher(context) { addresses ->
        session.updateAddresses(addresses)
        advertiser.refresh()
        onAddressesChanged(addresses)
    }

    val addresses: List<NetworkAddress> get() = addressWatcher.addresses

    fun start() {
        session.updateAddresses(addressWatcher.start())
        session.start()
    }

    fun enterForeground() {
        advertiser.start()
    }

    fun leaveForeground() {
        advertiser.stop()
    }

    fun pairings(): List<Pairing> = pairings.pairings()

    fun pair(uri: String): Pairing? = pairings.pair(uri)

    fun forget(pairing: Pairing) {
        pairings.forget(pairing.macId)
        link.disconnect(pairing.macId)
    }

    fun shutdown() {
        advertiser.stop()
        addressWatcher.stop()
        gestures.updateViewport(null)
        trackpad.reset()
        session.stop()
        decoder.shutdown()
        clock.shutdown()
    }

    private fun wifiLock(context: Context): LowLatencyWifiLock? =
        context.applicationContext.getSystemService(WifiManager::class.java)?.let(::LowLatencyWifiLock)

    companion object {
        const val PORT: Int = 7420
        private const val LONG_PRESS_TIMEOUT_MILLIS = 500L
        private const val TAP_TIMEOUT_MILLIS = 200L
        private const val TAP_DRAG_WINDOW_MILLIS = 250L
        private const val POINTER_COALESCE_INTERVAL_MILLIS = 8L
        private const val PAIRINGS_FILE = "pairings.bin"
    }
}
