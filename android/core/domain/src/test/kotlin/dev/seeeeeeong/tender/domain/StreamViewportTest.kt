package dev.seeeeeeong.tender.domain

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class StreamViewportTest {
    private val stream = StreamFormat(2184, 1968)

    @Test
    fun fillingMapsCornersToStreamBounds() {
        val viewport = StreamViewport.filling(2184, 1968, stream)
        assertEquals(StreamPoint(0, 0), viewport.normalize(ViewPoint(0f, 0f)))
        assertEquals(StreamPoint(StreamPoint.MAX, StreamPoint.MAX), viewport.normalize(ViewPoint(2184f, 1968f)))
    }

    @Test
    fun fillingMapsCenterToMiddle() {
        val viewport = StreamViewport.filling(1000, 500, stream)
        assertEquals(StreamPoint(32768, 32768), viewport.normalize(ViewPoint(500f, 250f)))
    }

    @Test
    fun clampsPointsOutsideContent() {
        val viewport = StreamViewport.filling(1000, 500, stream)
        assertEquals(StreamPoint(0, StreamPoint.MAX), viewport.normalize(ViewPoint(-40f, 900f)))
        assertEquals(StreamPoint(StreamPoint.MAX, 0), viewport.normalize(ViewPoint(1200f, -1f)))
    }

    @Test
    fun fittingLetterboxesWiderStreamVertically() {
        val viewport = StreamViewport.fitting(1000, 1000, StreamFormat(2000, 1000))
        assertEquals(ViewRect(0f, 250f, 1000f, 500f), viewport.content)
        assertEquals(StreamPoint(0, 0), viewport.normalize(ViewPoint(0f, 250f)))
        assertEquals(StreamPoint(32768, 32768), viewport.normalize(ViewPoint(500f, 500f)))
        assertEquals(StreamPoint(StreamPoint.MAX, StreamPoint.MAX), viewport.normalize(ViewPoint(1000f, 750f)))
    }

    @Test
    fun fittingPillarboxesTallerStreamHorizontally() {
        val viewport = StreamViewport.fitting(1000, 500, StreamFormat(1000, 1000))
        assertEquals(ViewRect(250f, 0f, 500f, 500f), viewport.content)
    }

    @Test
    fun clampsPointsInLetterboxBars() {
        val viewport = StreamViewport.fitting(1000, 1000, StreamFormat(2000, 1000))
        assertEquals(StreamPoint(16384, 0), viewport.normalize(ViewPoint(250f, 100f)))
        assertEquals(StreamPoint(49151, StreamPoint.MAX), viewport.normalize(ViewPoint(750f, 900f)))
    }

    @Test
    fun fittingSameAspectRatioFillsView() {
        val viewport = StreamViewport.fitting(2184, 1968, stream)
        assertEquals(ViewRect(0f, 0f, 2184f, 1968f), viewport.content)
    }

    @Test
    fun fittingMirroredMacDisplayInsideUnfoldedPhone() {
        val viewport = StreamViewport.fitting(2184, 1968, StreamFormat(3024, 1964))
        assertEquals(PixelBounds(0, 275, 2184, 1693), viewport.content.pixelBounds())
    }

    @Test
    fun pixelBoundsRoundEdgesToWholePixels() {
        val bounds = ViewRect(10.4f, 20.6f, 99.3f, 50.2f).pixelBounds()
        assertEquals(PixelBounds(10, 21, 110, 71), bounds)
        assertEquals(100, bounds.width)
        assertEquals(50, bounds.height)
    }

    @Test
    fun convertsViewDeltasToStreamPixels() {
        val viewport = StreamViewport.fitting(1000, 1000, StreamFormat(2000, 1000))
        assertEquals(20f, viewport.streamPixelsX(10f))
        assertEquals(-20f, viewport.streamPixelsY(-10f))
    }

    @Test
    fun rejectsEmptyContent() {
        assertFailsWith<IllegalArgumentException> { StreamViewport.filling(0, 500, stream) }
    }

    @Test
    fun centroidAveragesPoints() {
        assertEquals(ViewPoint(20f, 30f), ViewPoint.centroid(listOf(ViewPoint(10f, 20f), ViewPoint(30f, 40f))))
    }
}
