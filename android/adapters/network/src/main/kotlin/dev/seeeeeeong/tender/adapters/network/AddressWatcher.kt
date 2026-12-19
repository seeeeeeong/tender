package dev.seeeeeeong.tender.adapters.network

import android.content.Context
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Handler
import android.os.Looper
import dev.seeeeeeong.tender.domain.NetworkAddress

class AddressWatcher(context: Context, private val onChanged: (List<NetworkAddress>) -> Unit) {
    private val connectivity = context.applicationContext.getSystemService(ConnectivityManager::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private var latest: List<NetworkAddress> = emptyList()
    private var watching = false

    private val check = Runnable {
        val current = LocalAddresses.current()
        if (current != latest) {
            latest = current
            onChanged(current)
        }
    }

    private val poll = object : Runnable {
        override fun run() {
            check.run()
            handler.postDelayed(this, POLL_INTERVAL_MILLIS)
        }
    }

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) = scheduleCheck()

        override fun onLost(network: Network) = scheduleCheck()

        override fun onLinkPropertiesChanged(network: Network, linkProperties: LinkProperties) = scheduleCheck()
    }

    val addresses: List<NetworkAddress> get() = latest

    fun start(): List<NetworkAddress> {
        if (watching) return latest
        watching = true
        latest = LocalAddresses.current()
        handler.postDelayed(poll, POLL_INTERVAL_MILLIS)
        quietly {
            connectivity?.registerNetworkCallback(
                NetworkRequest.Builder().removeCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN).build(),
                callback,
                handler,
            )
        }
        return latest
    }

    fun stop() {
        if (!watching) return
        watching = false
        handler.removeCallbacks(poll)
        handler.removeCallbacks(check)
        quietly { connectivity?.unregisterNetworkCallback(callback) }
    }

    private fun scheduleCheck() {
        handler.removeCallbacks(check)
        handler.postDelayed(check, SETTLE_DELAY_MILLIS)
    }

    private companion object {
        const val POLL_INTERVAL_MILLIS = 5000L
        const val SETTLE_DELAY_MILLIS = 500L
    }
}
