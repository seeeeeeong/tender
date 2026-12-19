package dev.seeeeeeong.tender

import android.content.Context
import android.os.Build
import android.provider.Settings

object DeviceNames {
    fun current(context: Context): String =
        Settings.Global.getString(context.contentResolver, Settings.Global.DEVICE_NAME)
            ?.takeIf(String::isNotBlank)
            ?: Build.MODEL
}
