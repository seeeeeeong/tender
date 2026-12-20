package dev.seeeeeeong.tender

import kotlin.test.Test
import kotlin.test.assertEquals

class StatusLayoutTest {
    @Test
    fun unfoldedScreenIsRegular() {
        assertEquals(StatusLayout(compact = false, stackedButtons = false), StatusLayout.forWindow(840f, 900f))
    }

    @Test
    fun coverScreenIsCompactWithStackedButtons() {
        assertEquals(StatusLayout(compact = true, stackedButtons = true), StatusLayout.forWindow(392f, 860f))
    }

    @Test
    fun shortLandscapeIsCompactWithButtonsInARow() {
        assertEquals(StatusLayout(compact = true, stackedButtons = false), StatusLayout.forWindow(860f, 392f))
    }
}
