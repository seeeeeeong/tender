package dev.seeeeeeong.tender.domain

import kotlin.math.hypot
import kotlin.math.roundToInt

data class ViewPoint(val x: Float, val y: Float) {
    fun distanceTo(other: ViewPoint): Float = hypot(x - other.x, y - other.y)

    companion object {
        fun centroid(points: List<ViewPoint>): ViewPoint {
            require(points.isNotEmpty()) { "Centroid needs at least one point" }
            return ViewPoint(points.map(ViewPoint::x).average().toFloat(), points.map(ViewPoint::y).average().toFloat())
        }

        fun spread(points: List<ViewPoint>): Float {
            val center = centroid(points)
            return 2f * points.map { it.distanceTo(center) }.average().toFloat()
        }
    }
}

data class ViewRect(val left: Float, val top: Float, val width: Float, val height: Float) {
    init {
        require(width > 0f && height > 0f) { "View rect must have a positive size, got $width x $height" }
    }

    fun pixelBounds(): PixelBounds =
        PixelBounds(left.roundToInt(), top.roundToInt(), (left + width).roundToInt(), (top + height).roundToInt())
}
