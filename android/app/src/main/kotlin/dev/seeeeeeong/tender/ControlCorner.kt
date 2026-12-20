package dev.seeeeeeong.tender

enum class ControlCorner(val isTop: Boolean, val isLeft: Boolean) {
    TOP_LEFT(isTop = true, isLeft = true),
    TOP_RIGHT(isTop = true, isLeft = false),
    BOTTOM_LEFT(isTop = false, isLeft = true),
    BOTTOM_RIGHT(isTop = false, isLeft = false),
    ;

    companion object {
        val DEFAULT: ControlCorner = BOTTOM_RIGHT

        fun nearest(x: Float, y: Float, width: Float, height: Float): ControlCorner {
            val top = y < height / 2f
            val left = x < width / 2f
            return entries.first { it.isTop == top && it.isLeft == left }
        }

        fun named(name: String?): ControlCorner = entries.firstOrNull { it.name == name } ?: DEFAULT
    }
}
