package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.StreamZoom

fun interface ZoomListener {
    fun onZoomChanged(zoom: StreamZoom)
}
