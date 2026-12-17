package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.StreamFormat

sealed interface ViewerState {
    data object Listening : ViewerState
    data object Connected : ViewerState
    data class Streaming(val format: StreamFormat) : ViewerState
}

fun interface ViewerStateListener {
    fun onViewerStateChanged(state: ViewerState)
}
