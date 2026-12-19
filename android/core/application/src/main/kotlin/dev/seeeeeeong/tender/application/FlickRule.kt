package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.NavigationDirection
import kotlin.math.abs

class FlickRule(
    private val minTravelDp: Float,
    private val minHorizontalRatio: Float,
    private val minSpeedDpPerSecond: Float,
    private val speedWindowMillis: Long,
    private val horizontalHoldMillis: Long,
    private val horizontalHoldVerticalDp: Float,
) {
    init {
        require(speedWindowMillis > 0) { "Speed window must be positive, got $speedWindowMillis" }
    }

    fun track(startMillis: Long): FlickTracker = FlickTracker(this, startMillis)

    internal fun endsHorizontalHold(elapsedMillis: Long, travelXDp: Float, travelYDp: Float): Boolean =
        elapsedMillis >= horizontalHoldMillis ||
            (abs(travelYDp) >= horizontalHoldVerticalDp && !isHorizontal(travelXDp, travelYDp))

    internal fun speedWindowStart(endMillis: Long): Long = endMillis - speedWindowMillis

    internal fun direction(travelXDp: Float, travelYDp: Float, windowTravelXDp: Float, windowMillis: Long): NavigationDirection? {
        if (windowMillis <= 0) return null
        val speed = abs(windowTravelXDp) * MILLIS_PER_SECOND / windowMillis
        val isFlick = abs(travelXDp) >= minTravelDp && isHorizontal(travelXDp, travelYDp) && speed >= minSpeedDpPerSecond
        return when {
            !isFlick -> null
            travelXDp > 0f -> NavigationDirection.BACK
            else -> NavigationDirection.FORWARD
        }
    }

    private fun isHorizontal(travelXDp: Float, travelYDp: Float): Boolean =
        abs(travelXDp) >= minHorizontalRatio * abs(travelYDp)

    private companion object {
        const val MILLIS_PER_SECOND = 1000f
    }
}

class FlickTracker internal constructor(private val rule: FlickRule, private val startMillis: Long) {
    private class Sample(val timeMillis: Long, val travelXDp: Float)

    private val samples = ArrayDeque<Sample>().apply { addLast(Sample(startMillis, 0f)) }
    private var travelXDp = 0f
    private var travelYDp = 0f

    var holdsHorizontal: Boolean = true
        private set

    fun add(timeMillis: Long, deltaXDp: Float, deltaYDp: Float) {
        travelXDp += deltaXDp
        travelYDp += deltaYDp
        record(timeMillis)
        if (holdsHorizontal && rule.endsHorizontalHold(timeMillis - startMillis, travelXDp, travelYDp)) {
            holdsHorizontal = false
        }
    }

    fun finish(timeMillis: Long): NavigationDirection? {
        if (!holdsHorizontal) return null
        record(timeMillis)
        val reference = samples.first()
        return rule.direction(travelXDp, travelYDp, travelXDp - reference.travelXDp, timeMillis - reference.timeMillis)
    }

    private fun record(timeMillis: Long) {
        samples.addLast(Sample(timeMillis, travelXDp))
        val windowStart = rule.speedWindowStart(timeMillis)
        while (samples.size > 1 && samples[1].timeMillis <= windowStart) samples.removeFirst()
    }
}
