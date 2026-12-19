package dev.seeeeeeong.tender

import android.view.MotionEvent
import dev.seeeeeeong.tender.application.TouchAction
import dev.seeeeeeong.tender.application.TouchSample
import dev.seeeeeeong.tender.domain.ViewPoint

object TouchSamples {
    fun from(event: MotionEvent): TouchSample? {
        val action = when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> TouchAction.DOWN
            MotionEvent.ACTION_MOVE, MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_POINTER_UP -> TouchAction.MOVE
            MotionEvent.ACTION_UP -> TouchAction.UP
            MotionEvent.ACTION_CANCEL -> TouchAction.CANCEL
            else -> return null
        }
        val liftedIndex = if (event.actionMasked == MotionEvent.ACTION_POINTER_UP) event.actionIndex else -1
        val pointers = (0 until event.pointerCount)
            .filter { it != liftedIndex }
            .map { index -> ViewPoint(event.getX(index), event.getY(index)) }
        return TouchSample(action, pointers, event.eventTime)
    }
}
