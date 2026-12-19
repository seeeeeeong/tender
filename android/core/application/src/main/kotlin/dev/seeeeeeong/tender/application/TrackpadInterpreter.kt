package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.CursorAction
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.ScheduledTask
import dev.seeeeeeong.tender.domain.ViewPoint
import kotlin.math.hypot

class TrackpadInterpreter(
    private val clock: ClockPort,
    private val sink: InputSink,
    pixelsPerDp: Float,
    private val touchSlopDp: Float,
    private val tapTimeoutMillis: Long,
    private val tapDragWindowMillis: Long,
    private val coalesceIntervalMillis: Long,
    private val flickRule: FlickRule,
) {
    private sealed interface Gesture {
        data object Idle : Gesture

        class OneFinger(var last: ViewPoint, val startTimeMillis: Long) : Gesture {
            var heldX = 0f
            var heldY = 0f
            var moving = false
        }

        class TwoFingers(var centroid: ViewPoint, var pointerCount: Int, val startTimeMillis: Long) : Gesture {
            var heldX = 0f
            var heldY = 0f
            var flick: FlickTracker? = null
            var heldScrollX = 0f
        }

        class TapHeld(val liftTimeMillis: Long) : Gesture {
            var release: ScheduledTask? = null
        }

        data object Consumed : Gesture
    }

    private enum class TravelKind { POINTER, SCROLL }

    private val lock = Any()
    private var pixelsPerDp = pixelsPerDp
    private var gesture: Gesture = Gesture.Idle
    private var buttonDown = false
    private var travelKind: TravelKind? = null
    private var pendingX = 0f
    private var pendingY = 0f
    private var lastFlushMillis: Long? = null
    private var flushToken: Any? = null
    private var flushTask: ScheduledTask? = null

    fun updateDensity(newPixelsPerDp: Float) {
        synchronized(lock) {
            pixelsPerDp = newPixelsPerDp
        }
    }

    fun onTouch(sample: TouchSample) {
        synchronized(lock) {
            when (sample.action) {
                TouchAction.DOWN -> begin(sample)
                TouchAction.MOVE -> move(sample)
                TouchAction.UP -> finish(sample)
                TouchAction.CANCEL -> cancelGesture()
            }
        }
    }

    fun reset() {
        synchronized(lock) {
            cancelGesture()
            cancelFlush()
            travelKind = null
            pendingX = 0f
            pendingY = 0f
        }
    }

    private fun begin(sample: TouchSample) {
        val active = gesture
        if (active is Gesture.TapHeld && sample.eventTimeMillis - active.liftTimeMillis <= tapDragWindowMillis) {
            active.release?.cancel()
        } else {
            cancelGesture()
        }
        gesture = if (sample.pointerCount >= SCROLL_POINTER_COUNT) {
            release()
            twoFingers(sample, sample.eventTimeMillis)
        } else {
            Gesture.OneFinger(sample.pointers.first(), sample.eventTimeMillis)
        }
    }

    private fun move(sample: TouchSample) {
        when (val active = gesture) {
            is Gesture.OneFinger -> moveOneFinger(active, sample)
            is Gesture.TwoFingers -> moveTwoFingers(active, sample)
            Gesture.Idle, is Gesture.TapHeld, Gesture.Consumed -> Unit
        }
    }

    private fun moveOneFinger(oneFinger: Gesture.OneFinger, sample: TouchSample) {
        if (sample.pointerCount >= SCROLL_POINTER_COUNT) {
            release()
            gesture = twoFingers(sample, oneFinger.startTimeMillis)
            return
        }
        travelOneFinger(oneFinger, sample.pointers.first())
    }

    private fun travelOneFinger(oneFinger: Gesture.OneFinger, point: ViewPoint) {
        val deltaX = point.x - oneFinger.last.x
        val deltaY = point.y - oneFinger.last.y
        oneFinger.last = point
        if (oneFinger.moving) {
            addTravel(TravelKind.POINTER, deltaX, deltaY)
            return
        }
        oneFinger.heldX += deltaX
        oneFinger.heldY += deltaY
        if (exceedsSlop(oneFinger.heldX, oneFinger.heldY)) {
            oneFinger.moving = true
            addTravel(TravelKind.POINTER, oneFinger.heldX, oneFinger.heldY)
        }
    }

    private fun moveTwoFingers(twoFingers: Gesture.TwoFingers, sample: TouchSample) {
        if (sample.pointerCount < SCROLL_POINTER_COUNT) {
            endTwoFingers(twoFingers, sample.eventTimeMillis)
            return
        }
        val centroid = ViewPoint.centroid(sample.pointers)
        if (sample.pointerCount != twoFingers.pointerCount) {
            twoFingers.centroid = centroid
            twoFingers.pointerCount = sample.pointerCount
            return
        }
        val deltaX = centroid.x - twoFingers.centroid.x
        val deltaY = centroid.y - twoFingers.centroid.y
        twoFingers.centroid = centroid
        val flick = twoFingers.flick
        if (flick != null) {
            scroll(twoFingers, flick, sample.eventTimeMillis, deltaX, deltaY)
            return
        }
        twoFingers.heldX += deltaX
        twoFingers.heldY += deltaY
        if (exceedsSlop(twoFingers.heldX, twoFingers.heldY)) {
            val started = flickRule.track(sample.eventTimeMillis)
            twoFingers.flick = started
            scroll(twoFingers, started, sample.eventTimeMillis, twoFingers.heldX, twoFingers.heldY)
        }
    }

    private fun scroll(twoFingers: Gesture.TwoFingers, flick: FlickTracker, timeMillis: Long, deltaX: Float, deltaY: Float) {
        flick.add(timeMillis, deltaX / pixelsPerDp, deltaY / pixelsPerDp)
        if (flick.holdsHorizontal) {
            twoFingers.heldScrollX += deltaX
            addTravel(TravelKind.SCROLL, 0f, deltaY)
        } else {
            val releasedX = twoFingers.heldScrollX + deltaX
            twoFingers.heldScrollX = 0f
            addTravel(TravelKind.SCROLL, releasedX, deltaY)
        }
    }

    private fun endTwoFingers(twoFingers: Gesture.TwoFingers, eventTimeMillis: Long) {
        val flick = twoFingers.flick
        when {
            flick != null -> endScroll(twoFingers, flick, eventTimeMillis)
            eventTimeMillis - twoFingers.startTimeMillis <= tapTimeoutMillis -> button(CursorAction.SECONDARY_CLICK)
        }
        gesture = Gesture.Consumed
    }

    private fun endScroll(twoFingers: Gesture.TwoFingers, flick: FlickTracker, eventTimeMillis: Long) {
        val direction = flick.finish(eventTimeMillis)
        if (direction != null) {
            flush()
            sink.send(InputEvent.Navigate(direction))
        } else if (twoFingers.heldScrollX != 0f) {
            addTravel(TravelKind.SCROLL, twoFingers.heldScrollX, 0f)
        }
        twoFingers.heldScrollX = 0f
    }

    private fun finish(sample: TouchSample) {
        when (val active = gesture) {
            is Gesture.OneFinger -> finishOneFinger(active, sample)
            is Gesture.TwoFingers -> endTwoFingers(active, sample.eventTimeMillis)
            Gesture.Idle, is Gesture.TapHeld, Gesture.Consumed -> Unit
        }
        if (gesture !is Gesture.TapHeld) gesture = Gesture.Idle
    }

    private fun finishOneFinger(oneFinger: Gesture.OneFinger, sample: TouchSample) {
        travelOneFinger(oneFinger, sample.pointers.first())
        val isTap = !oneFinger.moving && sample.eventTimeMillis - oneFinger.startTimeMillis <= tapTimeoutMillis
        release()
        if (isTap) holdTap(sample.eventTimeMillis)
    }

    private fun holdTap(liftTimeMillis: Long) {
        press()
        val held = Gesture.TapHeld(liftTimeMillis)
        gesture = held
        held.release = clock.schedule(tapDragWindowMillis) { onTapDragWindowElapsed(held) }
    }

    private fun onTapDragWindowElapsed(held: Gesture.TapHeld) {
        synchronized(lock) {
            if (gesture !== held) return
            release()
            gesture = Gesture.Idle
        }
    }

    private fun cancelGesture() {
        (gesture as? Gesture.TapHeld)?.release?.cancel()
        release()
        gesture = Gesture.Idle
    }

    private fun twoFingers(sample: TouchSample, startTimeMillis: Long): Gesture.TwoFingers =
        Gesture.TwoFingers(ViewPoint.centroid(sample.pointers), sample.pointerCount, startTimeMillis)

    private fun exceedsSlop(travelX: Float, travelY: Float): Boolean =
        hypot(travelX, travelY) > touchSlopDp * pixelsPerDp

    private fun press() {
        if (buttonDown) return
        button(CursorAction.PRIMARY_DOWN)
        buttonDown = true
    }

    private fun release() {
        if (!buttonDown) return
        button(CursorAction.PRIMARY_UP)
        buttonDown = false
    }

    private fun button(action: CursorAction) {
        flush()
        sink.send(InputEvent.CursorButton(action))
    }

    private fun addTravel(kind: TravelKind, deltaXPixels: Float, deltaYPixels: Float) {
        if (travelKind != kind) {
            flush()
            travelKind = kind
            pendingX = 0f
            pendingY = 0f
        }
        pendingX += deltaXPixels / pixelsPerDp * QUARTERS_PER_DP
        pendingY += deltaYPixels / pixelsPerDp * QUARTERS_PER_DP
        scheduleFlush()
    }

    private fun scheduleFlush() {
        if (flushToken != null) return
        val waitMillis = lastFlushMillis?.let { it + coalesceIntervalMillis - clock.nowMillis() } ?: 0
        if (waitMillis <= 0) {
            flush()
            return
        }
        val token = Any()
        flushToken = token
        flushTask = clock.schedule(waitMillis) { flushDeferred(token) }
    }

    private fun flushDeferred(token: Any) {
        synchronized(lock) {
            if (flushToken !== token) return
            flush()
        }
    }

    private fun flush() {
        cancelFlush()
        val kind = travelKind ?: return
        val range = if (kind == TravelKind.POINTER) InputEvent.PointerDelta.DELTA_RANGE else Int.MIN_VALUE..Int.MAX_VALUE
        val stepX = pendingX.toInt().coerceIn(range)
        val stepY = pendingY.toInt().coerceIn(range)
        if (stepX == 0 && stepY == 0) return
        pendingX -= stepX
        pendingY -= stepY
        lastFlushMillis = clock.nowMillis()
        sink.send(
            when (kind) {
                TravelKind.POINTER -> InputEvent.PointerDelta(stepX, stepY)
                TravelKind.SCROLL -> InputEvent.CursorScroll(stepX, stepY)
            },
        )
        if (pendingX.toInt() != 0 || pendingY.toInt() != 0) scheduleFlush()
    }

    private fun cancelFlush() {
        flushTask?.cancel()
        flushTask = null
        flushToken = null
    }

    private companion object {
        const val SCROLL_POINTER_COUNT = 2
        const val QUARTERS_PER_DP = 4f
    }
}
