package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.ScheduledTask
import dev.seeeeeeong.tender.domain.StreamPoint
import dev.seeeeeeong.tender.domain.StreamViewport
import dev.seeeeeeong.tender.domain.StreamZoom
import dev.seeeeeeong.tender.domain.ViewPoint
import kotlin.math.abs

class TouchGestureInterpreter(
    private val clock: ClockPort,
    private val sink: InputSink,
    private val zoomListener: ZoomListener,
    private val touchSlopPixels: Float,
    private val pinchSlopPixels: Float,
    private val longPressTimeoutMillis: Long,
    private val twoFingerTapTimeoutMillis: Long,
    private val doubleTapWindowMillis: Long,
    private val maxZoomScale: Float,
    pixelsPerDp: Float,
    private val flickRule: FlickRule,
) {
    private sealed interface Gesture {
        data object Idle : Gesture

        class Pressed(val start: ViewPoint, val startTimeMillis: Long) : Gesture {
            var longPressCheck: ScheduledTask? = null
        }

        class Dragging(var last: StreamPoint) : Gesture

        class TwoFingers(val centroid: ViewPoint, val spread: Float, val pointerCount: Int, val startTimeMillis: Long) : Gesture

        class Scrolling(var centroid: ViewPoint, var pointerCount: Int, val flick: FlickTracker) : Gesture {
            var heldX = 0f
            var remainderX = 0f
            var remainderY = 0f
        }

        class Panning(var centroid: ViewPoint, var pointerCount: Int) : Gesture

        class Pinching(val focus: ViewPoint, val spread: Float, val pointerCount: Int, val startZoom: StreamZoom) : Gesture

        data object Consumed : Gesture
    }

    private val lock = Any()
    private var pixelsPerDp = pixelsPerDp
    private var viewport: StreamViewport? = null
    private var zoom: StreamZoom = StreamZoom.NONE
    private var gesture: Gesture = Gesture.Idle
    private var lastTwoFingerTapMillis: Long? = null

    fun updateViewport(newViewport: StreamViewport?) {
        synchronized(lock) {
            if (newViewport == null) abandonGesture()
            if (newViewport == viewport) return
            viewport = newViewport
            if (gesture is Gesture.Panning || gesture is Gesture.Pinching) gesture = Gesture.Consumed
            applyZoom(StreamZoom.NONE)
        }
    }

    fun updateDensity(newPixelsPerDp: Float) {
        synchronized(lock) {
            pixelsPerDp = newPixelsPerDp
        }
    }

    fun resetZoom() {
        synchronized(lock) {
            applyZoom(StreamZoom.NONE)
        }
    }

    fun onTouch(sample: TouchSample) {
        synchronized(lock) {
            val base = viewport ?: return
            when (sample.action) {
                TouchAction.DOWN -> {
                    cancelGesture()
                    begin(sample)
                }
                TouchAction.MOVE -> move(sample, base)
                TouchAction.UP -> finish(sample, base.zoomed(zoom))
                TouchAction.CANCEL -> cancelGesture()
            }
        }
    }

    private fun begin(sample: TouchSample) {
        if (sample.pointerCount >= TWO_FINGERS) {
            startTwoFingers(sample, sample.eventTimeMillis)
            return
        }
        val pressed = Gesture.Pressed(sample.pointers.first(), sample.eventTimeMillis)
        gesture = pressed
        pressed.longPressCheck = clock.schedule(longPressTimeoutMillis) { onLongPressTimeout(pressed) }
    }

    private fun move(sample: TouchSample, base: StreamViewport) {
        val current = base.zoomed(zoom)
        when (val active = gesture) {
            is Gesture.Pressed -> movePressed(active, sample, current)
            is Gesture.Dragging -> moveDragging(active, sample, current)
            is Gesture.TwoFingers -> moveTwoFingers(active, sample, base)
            is Gesture.Scrolling -> moveScrolling(active, sample, current)
            is Gesture.Panning -> movePanning(active, sample, base)
            is Gesture.Pinching -> movePinching(active, sample, base)
            Gesture.Idle, Gesture.Consumed -> Unit
        }
    }

    private fun movePressed(pressed: Gesture.Pressed, sample: TouchSample, current: StreamViewport) {
        when {
            sample.pointerCount >= TWO_FINGERS -> {
                pressed.longPressCheck?.cancel()
                startTwoFingers(sample, sample.eventTimeMillis)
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
        if (sample.pointerCount >= TWO_FINGERS) {
            pointer(PointerAction.PRIMARY_UP, dragging.last)
            startTwoFingers(sample, sample.eventTimeMillis)
            return
        }
        dragTo(dragging, current.normalize(sample.pointers.first()))
    }

    private fun moveTwoFingers(pending: Gesture.TwoFingers, sample: TouchSample, base: StreamViewport) {
        if (sample.pointerCount != pending.pointerCount) {
            if (sample.pointerCount < TWO_FINGERS) {
                endTwoFingers(pending, sample.eventTimeMillis)
            } else {
                startTwoFingers(sample, pending.startTimeMillis)
            }
            return
        }
        val centroid = ViewPoint.centroid(sample.pointers)
        val spread = ViewPoint.spread(sample.pointers)
        when {
            abs(spread - pending.spread) > pinchSlopPixels -> {
                val pinching = Gesture.Pinching(pending.centroid, pending.spread, pending.pointerCount, zoom)
                gesture = pinching
                movePinching(pinching, sample, base)
            }
            centroid.distanceTo(pending.centroid) > touchSlopPixels -> {
                if (zoom.isZoomed) {
                    val panning = Gesture.Panning(pending.centroid, pending.pointerCount)
                    gesture = panning
                    movePanning(panning, sample, base)
                } else {
                    val scrolling = Gesture.Scrolling(
                        pending.centroid,
                        pending.pointerCount,
                        flickRule.track(sample.eventTimeMillis),
                    )
                    gesture = scrolling
                    moveScrolling(scrolling, sample, base.zoomed(zoom))
                }
            }
        }
    }

    private fun moveScrolling(scrolling: Gesture.Scrolling, sample: TouchSample, current: StreamViewport) {
        val centroid = ViewPoint.centroid(sample.pointers)
        if (sample.pointerCount != scrolling.pointerCount) {
            if (sample.pointerCount < TWO_FINGERS) {
                endScrolling(scrolling, sample.eventTimeMillis, current)
                gesture = Gesture.Consumed
            } else {
                scrolling.centroid = centroid
                scrolling.pointerCount = sample.pointerCount
            }
            return
        }
        val viewDeltaX = centroid.x - scrolling.centroid.x
        val viewDeltaY = centroid.y - scrolling.centroid.y
        scrolling.centroid = centroid
        scrolling.flick.add(sample.eventTimeMillis, viewDeltaX / pixelsPerDp, viewDeltaY / pixelsPerDp)
        if (scrolling.flick.holdsHorizontal) {
            scrolling.heldX += viewDeltaX
            scrollBy(scrolling, 0f, viewDeltaY, current)
        } else {
            val releasedX = scrolling.heldX + viewDeltaX
            scrolling.heldX = 0f
            scrollBy(scrolling, releasedX, viewDeltaY, current)
        }
    }

    private fun endScrolling(scrolling: Gesture.Scrolling, eventTimeMillis: Long, current: StreamViewport) {
        val direction = scrolling.flick.finish(eventTimeMillis)
        if (direction != null) {
            sink.send(InputEvent.Navigate(direction))
        } else {
            scrollBy(scrolling, scrolling.heldX, 0f, current)
        }
        scrolling.heldX = 0f
    }

    private fun scrollBy(scrolling: Gesture.Scrolling, viewDeltaX: Float, viewDeltaY: Float, current: StreamViewport) {
        val deltaX = current.streamPixelsX(viewDeltaX) + scrolling.remainderX
        val deltaY = current.streamPixelsY(viewDeltaY) + scrolling.remainderY
        val stepX = deltaX.toInt()
        val stepY = deltaY.toInt()
        scrolling.remainderX = deltaX - stepX
        scrolling.remainderY = deltaY - stepY
        if (stepX != 0 || stepY != 0) sink.send(InputEvent.Scroll(current.normalize(scrolling.centroid), stepX, stepY))
    }

    private fun movePanning(panning: Gesture.Panning, sample: TouchSample, base: StreamViewport) {
        val centroid = ViewPoint.centroid(sample.pointers)
        if (sample.pointerCount != panning.pointerCount) {
            if (sample.pointerCount < TWO_FINGERS) {
                gesture = Gesture.Consumed
            } else {
                panning.centroid = centroid
                panning.pointerCount = sample.pointerCount
            }
            return
        }
        applyZoom(base.confine(zoom.panned(centroid.x - panning.centroid.x, centroid.y - panning.centroid.y)))
        panning.centroid = centroid
    }

    private fun movePinching(pinching: Gesture.Pinching, sample: TouchSample, base: StreamViewport) {
        if (sample.pointerCount != pinching.pointerCount) {
            gesture = if (sample.pointerCount < TWO_FINGERS) {
                Gesture.Consumed
            } else {
                Gesture.Pinching(ViewPoint.centroid(sample.pointers), ViewPoint.spread(sample.pointers), sample.pointerCount, zoom)
            }
            return
        }
        if (pinching.spread <= 0f) return
        val factor = ViewPoint.spread(sample.pointers) / pinching.spread
        val focus = ViewPoint.centroid(sample.pointers)
        applyZoom(base.confine(pinching.startZoom.pinched(pinching.focus, focus, factor, maxZoomScale)))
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
            is Gesture.TwoFingers -> endTwoFingers(active, sample.eventTimeMillis)
            is Gesture.Scrolling -> endScrolling(active, sample.eventTimeMillis, current)
            is Gesture.Panning, is Gesture.Pinching, Gesture.Idle, Gesture.Consumed -> Unit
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

    private fun startTwoFingers(sample: TouchSample, startTimeMillis: Long) {
        gesture = Gesture.TwoFingers(
            ViewPoint.centroid(sample.pointers),
            ViewPoint.spread(sample.pointers),
            sample.pointerCount,
            startTimeMillis,
        )
    }

    private fun endTwoFingers(pending: Gesture.TwoFingers, eventTimeMillis: Long) {
        gesture = Gesture.Consumed
        if (eventTimeMillis - pending.startTimeMillis > twoFingerTapTimeoutMillis) return
        val previousTap = lastTwoFingerTapMillis
        if (previousTap != null && pending.startTimeMillis - previousTap <= doubleTapWindowMillis) {
            lastTwoFingerTapMillis = null
            applyZoom(StreamZoom.NONE)
        } else {
            lastTwoFingerTapMillis = eventTimeMillis
        }
    }

    private fun applyZoom(newZoom: StreamZoom) {
        if (newZoom == zoom) return
        zoom = newZoom
        zoomListener.onZoomChanged(newZoom)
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
            longPress(pressed, current.zoomed(zoom))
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
        const val TWO_FINGERS = 2
    }
}
