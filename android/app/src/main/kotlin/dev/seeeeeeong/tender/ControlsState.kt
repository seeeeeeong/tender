package dev.seeeeeeong.tender

data class ControlsAppearance(val expanded: Boolean, val labelsVisible: Boolean, val dimmed: Boolean)

class ControlsState(private val idleFadeMillis: Long, private val labelVisibleMillis: Long) {
    var isExpanded: Boolean = false
        private set
    private var lastInteractionMillis = 0L
    private var expandedAtMillis = 0L

    fun interact(nowMillis: Long) {
        lastInteractionMillis = nowMillis
    }

    fun toggle(nowMillis: Long) {
        if (isExpanded) collapse(nowMillis) else expand(nowMillis)
    }

    fun expand(nowMillis: Long) {
        isExpanded = true
        expandedAtMillis = nowMillis
        interact(nowMillis)
    }

    fun collapse(nowMillis: Long) {
        isExpanded = false
        interact(nowMillis)
    }

    fun appearance(nowMillis: Long): ControlsAppearance = ControlsAppearance(
        expanded = isExpanded,
        labelsVisible = isExpanded && nowMillis < labelsHideAtMillis(),
        dimmed = !isExpanded && nowMillis >= dimAtMillis(),
    )

    fun nextChangeAtMillis(nowMillis: Long): Long? {
        val next = if (isExpanded) labelsHideAtMillis() else dimAtMillis()
        return next.takeIf { it > nowMillis }
    }

    private fun labelsHideAtMillis(): Long = expandedAtMillis + labelVisibleMillis

    private fun dimAtMillis(): Long = lastInteractionMillis + idleFadeMillis
}
