package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.PixelBounds
import dev.seeeeeeong.tender.domain.Posture
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ViewerLayoutTest {
    private val tabletop = Posture.Tabletop(PixelBounds(0, 1000, 2184, 1040))
    private val full = PixelBounds(0, 0, 2184, 1968)

    @Test
    fun flatPostureUsesTheWholeArea() {
        val layout = ViewerLayout.of(2184, 1968, Posture.Flat, trackpadEnabled = true)
        assertEquals(ViewerLayout(full, null), layout)
        assertFalse(layout.hasTrackpad)
    }

    @Test
    fun tabletopSplitsAtTheHinge() {
        val layout = ViewerLayout.of(2184, 1968, tabletop, trackpadEnabled = true)
        assertEquals(PixelBounds(0, 0, 2184, 1000), layout.stream)
        assertEquals(PixelBounds(0, 1040, 2184, 1968), layout.trackpad)
        assertTrue(layout.hasTrackpad)
    }

    @Test
    fun disabledTrackpadUsesTheWholeArea() {
        assertEquals(ViewerLayout(full, null), ViewerLayout.of(2184, 1968, tabletop, trackpadEnabled = false))
    }

    @Test
    fun zeroWidthHingeSplitsAtOneLine() {
        val layout = ViewerLayout.of(2184, 1968, Posture.Tabletop(PixelBounds(0, 984, 2184, 984)), trackpadEnabled = true)
        assertEquals(PixelBounds(0, 0, 2184, 984), layout.stream)
        assertEquals(PixelBounds(0, 984, 2184, 1968), layout.trackpad)
    }

    @Test
    fun hingeOutsideTheAreaUsesTheWholeArea() {
        val above = Posture.Tabletop(PixelBounds(0, -10, 2184, 0))
        val below = Posture.Tabletop(PixelBounds(0, 1968, 2184, 1990))
        assertEquals(ViewerLayout(full, null), ViewerLayout.of(2184, 1968, above, trackpadEnabled = true))
        assertEquals(ViewerLayout(full, null), ViewerLayout.of(2184, 1968, below, trackpadEnabled = true))
    }
}
