package dev.seeeeeeong.tender.domain

import kotlin.math.roundToInt

data class StreamViewport(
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

    private fun normalizeAxis(offset: Float, extent: Float): Int =
        (offset / extent * StreamPoint.MAX).roundToInt().coerceIn(0, StreamPoint.MAX)

    companion object {
        fun filling(viewWidth: Int, viewHeight: Int, stream: StreamFormat): StreamViewport =
            StreamViewport(ViewRect(0f, 0f, viewWidth.toFloat(), viewHeight.toFloat()), stream)

        fun fitting(viewWidth: Int, viewHeight: Int, stream: StreamFormat): StreamViewport {
            val scale = minOf(
                viewWidth.toFloat() / stream.widthPixels,
                viewHeight.toFloat() / stream.heightPixels,
            )
            val width = stream.widthPixels * scale
            val height = stream.heightPixels * scale
            return StreamViewport(
                ViewRect((viewWidth - width) / 2f, (viewHeight - height) / 2f, width, height),
                stream,
            )
        }
    }
}
