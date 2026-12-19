package dev.seeeeeeong.tender.adapters.network

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.util.Log
import dev.seeeeeeong.tender.domain.DeviceId
import dev.seeeeeeong.tender.protocol.Wire

class NsdAdvertiser(
    context: Context,
    private val deviceId: DeviceId,
    serviceName: String,
    private val port: Int = Wire.PORT,
) {
    private val nsd = context.applicationContext.getSystemService(NsdManager::class.java)
    private val serviceName = serviceName.ifBlank { DEFAULT_NAME }.take(MAX_NAME_LENGTH)
    private var registration: Registration? = null

    fun start() {
        if (registration == null) register()
    }

    fun stop() {
        registration?.let(::unregister)
        registration = null
    }

    fun refresh() {
        if (registration == null) return
        stop()
        register()
    }

    private fun register() {
        val manager = nsd ?: return
        val service = NsdServiceInfo().apply {
            serviceName = this@NsdAdvertiser.serviceName
            serviceType = SERVICE_TYPE
            port = this@NsdAdvertiser.port
            setAttribute(ATTRIBUTE_ID, deviceId.hex)
            setAttribute(ATTRIBUTE_VERSION, Wire.PROTOCOL_VERSION.toString())
        }
        val next = Registration()
        registration = next
        try {
            manager.registerService(service, NsdManager.PROTOCOL_DNS_SD, next)
        } catch (error: RuntimeException) {
            Log.w(TAG, "Cannot advertise $SERVICE_TYPE", error)
        }
    }

    private fun unregister(target: Registration) {
        quietly { nsd?.unregisterService(target) }
    }

    private class Registration : NsdManager.RegistrationListener {
        override fun onServiceRegistered(serviceInfo: NsdServiceInfo) {
            Log.i(TAG, "Advertising ${serviceInfo.serviceName} as $SERVICE_TYPE")
        }

        override fun onRegistrationFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {
            Log.w(TAG, "Advertising ${serviceInfo.serviceName} failed with $errorCode")
        }

        override fun onServiceUnregistered(serviceInfo: NsdServiceInfo) {
            Log.i(TAG, "Stopped advertising ${serviceInfo.serviceName}")
        }

        override fun onUnregistrationFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {
            Log.w(TAG, "Stopping ${serviceInfo.serviceName} failed with $errorCode")
        }
    }

    private companion object {
        const val TAG = "TenderDiscovery"
        const val SERVICE_TYPE = "_tender._tcp"
        const val ATTRIBUTE_ID = "id"
        const val ATTRIBUTE_VERSION = "v"
        const val DEFAULT_NAME = "Tender"
        const val MAX_NAME_LENGTH = 63
    }
}
