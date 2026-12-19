package dev.seeeeeeong.tender.domain

import kotlin.math.roundToInt

data class StreamViewport(
    val view: ViewRect,
    val content: ViewRect,
    val stream: StreamFormat,
) {
    init {
        require(stream.widthPixels > 0 && stream.heightPixels > 0) { "Stream size must be positive, got $stream" }
    }

    fun normalize(point: ViewPoint): StreamPoint =
        StreamPoint(
            normalizeAxis(point.x - content.left, content.width),
            normalizeAxis(point.y - content.top, content.height),
        )

    fun streamPixelsX(viewDelta: Float): Float = viewDelta * stream.widthPixels / content.width

    fun streamPixelsY(viewDelta: Float): Float = viewDelta * stream.heightPixels / content.height

    fun zoomed(zoom: StreamZoom): StreamViewport = copy(content = zoom.transform(content))

    fun confine(zoom: StreamZoom): StreamZoom {
        if (!zoom.isZoomed) return StreamZoom.NONE
        return StreamZoom(
            zoom.scale,
            confineAxis(zoom.offsetX, zoom.scale, content.left, content.width, view.left, view.width),
            confineAxis(zoom.offsetY, zoom.scale, content.top, content.height, view.top, view.height),
        )
    }

    private fun normalizeAxis(offset: Float, extent: Float): Int =
        (offset / extent * StreamPoint.MAX).roundToInt().coerceIn(0, StreamPoint.MAX)

    private fun confineAxis(
        offset: Float,
        scale: Float,
        contentStart: Float,
        contentExtent: Float,
        viewStart: Float,
        viewExtent: Float,
    ): Float {
        val zoomedExtent = contentExtent * scale
        val zoomedStart = if (zoomedExtent <= viewExtent) {
            viewStart + (viewExtent - zoomedExtent) / 2f
        } else {
            (offset + contentStart * scale).coerceIn(viewStart + viewExtent - zoomedExtent, viewStart)
        }
        return zoomedStart - contentStart * scale
    }

    companion object {
        fun filling(viewWidth: Int, viewHeight: Int, stream: StreamFormat): StreamViewport {
            val view = ViewRect(0f, 0f, viewWidth.toFloat(), viewHeight.toFloat())
            return StreamViewport(view, view, stream)
        }

        fun fitting(viewWidth: Int, viewHeight: Int, stream: StreamFormat): StreamViewport {
            val scale = minOf(
                viewWidth.toFloat() / stream.widthPixels,
                viewHeight.toFloat() / stream.heightPixels,
            )
            val width = stream.widthPixels * scale
            val height = stream.heightPixels * scale
            return StreamViewport(
                ViewRect(0f, 0f, viewWidth.toFloat(), viewHeight.toFloat()),
                ViewRect((viewWidth - width) / 2f, (viewHeight - height) / 2f, width, height),
                stream,
            )
        }
    }
}
