package dev.seeeeeeong.tender.adapters.posture

import android.content.Context
import dev.seeeeeeong.tender.domain.TrackpadSettingPort

class PreferencesTrackpadSetting(context: Context) : TrackpadSettingPort {
    private val preferences = context.applicationContext.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)

    override fun isEnabled(): Boolean = preferences.getBoolean(ENABLED_KEY, true)

    override fun setEnabled(enabled: Boolean) {
        preferences.edit().putBoolean(ENABLED_KEY, enabled).apply()
    }

    private companion object {
        const val PREFERENCES_NAME = "tender.trackpad"
        const val ENABLED_KEY = "enabled"
    }
}
