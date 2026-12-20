package dev.seeeeeeong.tender

import dev.seeeeeeong.tender.domain.StreamZoom
import kotlin.math.roundToInt

enum class ControlAction {
    KEYBOARD,
    ZOOM,
    DISCONNECT,
    ;

    companion object {
        fun visibleFor(zoom: StreamZoom, corner: ControlCorner): List<ControlAction> {
            val visible = entries.filter { it != ZOOM || zoom.isZoomed }
            return if (corner.isTop) visible.reversed() else visible
        }

        fun zoomScaleText(zoom: StreamZoom): String {
            val tenths = (zoom.scale * TENTHS).roundToInt()
            val whole = tenths / TENTHS
            val fraction = tenths % TENTHS
            return if (fraction == 0) "$whole" else "$whole.$fraction"
        }

        private const val TENTHS = 10
    }
}
