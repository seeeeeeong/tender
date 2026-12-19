package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.domain.StreamPoint
import dev.seeeeeeong.tender.domain.StreamViewport
import dev.seeeeeeong.tender.domain.ViewPoint
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class TouchGestureInterpreterTest {
    private val viewport = StreamViewport.filling(1000, 1000, StreamFormat(2000, 1000))

    private lateinit var clock: FakeClock
    private lateinit var sink: RecordingInputSink
    private lateinit var interpreter: TouchGestureInterpreter

    @BeforeTest
    fun setUp() {
        clock = FakeClock()
        sink = RecordingInputSink()
        interpreter = TouchGestureInterpreter(clock, sink, touchSlopPixels = 10f, longPressTimeoutMillis = 500)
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
        touch(TouchAction.MOVE, 20, 100f to 110f, 200f to 110f)
        touch(TouchAction.MOVE, 30, 95f to 110f, 195f to 110f)
        touch(TouchAction.UP, 40, 95f to 110f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Scroll(at(150f, 110f), 0, 10),
                InputEvent.Scroll(at(145f, 110f), -10, 0),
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
        touch(TouchAction.MOVE, 10, 100f to 101f, 200f to 101f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 20, 100f to 102f, 200f to 102f)
        assertEquals(listOf<InputEvent>(InputEvent.Scroll(halfScale.normalize(ViewPoint(150f, 102f)), 0, 1)), sink.events)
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
        touch(TouchAction.MOVE, 20, 100f to 103f, 200f to 103f, 300f to 403f)
        assertEquals(listOf<InputEvent>(InputEvent.Scroll(at(200f, 203f), 0, 3)), sink.events)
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
}
