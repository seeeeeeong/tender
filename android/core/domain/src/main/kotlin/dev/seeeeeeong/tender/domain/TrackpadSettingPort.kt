package dev.seeeeeeong.tender.domain

interface TrackpadSettingPort {
    fun isEnabled(): Boolean
    fun setEnabled(enabled: Boolean)
}
