package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.CursorAction
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.NavigationDirection
import dev.seeeeeeong.tender.domain.ViewPoint
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class TrackpadInterpreterTest {
    private lateinit var clock: FakeClock
    private lateinit var sink: RecordingInputSink
    private lateinit var interpreter: TrackpadInterpreter

    @BeforeTest
    fun setUp() {
        clock = FakeClock()
        sink = RecordingInputSink()
        interpreter = TrackpadInterpreter(
            clock = clock,
            sink = sink,
            pixelsPerDp = 2f,
            touchSlopDp = 4f,
            tapTimeoutMillis = 200,
            tapDragWindowMillis = 250,
            coalesceIntervalMillis = 8,
            flickRule = FlickRule(
                minTravelDp = 80f,
                minHorizontalRatio = 2.5f,
                minSpeedDpPerSecond = 600f,
                speedWindowMillis = 100,
                horizontalHoldMillis = 250,
                horizontalHoldVerticalDp = 24f,
            ),
        )
    }

    private fun touch(action: TouchAction, atMillis: Long, vararg pointers: Pair<Float, Float>) {
        interpreter.onTouch(TouchSample(action, pointers.map { (x, y) -> ViewPoint(x, y) }, atMillis))
    }

    private fun cancel(atMillis: Long) {
        interpreter.onTouch(TouchSample(TouchAction.CANCEL, emptyList(), atMillis))
    }

    private fun tap(atMillis: Long) {
        touch(TouchAction.DOWN, atMillis, 100f to 100f)
        touch(TouchAction.UP, atMillis + 50, 102f to 101f)
    }

    private fun button(action: CursorAction) = InputEvent.CursorButton(action)

    private val down = button(CursorAction.PRIMARY_DOWN)
    private val up = button(CursorAction.PRIMARY_UP)

    @Test
    fun oneFingerMoveSendsTravelInQuarterDp() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 110f to 95f)
        assertEquals(listOf<InputEvent>(InputEvent.PointerDelta(20, -10)), sink.events)
    }

    @Test
    fun movementInsideSlopIsHeldUntilItLeavesTheSlop() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 104f to 100f)
        touch(TouchAction.MOVE, 20, 106f to 100f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 30, 109f to 100f)
        assertEquals(listOf<InputEvent>(InputEvent.PointerDelta(18, 0)), sink.events)
    }

    @Test
    fun coalescesMovesWithinTheIntervalWithoutLosingTravel() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 4, 110f to 100f)
        clock.advanceBy(2)
        touch(TouchAction.MOVE, 8, 115f to 100f)
        touch(TouchAction.MOVE, 12, 120f to 103f)
        assertEquals(1, sink.events.size)
        assertEquals(1, clock.scheduledCount)
        clock.advanceBy(5)
        assertEquals(1, sink.events.size)
        clock.advanceBy(1)
        assertEquals(
            listOf<InputEvent>(InputEvent.PointerDelta(20, 0), InputEvent.PointerDelta(20, 6)),
            sink.events,
        )
        clock.advanceBy(20)
        touch(TouchAction.MOVE, 40, 121f to 103f)
        assertEquals(InputEvent.PointerDelta(2, 0), sink.events.last())
    }

    @Test
    fun carriesFractionalRemainders() {
        interpreter.updateDensity(8f)
        touch(TouchAction.DOWN, 0, 0f to 0f)
        touch(TouchAction.MOVE, 10, 33f to 0f)
        clock.advanceBy(8)
        touch(TouchAction.MOVE, 20, 34f to 0f)
        clock.advanceBy(8)
        touch(TouchAction.MOVE, 30, 35f to 0f)
        clock.advanceBy(8)
        assertEquals(listOf<InputEvent>(InputEvent.PointerDelta(16, 0), InputEvent.PointerDelta(1, 0)), sink.events)
        touch(TouchAction.MOVE, 40, 36f to 0f)
        assertEquals(InputEvent.PointerDelta(1, 0), sink.events.last())
    }

    @Test
    fun splitsTravelBeyondTheWireRange() {
        interpreter.updateDensity(0.25f)
        touch(TouchAction.DOWN, 0, 0f to 0f)
        touch(TouchAction.MOVE, 10, 3000f to 0f)
        assertEquals(listOf<InputEvent>(InputEvent.PointerDelta(32767, 0)), sink.events)
        clock.advanceBy(8)
        assertEquals(InputEvent.PointerDelta(48000 - 32767, 0), sink.events.last())
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun tapClicksAndReleasesWhenTheDragWindowPasses() {
        tap(0)
        assertEquals(listOf<InputEvent>(down), sink.events)
        clock.advanceBy(249)
        assertEquals(listOf<InputEvent>(down), sink.events)
        clock.advanceBy(1)
        assertEquals(listOf<InputEvent>(down, up), sink.events)
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun slowPressWithoutMovementDoesNotClick() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.UP, 300, 100f to 100f)
        clock.advanceBy(1000)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun moveThatReturnsToStartIsNotATap() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 20, 120f to 100f)
        touch(TouchAction.UP, 40, 100f to 100f)
        clock.advanceBy(8)
        assertEquals(
            listOf<InputEvent>(InputEvent.PointerDelta(40, 0), InputEvent.PointerDelta(-40, 0)),
            sink.events,
        )
    }

    @Test
    fun tapThenTouchAndMoveDragsWithTheButtonHeld() {
        tap(0)
        clock.advanceBy(100)
        touch(TouchAction.DOWN, 150, 300f to 300f)
        touch(TouchAction.MOVE, 160, 320f to 300f)
        clock.advanceBy(8)
        touch(TouchAction.MOVE, 170, 330f to 310f)
        touch(TouchAction.UP, 180, 330f to 310f)
        assertEquals(
            listOf<InputEvent>(
                down,
                InputEvent.PointerDelta(40, 0),
                InputEvent.PointerDelta(20, 20),
                up,
            ),
            sink.events,
        )
        clock.advanceBy(1000)
        assertEquals(4, sink.events.size)
    }

    @Test
    fun doubleTapSendsTwoClicks() {
        tap(0)
        clock.advanceBy(100)
        tap(150)
        assertEquals(listOf<InputEvent>(down, up, down), sink.events)
        clock.advanceBy(250)
        assertEquals(listOf<InputEvent>(down, up, down, up), sink.events)
    }

    @Test
    fun touchAfterTheDragWindowOnlyMovesTheCursor() {
        tap(0)
        clock.advanceBy(300)
        touch(TouchAction.DOWN, 400, 100f to 100f)
        touch(TouchAction.MOVE, 410, 120f to 100f)
        touch(TouchAction.UP, 420, 120f to 100f)
        assertEquals(listOf<InputEvent>(down, up, InputEvent.PointerDelta(40, 0)), sink.events)
    }

    @Test
    fun lateTimerStillEndsTheClickBeforeALaterTouch() {
        tap(0)
        touch(TouchAction.DOWN, 500, 100f to 100f)
        assertEquals(listOf<InputEvent>(down, up), sink.events)
        assertEquals(0, clock.scheduledCount)
        touch(TouchAction.MOVE, 510, 120f to 100f)
        touch(TouchAction.UP, 520, 120f to 100f)
        assertEquals(listOf<InputEvent>(down, up, InputEvent.PointerDelta(40, 0)), sink.events)
    }

    @Test
    fun twoFingerTapSendsSecondaryClick() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 80, 201f to 101f)
        touch(TouchAction.UP, 90, 201f to 101f)
        assertEquals(listOf<InputEvent>(button(CursorAction.SECONDARY_CLICK)), sink.events)
        clock.advanceBy(1000)
        assertEquals(1, sink.events.size)
    }

    @Test
    fun slowTwoFingerPressDoesNotClick() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 400, 200f to 100f)
        touch(TouchAction.UP, 410, 200f to 100f)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun twoFingerMoveScrollsInQuarterDp() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        touch(TouchAction.MOVE, 5, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 103f, 200f to 103f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 20, 100f to 110f, 200f to 110f)
        clock.advanceBy(8)
        touch(TouchAction.MOVE, 30, 95f to 110f, 195f to 110f)
        touch(TouchAction.MOVE, 40, 195f to 110f)
        touch(TouchAction.UP, 50, 195f to 110f)
        assertEquals(
            listOf<InputEvent>(InputEvent.CursorScroll(0, 20), InputEvent.CursorScroll(-10, 0)),
            sink.events,
        )
    }

    private fun twoFingerSwipe(stepMillis: Long, vararg centroidXs: Float) {
        touch(TouchAction.DOWN, 0, 150f to 300f, 250f to 300f)
        centroidXs.forEachIndexed { index, x ->
            touch(TouchAction.MOVE, stepMillis * (index + 1), x - 50f to 300f, x + 50f to 300f)
        }
        val liftMillis = stepMillis * (centroidXs.size + 1)
        touch(TouchAction.MOVE, liftMillis, centroidXs.last() + 50f to 300f)
        touch(TouchAction.UP, liftMillis, centroidXs.last() + 50f to 300f)
    }

    @Test
    fun quickTwoFingerFlickRightSendsBack() {
        twoFingerSwipe(20, 260f, 320f, 380f, 440f)
        assertEquals(listOf<InputEvent>(InputEvent.Navigate(NavigationDirection.BACK)), sink.events)
    }

    @Test
    fun quickTwoFingerFlickLeftSendsForward() {
        twoFingerSwipe(20, 140f, 80f, 20f, -40f)
        assertEquals(listOf<InputEvent>(InputEvent.Navigate(NavigationDirection.FORWARD)), sink.events)
    }

    @Test
    fun flickIsSentAfterPendingVerticalScroll() {
        touch(TouchAction.DOWN, 0, 150f to 300f, 250f to 300f)
        touch(TouchAction.MOVE, 20, 230f to 310f, 330f to 310f)
        touch(TouchAction.MOVE, 25, 330f to 312f, 430f to 312f)
        touch(TouchAction.MOVE, 40, 430f to 312f)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.CursorScroll(0, 20),
                InputEvent.CursorScroll(0, 4),
                InputEvent.Navigate(NavigationDirection.BACK),
            ),
            sink.events,
        )
    }

    @Test
    fun slowHorizontalScrollIsReleasedAfterTheHoldBudget() {
        touch(TouchAction.DOWN, 0, 150f to 300f, 250f to 300f)
        touch(TouchAction.MOVE, 100, 170f to 300f, 270f to 300f)
        touch(TouchAction.MOVE, 200, 190f to 300f, 290f to 300f)
        clock.advanceBy(200)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 350, 210f to 300f, 310f to 300f)
        clock.advanceBy(100)
        touch(TouchAction.MOVE, 400, 230f to 300f, 330f to 300f)
        touch(TouchAction.MOVE, 410, 330f to 300f)
        assertEquals(
            listOf<InputEvent>(InputEvent.CursorScroll(120, 0), InputEvent.CursorScroll(40, 0)),
            sink.events,
        )
    }

    @Test
    fun shortHorizontalScrollIsSentOnLift() {
        touch(TouchAction.DOWN, 0, 150f to 300f, 250f to 300f)
        touch(TouchAction.MOVE, 20, 170f to 300f, 270f to 300f)
        assertTrue(sink.events.isEmpty())
        touch(TouchAction.MOVE, 200, 270f to 300f)
        assertEquals(listOf<InputEvent>(InputEvent.CursorScroll(40, 0)), sink.events)
    }

    @Test
    fun changingFingerCountRebasesTheScrollCentroid() {
        touch(TouchAction.DOWN, 0, 100f to 100f, 200f to 100f)
        touch(TouchAction.MOVE, 10, 100f to 120f, 200f to 120f)
        clock.advanceBy(8)
        touch(TouchAction.MOVE, 20, 100f to 120f, 200f to 120f, 300f to 500f)
        touch(TouchAction.MOVE, 30, 100f to 125f, 200f to 125f, 300f to 505f)
        assertEquals(
            listOf<InputEvent>(InputEvent.CursorScroll(0, 40), InputEvent.CursorScroll(0, 10)),
            sink.events,
        )
    }

    @Test
    fun secondFingerDuringDragReleasesTheButton() {
        tap(0)
        touch(TouchAction.DOWN, 100, 100f to 100f)
        touch(TouchAction.MOVE, 110, 120f to 100f)
        touch(TouchAction.MOVE, 120, 120f to 100f, 220f to 100f)
        assertEquals(listOf<InputEvent>(down, InputEvent.PointerDelta(40, 0), up), sink.events)
    }

    @Test
    fun cancelDuringDragReleasesTheButton() {
        tap(0)
        touch(TouchAction.DOWN, 100, 100f to 100f)
        touch(TouchAction.MOVE, 110, 120f to 100f)
        cancel(120)
        assertEquals(listOf<InputEvent>(down, InputEvent.PointerDelta(40, 0), up), sink.events)
    }

    @Test
    fun cancelWhileTheTapIsHeldReleasesTheButtonOnce() {
        tap(0)
        cancel(100)
        clock.advanceBy(1000)
        assertEquals(listOf<InputEvent>(down, up), sink.events)
    }

    @Test
    fun cancelBeforeAnyMovementSendsNothing() {
        touch(TouchAction.DOWN, 0, 100f to 100f)
        cancel(10)
        clock.advanceBy(1000)
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun resetFlushesTravelReleasesTheButtonAndStopsTimers() {
        tap(0)
        touch(TouchAction.DOWN, 100, 100f to 100f)
        touch(TouchAction.MOVE, 110, 120f to 100f)
        touch(TouchAction.MOVE, 112, 130f to 100f)
        assertEquals(1, clock.scheduledCount)
        interpreter.reset()
        clock.advanceBy(1000)
        assertEquals(listOf<InputEvent>(down, InputEvent.PointerDelta(40, 0), InputEvent.PointerDelta(20, 0), up), sink.events)
        assertEquals(0, clock.scheduledCount)
    }
}
