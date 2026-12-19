package dev.seeeeeeong.tender.domain

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class StreamZoomTest {
    private val viewport = StreamViewport.filling(1000, 1000, StreamFormat(2000, 1000))
    private val letterboxed = StreamViewport.fitting(1000, 1000, StreamFormat(2000, 1000))

    @Test
    fun noneLeavesMappingUnchanged() {
        assertEquals(viewport, viewport.zoomed(StreamZoom.NONE))
        assertFalse(StreamZoom.NONE.isZoomed)
    }

    @Test
    fun zoomedViewportMapsPointsUnderTheZoom() {
        val zoomed = viewport.zoomed(StreamZoom(2f, -500f, -500f))
        assertEquals(ViewRect(-500f, -500f, 2000f, 2000f), zoomed.content)
        assertEquals(StreamPoint(32768, 32768), zoomed.normalize(ViewPoint(500f, 500f)))
        assertEquals(viewport.normalize(ViewPoint(250f, 250f)), zoomed.normalize(ViewPoint(0f, 0f)))
        assertEquals(viewport.normalize(ViewPoint(750f, 750f)), zoomed.normalize(ViewPoint(1000f, 1000f)))
    }

    @Test
    fun pannedViewportMapsPointsUnderThePan() {
        val zoomed = viewport.zoomed(StreamZoom(2f, -500f, -500f).panned(300f, -200f))
        assertEquals(viewport.normalize(ViewPoint(100f, 350f)), zoomed.normalize(ViewPoint(0f, 0f)))
    }

    @Test
    fun zoomedViewportScalesScrollDeltas() {
        val zoomed = viewport.zoomed(StreamZoom(4f, 0f, 0f))
        assertEquals(5f, zoomed.streamPixelsX(10f))
        assertEquals(2.5f, zoomed.streamPixelsY(10f))
    }

    @Test
    fun pinchKeepsTheFocusPointUnderTheFingers() {
        val focus = ViewPoint(200f, 300f)
        val zoom = StreamZoom.NONE.pinched(focus, focus, 2f, maxScale = 4f)
        assertEquals(StreamZoom(2f, -200f, -300f), zoom)
        assertEquals(viewport.normalize(focus), viewport.zoomed(zoom).normalize(focus))
    }

    @Test
    fun pinchCarriesTheFocusPointWithMovingFingers() {
        val zoom = StreamZoom.NONE.pinched(ViewPoint(200f, 300f), ViewPoint(260f, 280f), 3f, maxScale = 4f)
        assertEquals(viewport.normalize(ViewPoint(200f, 300f)), viewport.zoomed(zoom).normalize(ViewPoint(260f, 280f)))
    }

    @Test
    fun pinchComposesWithAnExistingZoom() {
        val start = StreamZoom(2f, -200f, -300f)
        val zoom = start.pinched(ViewPoint(600f, 400f), ViewPoint(600f, 400f), 1.5f, maxScale = 4f)
        assertEquals(3f, zoom.scale)
        assertEquals(viewport.zoomed(start).normalize(ViewPoint(600f, 400f)), viewport.zoomed(zoom).normalize(ViewPoint(600f, 400f)))
    }

    @Test
    fun pinchClampsScaleBetweenOneAndTheLimit() {
        val focus = ViewPoint(500f, 500f)
        assertEquals(4f, StreamZoom.NONE.pinched(focus, focus, 10f, maxScale = 4f).scale)
        assertEquals(StreamZoom.NONE, StreamZoom(2f, -500f, -500f).pinched(focus, focus, 0.1f, maxScale = 4f))
    }

    @Test
    fun towardsInterpolatesScaleAndOffset() {
        val from = StreamZoom(3f, -800f, -400f)
        assertEquals(StreamZoom(2f, -400f, -200f), from.towards(StreamZoom.NONE, 0.5f))
        assertEquals(StreamZoom.NONE, from.towards(StreamZoom.NONE, 1f))
        assertEquals(from, from.towards(StreamZoom.NONE, -1f))
    }

    @Test
    fun rejectsScaleBelowOne() {
        assertFailsWith<IllegalArgumentException> { StreamZoom(0.5f, 0f, 0f) }
    }

    @Test
    fun confineKeepsZoomedContentCoveringTheView() {
        assertEquals(StreamZoom(2f, 0f, 0f), viewport.confine(StreamZoom(2f, 100f, 40f)))
        assertEquals(StreamZoom(2f, -1000f, -1000f), viewport.confine(StreamZoom(2f, -2000f, -1500f)))
        assertEquals(StreamZoom(2f, -300f, -700f), viewport.confine(StreamZoom(2f, -300f, -700f)))
    }

    @Test
    fun confineCentersAnAxisThatStillFitsInsideTheView() {
        val zoom = letterboxed.confine(StreamZoom(1.5f, 200f, 300f))
        assertEquals(StreamZoom(1.5f, 0f, -250f), zoom)
        assertEquals(ViewRect(0f, 125f, 1500f, 750f), letterboxed.zoomed(zoom).content)
    }

    @Test
    fun confineClampsAnAxisThatOutgrowsTheLetterbox() {
        val zoom = letterboxed.confine(StreamZoom(4f, 0f, 0f))
        assertEquals(ViewRect(0f, 0f, 4000f, 2000f), letterboxed.zoomed(zoom).content)
    }

    @Test
    fun confineAtUnitScaleIsNone() {
        assertEquals(StreamZoom.NONE, letterboxed.confine(StreamZoom(1f, 40f, -30f)))
        assertTrue(StreamZoom(1.01f, 0f, 0f).isZoomed)
    }

    @Test
    fun spreadIsTheFingerDistanceForTwoFingers() {
        assertEquals(200f, ViewPoint.spread(listOf(ViewPoint(100f, 100f), ViewPoint(300f, 100f))))
    }
}
