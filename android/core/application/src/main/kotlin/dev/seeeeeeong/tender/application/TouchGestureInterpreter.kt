package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.ScheduledTask
import dev.seeeeeeong.tender.domain.StreamPoint
import dev.seeeeeeong.tender.domain.StreamViewport
import dev.seeeeeeong.tender.domain.ViewPoint

class TouchGestureInterpreter(
    private val clock: ClockPort,
    private val sink: InputSink,
    private val touchSlopPixels: Float,
    private val longPressTimeoutMillis: Long,
) {
    private sealed interface Gesture {
        data object Idle : Gesture

        class Pressed(val start: ViewPoint, val startTimeMillis: Long) : Gesture {
            var longPressCheck: ScheduledTask? = null
        }

        class Dragging(var last: StreamPoint) : Gesture

        class Scrolling(var centroid: ViewPoint, var pointerCount: Int) : Gesture {
            var remainderX = 0f
            var remainderY = 0f
        }

        data object Consumed : Gesture
    }

    private val lock = Any()
    private var viewport: StreamViewport? = null
    private var gesture: Gesture = Gesture.Idle

    fun updateViewport(newViewport: StreamViewport?) {
        synchronized(lock) {
            if (newViewport == null) abandonGesture()
            viewport = newViewport
        }
    }

    fun onTouch(sample: TouchSample) {
        synchronized(lock) {
            val current = viewport ?: return
            when (sample.action) {
                TouchAction.DOWN -> {
                    cancelGesture()
                    begin(sample)
                }
                TouchAction.MOVE -> move(sample, current)
                TouchAction.UP -> finish(sample, current)
                TouchAction.CANCEL -> cancelGesture()
            }
        }
    }

    private fun begin(sample: TouchSample) {
        if (sample.pointerCount >= SCROLL_POINTER_COUNT) {
            startScrolling(sample)
            return
        }
        val pressed = Gesture.Pressed(sample.pointers.first(), sample.eventTimeMillis)
        gesture = pressed
        pressed.longPressCheck = clock.schedule(longPressTimeoutMillis) { onLongPressTimeout(pressed) }
    }

    private fun move(sample: TouchSample, current: StreamViewport) {
        when (val active = gesture) {
            is Gesture.Pressed -> movePressed(active, sample, current)
            is Gesture.Dragging -> moveDragging(active, sample, current)
            is Gesture.Scrolling -> moveScrolling(active, sample, current)
            Gesture.Idle, Gesture.Consumed -> Unit
        }
    }

    private fun movePressed(pressed: Gesture.Pressed, sample: TouchSample, current: StreamViewport) {
        when {
            sample.pointerCount >= SCROLL_POINTER_COUNT -> {
                pressed.longPressCheck?.cancel()
                startScrolling(sample)
            }
            isLongPress(pressed, sample.eventTimeMillis) -> longPress(pressed, current)
            sample.pointers.first().distanceTo(pressed.start) > touchSlopPixels -> {
                pressed.longPressCheck?.cancel()
                val start = current.normalize(pressed.start)
                pointer(PointerAction.MOVE, start)
                pointer(PointerAction.PRIMARY_DOWN, start)
                val dragging = Gesture.Dragging(start)
                gesture = dragging
                dragTo(dragging, current.normalize(sample.pointers.first()))
            }
        }
    }

    private fun moveDragging(dragging: Gesture.Dragging, sample: TouchSample, current: StreamViewport) {
        if (sample.pointerCount >= SCROLL_POINTER_COUNT) {
            pointer(PointerAction.PRIMARY_UP, dragging.last)
            startScrolling(sample)
            return
        }
        dragTo(dragging, current.normalize(sample.pointers.first()))
    }

    private fun moveScrolling(scrolling: Gesture.Scrolling, sample: TouchSample, current: StreamViewport) {
        val centroid = ViewPoint.centroid(sample.pointers)
        if (sample.pointerCount != scrolling.pointerCount) {
            if (sample.pointerCount < SCROLL_POINTER_COUNT) {
                gesture = Gesture.Consumed
            } else {
                scrolling.centroid = centroid
                scrolling.pointerCount = sample.pointerCount
            }
            return
        }
        val deltaX = current.streamPixelsX(centroid.x - scrolling.centroid.x) + scrolling.remainderX
        val deltaY = current.streamPixelsY(centroid.y - scrolling.centroid.y) + scrolling.remainderY
        val stepX = deltaX.toInt()
        val stepY = deltaY.toInt()
        scrolling.remainderX = deltaX - stepX
        scrolling.remainderY = deltaY - stepY
        scrolling.centroid = centroid
        if (stepX != 0 || stepY != 0) sink.send(InputEvent.Scroll(current.normalize(centroid), stepX, stepY))
    }

    private fun finish(sample: TouchSample, current: StreamViewport) {
        when (val active = gesture) {
            is Gesture.Pressed -> {
                active.longPressCheck?.cancel()
                if (isLongPress(active, sample.eventTimeMillis)) {
                    longPress(active, current)
                } else {
                    val point = current.normalize(active.start)
                    pointer(PointerAction.MOVE, point)
                    pointer(PointerAction.PRIMARY_DOWN, point)
                    pointer(PointerAction.PRIMARY_UP, point)
                }
            }
            is Gesture.Dragging -> {
                dragTo(active, current.normalize(sample.pointers.first()))
                pointer(PointerAction.PRIMARY_UP, active.last)
            }
            is Gesture.Scrolling, Gesture.Idle, Gesture.Consumed -> Unit
        }
        gesture = Gesture.Idle
    }

    private fun cancelGesture() {
        val active = gesture
        if (active is Gesture.Dragging) pointer(PointerAction.PRIMARY_UP, active.last)
        abandonGesture()
    }

    private fun abandonGesture() {
        (gesture as? Gesture.Pressed)?.longPressCheck?.cancel()
        gesture = Gesture.Idle
    }

    private fun startScrolling(sample: TouchSample) {
        gesture = Gesture.Scrolling(ViewPoint.centroid(sample.pointers), sample.pointerCount)
    }

    private fun dragTo(dragging: Gesture.Dragging, point: StreamPoint) {
        if (point == dragging.last) return
        dragging.last = point
        pointer(PointerAction.MOVE, point)
    }

    private fun onLongPressTimeout(pressed: Gesture.Pressed) {
        synchronized(lock) {
            if (gesture !== pressed) return
            val current = viewport ?: return
            longPress(pressed, current)
        }
    }

    private fun longPress(pressed: Gesture.Pressed, current: StreamViewport) {
        pressed.longPressCheck?.cancel()
        pointer(PointerAction.SECONDARY_CLICK, current.normalize(pressed.start))
        gesture = Gesture.Consumed
    }

    private fun isLongPress(pressed: Gesture.Pressed, eventTimeMillis: Long): Boolean =
        eventTimeMillis - pressed.startTimeMillis >= longPressTimeoutMillis

    private fun pointer(action: PointerAction, position: StreamPoint) {
        sink.send(InputEvent.Pointer(action, position))
    }

    private companion object {
        const val SCROLL_POINTER_COUNT = 2
    }
}
