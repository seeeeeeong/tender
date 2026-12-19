package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.NavigationDirection
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class FlickRuleTest {
    private val rule = FlickRule(
        minTravelDp = 80f,
        minHorizontalRatio = 2.5f,
        minSpeedDpPerSecond = 600f,
        speedWindowMillis = 100,
        horizontalHoldMillis = 250,
        horizontalHoldVerticalDp = 24f,
    )

    private fun tracker(vararg steps: Triple<Long, Float, Float>): FlickTracker =
        rule.track(0).apply { steps.forEach { (time, deltaX, deltaY) -> add(time, deltaX, deltaY) } }

    @Test
    fun fastRightFlickGoesBack() {
        val flick = tracker(Triple(20, 30f, 0f), Triple(40, 40f, 2f), Triple(60, 40f, -1f))
        assertEquals(NavigationDirection.BACK, flick.finish(70))
    }

    @Test
    fun fastLeftFlickGoesForward() {
        val flick = tracker(Triple(20, -30f, 0f), Triple(40, -40f, 0f), Triple(60, -40f, 0f))
        assertEquals(NavigationDirection.FORWARD, flick.finish(70))
    }

    @Test
    fun shortFastTravelIsNotAFlick() {
        val flick = tracker(Triple(20, 30f, 0f), Triple(40, 40f, 0f))
        assertNull(flick.finish(50))
    }

    @Test
    fun slowSteadyDragIsNotAFlick() {
        val flick = tracker(Triple(60, 25f, 0f), Triple(120, 25f, 0f), Triple(180, 25f, 0f), Triple(240, 25f, 0f))
        assertTrue(flick.holdsHorizontal)
        assertNull(flick.finish(245))
    }

    @Test
    fun stoppingBeforeLiftIsNotAFlick() {
        val flick = tracker(Triple(20, 50f, 0f), Triple(40, 60f, 0f))
        assertNull(flick.finish(160))
    }

    @Test
    fun speedIsMeasuredOverTheLastWindowOnly() {
        val flick = tracker(
            Triple(50, 5f, 0f),
            Triple(100, 5f, 0f),
            Triple(150, 5f, 0f),
            Triple(200, 25f, 0f),
            Triple(240, 60f, 0f),
        )
        assertEquals(NavigationDirection.BACK, flick.finish(240))
    }

    @Test
    fun mostlyVerticalTravelReleasesTheHoldAndIsNotAFlick() {
        val flick = tracker(Triple(20, 40f, 10f))
        assertTrue(flick.holdsHorizontal)
        flick.add(40, 20f, 25f)
        assertFalse(flick.holdsHorizontal)
        assertNull(flick.finish(50))
    }

    @Test
    fun horizontalTravelKeepsTheHoldDespiteVerticalDrift() {
        val flick = tracker(Triple(20, 70f, 12f), Triple(40, 50f, 14f))
        assertTrue(flick.holdsHorizontal)
        assertEquals(NavigationDirection.BACK, flick.finish(50))
    }

    @Test
    fun timeBudgetReleasesTheHoldAndRulesOutAFlick() {
        val flick = tracker(Triple(100, 2f, 0f), Triple(249, 2f, 0f))
        assertTrue(flick.holdsHorizontal)
        flick.add(250, 2f, 0f)
        assertFalse(flick.holdsHorizontal)
        flick.add(300, 150f, 0f)
        assertNull(flick.finish(310))
    }
}
