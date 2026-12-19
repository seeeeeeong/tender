package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.ViewPoint

enum class TouchAction { DOWN, MOVE, UP, CANCEL }

data class TouchSample(
    val action: TouchAction,
    val pointers: List<ViewPoint>,
    val eventTimeMillis: Long,
) {
    init {
        require(action == TouchAction.CANCEL || pointers.isNotEmpty()) { "$action sample needs at least one pointer" }
    }

    val pointerCount: Int get() = pointers.size
}

fun interface InputSink {
    fun send(event: InputEvent)
}
