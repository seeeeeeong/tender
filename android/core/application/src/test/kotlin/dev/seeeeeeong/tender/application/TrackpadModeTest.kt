package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.PixelBounds
import dev.seeeeeeong.tender.domain.Posture
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class TrackpadModeTest {
    private val tabletop = Posture.Tabletop(PixelBounds(0, 1000, 2184, 1040))

    @Test
    fun startsFromTheRememberedSetting() {
        assertTrue(TrackpadMode(FakeTrackpadSetting(stored = true)).isEnabled)
        assertFalse(TrackpadMode(FakeTrackpadSetting(stored = false)).isEnabled)
    }

    @Test
    fun isAvailableOnlyInTabletopPosture() {
        val mode = TrackpadMode(FakeTrackpadSetting(stored = true))
        assertFalse(mode.isAvailable)
        mode.posture = tabletop
        assertTrue(mode.isAvailable)
        assertTrue(mode.layout(2184, 1968).hasTrackpad)
        mode.posture = Posture.Flat
        assertFalse(mode.layout(2184, 1968).hasTrackpad)
    }

    @Test
    fun toggleRemembersTheChoiceAndUpdatesTheLayout() {
        val setting = FakeTrackpadSetting(stored = true)
        val mode = TrackpadMode(setting)
        mode.posture = tabletop
        mode.toggle()
        assertFalse(setting.stored)
        assertFalse(mode.layout(2184, 1968).hasTrackpad)
        mode.toggle()
        assertTrue(setting.stored)
        assertTrue(mode.layout(2184, 1968).hasTrackpad)
    }
}
