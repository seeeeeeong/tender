package dev.seeeeeeong.tender.domain

data class PixelBounds(val left: Int, val top: Int, val right: Int, val bottom: Int) {
    val width: Int get() = right - left

    val height: Int get() = bottom - top
}
