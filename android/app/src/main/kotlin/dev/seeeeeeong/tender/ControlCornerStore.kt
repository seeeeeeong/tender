package dev.seeeeeeong.tender

import android.content.Context

class ControlCornerStore(context: Context) {
    private val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)

    fun load(): ControlCorner = ControlCorner.named(preferences.getString(KEY_CORNER, null))

    fun save(corner: ControlCorner) {
        preferences.edit().putString(KEY_CORNER, corner.name).apply()
    }

    private companion object {
        const val PREFERENCES = "tender.controls"
        const val KEY_CORNER = "corner"
    }
}
