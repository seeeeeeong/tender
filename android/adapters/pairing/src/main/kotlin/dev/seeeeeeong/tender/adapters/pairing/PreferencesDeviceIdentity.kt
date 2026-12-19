package dev.seeeeeeong.tender.adapters.pairing

import android.content.Context
import dev.seeeeeeong.tender.domain.DeviceId
import java.security.SecureRandom

class PreferencesDeviceIdentity(context: Context) {
    private val preferences = context.applicationContext.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)

    @Synchronized
    fun deviceId(): DeviceId {
        preferences.getString(DEVICE_ID_KEY, null)?.let(DeviceId::fromHex)?.let { return it }
        val created = DeviceId(ByteArray(DeviceId.SIZE).also(SecureRandom()::nextBytes))
        check(preferences.edit().putString(DEVICE_ID_KEY, created.hex).commit()) { "Cannot persist the device id" }
        return created
    }

    private companion object {
        const val PREFERENCES_NAME = "tender.identity"
        const val DEVICE_ID_KEY = "deviceId"
    }
}
