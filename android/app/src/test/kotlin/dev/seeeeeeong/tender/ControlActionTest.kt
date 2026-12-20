package dev.seeeeeeong.tender

import dev.seeeeeeong.tender.domain.StreamZoom
import kotlin.test.Test
import kotlin.test.assertEquals

class ControlActionTest {
    private val zoomed = StreamZoom(2f, -100f, -50f)

    @Test
    fun hidesZoomAtOneX() {
        assertEquals(
            listOf(ControlAction.KEYBOARD, ControlAction.DISCONNECT),
            ControlAction.visibleFor(StreamZoom.NONE, ControlCorner.BOTTOM_RIGHT),
        )
    }

    @Test
    fun showsZoomWhileZoomed() {
        assertEquals(
            listOf(ControlAction.KEYBOARD, ControlAction.ZOOM, ControlAction.DISCONNECT),
            ControlAction.visibleFor(zoomed, ControlCorner.BOTTOM_LEFT),
        )
    }

    @Test
    fun keepsDisconnectNextToTheButtonInTopCorners() {
        assertEquals(
            listOf(ControlAction.DISCONNECT, ControlAction.ZOOM, ControlAction.KEYBOARD),
            ControlAction.visibleFor(zoomed, ControlCorner.TOP_RIGHT),
        )
    }

    @Test
    fun formatsTheZoomScale() {
        assertEquals("2", ControlAction.zoomScaleText(zoomed))
        assertEquals("1.5", ControlAction.zoomScaleText(StreamZoom(1.5f, 0f, 0f)))
        assertEquals("2.4", ControlAction.zoomScaleText(StreamZoom(2.37f, 0f, 0f)))
        assertEquals("4", ControlAction.zoomScaleText(StreamZoom(3.97f, 0f, 0f)))
    }
}
