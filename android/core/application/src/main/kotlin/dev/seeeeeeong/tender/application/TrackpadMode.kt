package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.Posture
import dev.seeeeeeong.tender.domain.TrackpadSettingPort

class TrackpadMode(private val setting: TrackpadSettingPort) {
    var posture: Posture = Posture.Flat

    var isEnabled: Boolean = setting.isEnabled()
        private set

    val isAvailable: Boolean get() = posture is Posture.Tabletop

    fun toggle() {
        isEnabled = !isEnabled
        setting.setEnabled(isEnabled)
    }

    fun layout(width: Int, height: Int): ViewerLayout = ViewerLayout.of(width, height, posture, isEnabled)
}
