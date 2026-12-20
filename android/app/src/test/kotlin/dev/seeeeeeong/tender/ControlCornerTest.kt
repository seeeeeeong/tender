package dev.seeeeeeong.tender

import kotlin.test.Test
import kotlin.test.assertEquals

class ControlCornerTest {
    @Test
    fun snapsToTheNearestCorner() {
        assertEquals(ControlCorner.TOP_LEFT, ControlCorner.nearest(10f, 20f, 400f, 800f))
        assertEquals(ControlCorner.TOP_RIGHT, ControlCorner.nearest(390f, 399f, 400f, 800f))
        assertEquals(ControlCorner.BOTTOM_LEFT, ControlCorner.nearest(199f, 401f, 400f, 800f))
        assertEquals(ControlCorner.BOTTOM_RIGHT, ControlCorner.nearest(380f, 790f, 400f, 800f))
    }

    @Test
    fun theCenterSnapsToTheBottomRight() {
        assertEquals(ControlCorner.BOTTOM_RIGHT, ControlCorner.nearest(200f, 400f, 400f, 800f))
    }

    @Test
    fun readsAStoredCornerAndFallsBackToTheDefault() {
        assertEquals(ControlCorner.TOP_LEFT, ControlCorner.named("TOP_LEFT"))
        assertEquals(ControlCorner.BOTTOM_RIGHT, ControlCorner.named(null))
        assertEquals(ControlCorner.BOTTOM_RIGHT, ControlCorner.named("MIDDLE"))
    }
}
