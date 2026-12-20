package dev.seeeeeeong.tender

data class StatusLayout(val compact: Boolean, val stackedButtons: Boolean) {
    companion object {
        const val COMPACT_WIDTH_DP: Float = 480f
        const val COMPACT_HEIGHT_DP: Float = 560f
        const val STACKED_WIDTH_DP: Float = 420f

        fun forWindow(widthDp: Float, heightDp: Float): StatusLayout = StatusLayout(
            compact = widthDp < COMPACT_WIDTH_DP || heightDp < COMPACT_HEIGHT_DP,
            stackedButtons = widthDp < STACKED_WIDTH_DP,
        )
    }
}
