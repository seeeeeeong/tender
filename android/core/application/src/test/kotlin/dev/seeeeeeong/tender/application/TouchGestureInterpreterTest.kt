package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.NavigationDirection
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.domain.StreamPoint
import dev.seeeeeeong.tender.domain.StreamViewport
import dev.seeeeeeong.tender.domain.StreamZoom
import dev.seeeeeeong.tender.domain.ViewPoint
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class TouchGestureInterpreterTest {
    private val viewport = StreamViewport.filling(1000, 1000, StreamFormat(2000, 1000))

    private lateinit var clock: FakeClock
    private lateinit var sink: RecordingInputSink
    private lateinit var zooms: RecordingZoomListener
    private lateinit var interpreter: TouchGestureInterpreter

    @BeforeTest
    fun setUp() {
        clock = FakeClock()
        sink = RecordingInputSink()
        zooms = RecordingZoomListener()
        interpreter = TouchGestureInterpreter(
            clock = clock,
            sink = sink,
            zoomListener = zooms,
            touchSlopPixels = 10f,
            pinchSlopPixels = 20f,
            longPressTimeoutMillis = 500,
            twoFingerTapTimeoutMillis = 250,
            doubleTapWindowMillis = 300,
            maxZoomScale = 4f,
            pixelsPerDp = 1f,
            flickRule = FlickRule(
                minTravelDp = 80f,
                minHorizontalRatio = 2.5f,
                minSpeedDpPerSecond = 600f,
                speedWindowMillis = 100,
                horizontalHoldMillis = 250,
                horizontalHoldVerticalDp = 24f,
            ),
        )
        interpreter.updateViewport(viewport)
    }

    private fun touch(action: TouchAction, atMillis: Long, vararg pointers: Pair<Float, Float>) {
        interpreter.onTouch(TouchSample(action, pointers.map { (x, y) -> ViewPoint(x, y) }, atMillis))
    }

    private fun at(x: Float, y: Float): StreamPoint = viewport.normalize(ViewPoint(x, y))

    private fun pointer(action: PointerAction, x: Float, y: Float) = InputEvent.Pointer(action, at(x, y))

    @Test
    fun tapClicksAtTouchDownPoint() {
        touch(TouchAction.DOWN, 0, 100f to 200f)
        touch(TouchAction.MOVE, 50, 104f to 203f)
        touch(TouchAction.UP, 100, 104f to 203f)
        assertEquals(
            listOf<InputEvent>(
                pointer(PointerAction.MOVE, 100f, 200f),
                pointer(PointerAction.PRIMARY_DOWN, 100f, 200f),
                pointer(PointerAction.PRIMARY_UP, 100f, 200f),
            ),
            sink.events,
        )
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun dragPressesAtStartMovesAndReleasesAtLiftPoint() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 105f to 100f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 20, 150f to 100f)
        touch(TouchAction.MOVE, 30, 200f to 120f)
        touch(TouchAction.UP, 40, 210f to 120f)
        assertEquals(
            listOf<InputEvent>(
                pointer(PointerAction.MOVE, 100f, 100f),
                pointer(PointerAction.PRIMARY_DOWN, 100f, 100f),
                pointer(PointerAction.MOVE, 150f, 100f),
                pointer(PointerAction.MOVE, 200f, 120f),
                pointer(PointerAction.MOVE, 210f, 120f),
                pointer(PointerAction.PRIMARY_UP, 210f, 120f),
            ),
            sink.events,
        )
    }

    @Test
    fun dragSkipsMovesThatMapToTheSameStreamPoint() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 150f to 100f)
        touch(TouchAction.MOVE, 20, 150f to 100f)
        touch(TouchAction.UP, 30, 150f to 100f)
        assertEquals(
            listOf<InputEvent>(
                pointer(PointerAction.MOVE, 100f, 100f),
                pointer(PointerAction.PRIMARY_DOWN, 100f, 100f),
                pointer(PointerAction.MOVE, 150f, 100f),
                pointer(PointerAction.PRIMARY_UP, 150f, 100f),
            ),
            sink.events,
        )
    }

    @Test
    fun longPressTimerSendsSecondaryClickAndIgnoresRestOfTouch() {
        touch(TouchAction.DOWN, 0, 300f to 400f)
        clock.advanceBy(499)
        assertTrue(sink.events.isEmpty())
        clock.advanceBy(1)
        assertEquals(listOf<InputEvent>(pointer(PointerAction.SECONDARY_CLICK, 300f, 400f)), sink.events)

        touch(TouchAction.MOVE, 600, 500f to 600f)
        touch(TouchAction.UP, 700, 500f to 600f)
        assertEquals(1, sink.events.size)
    }

    @Test
    fun longPressIsDetectedFromEventTimeWhenTimerIsLate() {
        touch(TouchAction.DOWN, 1000, 300f to 400f)
        touch(TouchAction.MOVE, 1500, 302f to 401f)
        assertEquals(listOf<InputEvent>(pointer(PointerAction.SECONDARY_CLICK, 300f, 400f)), sink.events)
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun liftAfterTimeoutIsLongPressNotTap() {
        touch(TouchAction.DOWN, 0, 300f to 400f)
        touch(TouchAction.UP, 600, 300f to 400f)
        assertEquals(listOf<InputEvent>(pointer(PointerAction.SECONDARY_CLICK, 300f, 400f)), sink.events)
        clock.advanceBy(1000)
        assertEquals(1, sink.events.size)
    }

    @Test
    fun leavingSlopCancelsLongPress() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 100, 100f to 130f)
        clock.advanceBy(1000)
        assertTrue(sink.events.none { it is InputEvent.Pointer && it.action == PointerAction.SECONDARY_CLICK })
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun twoFingerDragScrollsByCentroidDeltaInStreamPixels() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 20, 100f to 120f, 200f to 120f)
        touch(TouchAction.MOVE, 30, 95f to 120f, 195f to 120f)
        touch(TouchAction.UP, 40, 95f to 120f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(at(150f, 120f), 0, 20),
                InputEvent.Scroll(at(145f, 120f), -10, 0),
            ),
            sink.events,
        )
        clock.advanceBy(1000)
        assertEquals(2, sink.events.size)
    }

    @Test
    fun scrollCarriesFractionalStreamPixels() {
        val halfScale = StreamViewport.filling(1000, 1000, StreamFormat(500, 500))
        interpreter.updateViewport(halfScale)
        touch(TouchAction.DOWN, 0, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 111f, 200f to 111f)
        touch(TouchAction.MOVE, 20, 100f to 112f, 200f to 112f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(halfScale.normalize(ViewPoint(150f, 111f)), 0, 5),
                InputEvent.Scroll(halfScale.normalize(ViewPoint(150f, 112f)), 0, 1),
            ),
            sink.events,
        )
    }

    @Test
    fun secondFingerEndsDragAndStartsScrolling() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 150f to 100f)
        touch(TouchAction.MOVE, 20, 150f to 100f, 250f to 100f)
        touch(TouchAction.MOVE, 30, 150f to 120f, 250f to 120f)
        assertEquals(
            listOf<InputEvent>(
                pointer(PointerAction.MOVE, 100f, 100f),
                pointer(PointerAction.PRIMARY_DOWN, 100f, 100f),
                pointer(PointerAction.MOVE, 150f, 100f),
                pointer(PointerAction.PRIMARY_UP, 150f, 100f),
                InputEvent.Scroll(at(200f, 120f), 0, 20),
            ),
            sink.events,
        )
    }

    @Test
    fun scrollWaitsForTheCentroidToLeaveTheSlop() {
        touch(TouchAction.DOWN, 0, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 108f, 200f to 108f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 20, 100f to 111f, 200f to 111f)
        assertEquals(listOf<InputEvent>(InputEvent.Scroll(at(150f, 111f), 0, 11)), sink.events)
    }

    @Test
    fun liftingOneOfTwoFingersEndsScrollWithoutClicking() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 20, 200f to 100f)
        touch(TouchAction.MOVE, 30, 300f to 300f)
        touch(TouchAction.UP, 40, 300f to 300f)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun changingFingerCountRebasesCentroid() {
        touch(TouchAction.DOWN, 0, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 100f, 200f to 100f, 300f to 400f)
        touch(TouchAction.MOVE, 20, 100f to 112f, 200f to 112f, 300f to 412f)
        touch(TouchAction.MOVE, 30, 100f to 115f, 200f to 115f, 300f to 415f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(at(200f, 212f), 0, 12),
                InputEvent.Scroll(at(200f, 215f), 0, 3),
            ),
            sink.events,
        )
    }

    @Test
    fun cancelDuringDragReleasesButton() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 150f to 100f)
        sink.events.clear()
        interpreter.onTouch(TouchSample(TouchAction.CANCEL, emptyList(), 20))
        assertEquals(listOf<InputEvent>(pointer(PointerAction.PRIMARY_UP, 150f, 100f)), sink.events)
    }

    @Test
    fun cancelBeforeSlopSendsNothingAndStopsLongPress() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        interpreter.onTouch(TouchSample(TouchAction.CANCEL, emptyList(), 20))
        clock.advanceBy(1000)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun newDownDuringDragReleasesPreviousButton() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 150f to 100f)
        sink.events.clear()
        touch(TouchAction.DOWN, 20, 400f to 400f)
        assertEquals(listOf<InputEvent>(pointer(PointerAction.PRIMARY_UP, 150f, 100f)), sink.events)
    }

    @Test
    fun ignoresTouchesWithoutViewport() {
        interpreter.updateViewport(null)
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.UP, 10, 100f to 100f)
        clock.advanceBy(1000)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun clearingViewportAbandonsPendingLongPress() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        interpreter.updateViewport(null)
        assertEquals(0, clock.scheduledCount)
        clock.advanceBy(1000)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun tapInLetterboxBarIsClampedToContentEdge() {
        val letterboxed = StreamViewport.fitting(1000, 1000, StreamFormat(2000, 1000))
        interpreter.updateViewport(letterboxed)
        touch(TouchAction.DOWN, 0, 500f to 50f)
        touch(TouchAction.UP, 10, 500f to 50f)
        val clamped = StreamPoint(32768, 0)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Pointer(PointerAction.MOVE, clamped),
                InputEvent.Pointer(PointerAction.PRIMARY_DOWN, clamped),
                InputEvent.Pointer(PointerAction.PRIMARY_UP, clamped),
            ),
            sink.events,
        )
    }

    private fun twoFingerSwipe(startMillis: Long, stepMillis: Long, vararg centroidXs: Float) {
        touch(TouchAction.DOWN, startMillis, 450f to 500f)
        touch(TouchAction.MOVE, startMillis, 450f to 500f, 550f to 500f)
        centroidXs.forEachIndexed { index, x ->
            touch(TouchAction.MOVE, startMillis + stepMillis * (index + 1), x - 50f to 500f, x + 50f to 500f)
        }
        val liftMillis = startMillis + stepMillis * (centroidXs.size + 1)
        touch(TouchAction.MOVE, liftMillis, centroidXs.last() + 50f to 500f)
        touch(TouchAction.UP, liftMillis, centroidXs.last() + 50f to 500f)
    }

    @Test
    fun quickFlickRightSendsBackWithoutScrolling() {
        twoFingerSwipe(0, 15, 520f, 560f, 600f, 640f)
        assertEquals(listOf<InputEvent>(InputEvent.Navigate(NavigationDirection.BACK)), sink.events)
    }

    @Test
    fun quickFlickLeftSendsForward() {
        twoFingerSwipe(0, 15, 480f, 440f, 400f, 360f)
        assertEquals(listOf<InputEvent>(InputEvent.Navigate(NavigationDirection.FORWARD)), sink.events)
    }

    @Test
    fun shortHorizontalScrollIsHeldUntilLift() {
        touch(TouchAction.DOWN, 0, 450f to 500f, 550f to 500f)
        touch(TouchAction.MOVE, 20, 470f to 500f, 570f to 500f)
        touch(TouchAction.MOVE, 40, 490f to 500f, 590f to 500f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 300, 590f to 500f)
        assertEquals(listOf<InputEvent>(InputEvent.Scroll(at(540f, 500f), 80, 0)), sink.events)
    }

    @Test
    fun slowHorizontalDragScrollsOnceTheHoldBudgetPasses() {
        touch(TouchAction.DOWN, 0, 450f to 500f, 550f to 500f)
        touch(TouchAction.MOVE, 100, 470f to 500f, 570f to 500f)
        touch(TouchAction.MOVE, 200, 490f to 500f, 590f to 500f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 350, 510f to 500f, 610f to 500f)
        touch(TouchAction.MOVE, 400, 530f to 500f, 630f to 500f)
        touch(TouchAction.MOVE, 410, 630f to 500f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(at(560f, 500f), 120, 0),
                InputEvent.Scroll(at(580f, 500f), 40, 0),
            ),
            sink.events,
        )
    }

    @Test
    fun verticalScrollIsNotDelayedWhileHorizontalTravelIsHeld() {
        touch(TouchAction.DOWN, 0, 450f to 500f, 550f to 500f)
        touch(TouchAction.MOVE, 10, 470f to 505f, 570f to 505f)
        touch(TouchAction.MOVE, 20, 500f to 510f, 600f to 510f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(at(520f, 505f), 0, 5),
                InputEvent.Scroll(at(550f, 510f), 0, 5),
            ),
            sink.events,
        )
    }

    @Test
    fun quickHorizontalPanWhileZoomedIsNotAFlick() {
        pinchOutAroundCenter()
        twoFingerSwipe(100, 15, 520f, 560f, 600f, 640f)
        assertTrue(sink.events.isEmpty())
    }

    private fun pinchOutAroundCenter() {
        touch(TouchAction.DOWN, 0, 400f to 500f)
        touch(TouchAction.MOVE, 10, 400f to 500f, 600f to 500f)
        touch(TouchAction.MOVE, 20, 300f to 500f, 700f to 500f)
        touch(TouchAction.MOVE, 30, 300f to 500f)
        touch(TouchAction.UP, 40, 300f to 500f)
    }

    @Test
    fun pinchZoomsAroundTheFocusAndSendsNothing() {
        pinchOutAroundCenter()
        assertEquals(listOf(StreamZoom(2f, -500f, -500f)), zooms.zooms)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun pinchIsDecidedBeforeTheCentroidLeavesTheSlop() {
        touch(TouchAction.DOWN, 0, 400f to 500f, 600f to 500f)
        touch(TouchAction.MOVE, 10, 390f to 505f, 610f to 505f)
        assertTrue(zooms.zooms.isEmpty())
        touch(TouchAction.MOVE, 20, 370f to 505f, 630f to 505f)
        assertEquals(1.3f, zooms.zooms.single().scale, 0.001f)
        touch(TouchAction.MOVE, 30, 370f to 545f, 630f to 545f)
        assertTrue(sink.events.isEmpty())
        assertEquals(2, zooms.zooms.size)
    }

    @Test
    fun steadyFingerDistanceStaysAScroll() {
        touch(TouchAction.DOWN, 0, 400f to 500f, 600f to 500f)
        touch(TouchAction.MOVE, 10, 400f to 530f, 610f to 530f)
        touch(TouchAction.MOVE, 20, 380f to 560f, 620f to 560f)
        assertTrue(zooms.zooms.isEmpty())
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(at(505f, 530f), 10, 30),
                InputEvent.Scroll(at(500f, 560f), -10, 30),
            ),
            sink.events,
        )
    }

    @Test
    fun pinchIsClampedToTheMaximumScale() {
        touch(TouchAction.DOWN, 0, 490f to 500f, 510f to 500f)
        touch(TouchAction.MOVE, 10, 100f to 500f, 900f to 500f)
        assertEquals(StreamZoom(4f, -1500f, -1500f), zooms.zooms.last())
    }

    @Test
    fun pinchingBackInStopsAtUnitScale() {
        pinchOutAroundCenter()
        touch(TouchAction.DOWN, 100, 200f to 500f)
        touch(TouchAction.MOVE, 110, 200f to 500f, 800f to 500f)
        touch(TouchAction.MOVE, 120, 450f to 500f, 550f to 500f)
        assertEquals(StreamZoom.NONE, zooms.zooms.last())
    }

    @Test
    fun tapWhileZoomedClicksUnderTheFinger() {
        pinchOutAroundCenter()
        touch(TouchAction.DOWN, 100, 0f to 0f)
        touch(TouchAction.UP, 150, 0f to 0f)
        assertEquals(
            listOf<InputEvent>(
                pointer(PointerAction.MOVE, 250f, 250f),
                pointer(PointerAction.PRIMARY_DOWN, 250f, 250f),
                pointer(PointerAction.PRIMARY_UP, 250f, 250f),
            ),
            sink.events,
        )
    }

    @Test
    fun dragAndLongPressWhileZoomedMapThroughTheZoom() {
        pinchOutAroundCenter()
        touch(TouchAction.DOWN, 100, 100f to 100f)
        touch(TouchAction.MOVE, 110, 200f to 100f)
        touch(TouchAction.UP, 120, 200f to 100f)
        touch(TouchAction.DOWN, 200, 600f to 800f)
        clock.advanceBy(1000)
        assertEquals(
            listOf<InputEvent>(
                pointer(PointerAction.MOVE, 300f, 300f),
                pointer(PointerAction.PRIMARY_DOWN, 300f, 300f),
                pointer(PointerAction.MOVE, 350f, 300f),
                pointer(PointerAction.PRIMARY_UP, 350f, 300f),
                pointer(PointerAction.SECONDARY_CLICK, 550f, 650f),
            ),
            sink.events,
        )
    }

    @Test
    fun twoFingerDragWhileZoomedPansInsteadOfScrolling() {
        pinchOutAroundCenter()
        touch(TouchAction.DOWN, 100, 400f to 500f)
        touch(TouchAction.MOVE, 110, 400f to 500f, 600f to 500f)
        touch(TouchAction.MOVE, 120, 460f to 460f, 660f to 460f)
        assertEquals(StreamZoom(2f, -440f, -540f), zooms.zooms.last())
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun panIsClampedSoContentNeverLeavesTheScreen() {
        pinchOutAroundCenter()
        touch(TouchAction.DOWN, 100, 100f to 100f)
        touch(TouchAction.MOVE, 110, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 120, 900f to 900f, 1000f to 900f)
        assertEquals(StreamZoom(2f, 0f, 0f), zooms.zooms.last())
        touch(TouchAction.MOVE, 130, -900f to -900f, -800f to -900f)
        assertEquals(StreamZoom(2f, -1000f, -1000f), zooms.zooms.last())
    }

    private fun twoFingerTap(atMillis: Long) {
        touch(TouchAction.DOWN, atMillis, 400f to 500f)
        touch(TouchAction.MOVE, atMillis + 10, 400f to 500f, 600f to 500f)
        touch(TouchAction.MOVE, atMillis + 80, 600f to 500f)
        touch(TouchAction.UP, atMillis + 90, 600f to 500f)
    }

    @Test
    fun twoFingerDoubleTapResetsZoom() {
        pinchOutAroundCenter()
        twoFingerTap(1000)
        assertTrue(zooms.zooms.last().isZoomed)
        twoFingerTap(1200)
        assertEquals(StreamZoom.NONE, zooms.zooms.last())
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun slowTwoFingerTapsKeepZoom() {
        pinchOutAroundCenter()
        twoFingerTap(1000)
        twoFingerTap(1500)
        assertTrue(zooms.zooms.last().isZoomed)
    }

    @Test
    fun longTwoFingerHoldIsNotATap() {
        pinchOutAroundCenter()
        twoFingerTap(1000)
        touch(TouchAction.DOWN, 1150, 400f to 500f)
        touch(TouchAction.MOVE, 1160, 400f to 500f, 600f to 500f)
        touch(TouchAction.MOVE, 1500, 600f to 500f)
        assertTrue(zooms.zooms.last().isZoomed)
    }

    @Test
    fun resetZoomRestoresUnitMapping() {
        pinchOutAroundCenter()
        interpreter.resetZoom()
        assertEquals(StreamZoom.NONE, zooms.zooms.last())
        touch(TouchAction.DOWN, 100, 0f to 0f)
        touch(TouchAction.UP, 110, 0f to 0f)
        assertEquals(pointer(PointerAction.PRIMARY_UP, 0f, 0f), sink.events.last())
    }

    @Test
    fun streamSizeChangeResetsZoom() {
        pinchOutAroundCenter()
        interpreter.updateViewport(viewport)
        assertEquals(1, zooms.zooms.size)
        interpreter.updateViewport(StreamViewport.filling(1000, 600, StreamFormat(2000, 1000)))
        assertEquals(StreamZoom.NONE, zooms.zooms.last())
    }
}
