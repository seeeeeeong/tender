package dev.seeeeeeong.tender.domain

data class StreamZoom(val scale: Float, val offsetX: Float, val offsetY: Float) {
    init {
        require(scale >= MIN_SCALE) { "Zoom scale must be at least $MIN_SCALE, got $scale" }
    }

    val isZoomed: Boolean get() = scale > MIN_SCALE

    fun transform(rect: ViewRect): ViewRect =
        ViewRect(offsetX + rect.left * scale, offsetY + rect.top * scale, rect.width * scale, rect.height * scale)

    fun pinched(from: ViewPoint, to: ViewPoint, factor: Float, maxScale: Float): StreamZoom {
        val newScale = (scale * factor).coerceIn(MIN_SCALE, maxOf(maxScale, MIN_SCALE))
        val ratio = newScale / scale
        return StreamZoom(newScale, to.x - (from.x - offsetX) * ratio, to.y - (from.y - offsetY) * ratio)
    }

    fun towards(target: StreamZoom, fraction: Float): StreamZoom {
        val progress = fraction.coerceIn(0f, 1f)
        return StreamZoom(
            scale + (target.scale - scale) * progress,
            offsetX + (target.offsetX - offsetX) * progress,
            offsetY + (target.offsetY - offsetY) * progress,
        )
    }

    fun panned(deltaX: Float, deltaY: Float): StreamZoom = copy(offsetX = offsetX + deltaX, offsetY = offsetY + deltaY)

    companion object {
        const val MIN_SCALE: Float = 1f
        val NONE: StreamZoom = StreamZoom(MIN_SCALE, 0f, 0f)
    }
}
