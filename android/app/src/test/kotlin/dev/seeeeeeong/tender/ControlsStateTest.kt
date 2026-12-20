package dev.seeeeeeong.tender

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ControlsStateTest {
    private val state = ControlsState(idleFadeMillis = 3_000L, labelVisibleMillis = 2_000L)

    @Test
    fun dimsAfterIdleWhileCollapsed() {
        state.interact(1_000L)
        assertEquals(ControlsAppearance(expanded = false, labelsVisible = false, dimmed = false), state.appearance(3_999L))
        assertEquals(ControlsAppearance(expanded = false, labelsVisible = false, dimmed = true), state.appearance(4_000L))
    }

    @Test
    fun interactionWakesTheDot() {
        state.interact(0L)
        state.interact(5_000L)
        assertEquals(false, state.appearance(6_000L).dimmed)
        assertEquals(8_000L, state.nextChangeAtMillis(6_000L))
    }

    @Test
    fun showsLabelsBrieflyAfterExpanding() {
        state.toggle(10_000L)
        assertEquals(ControlsAppearance(expanded = true, labelsVisible = true, dimmed = false), state.appearance(11_999L))
        assertEquals(ControlsAppearance(expanded = true, labelsVisible = false, dimmed = false), state.appearance(12_000L))
        assertEquals(12_000L, state.nextChangeAtMillis(10_500L))
    }

    @Test
    fun neverDimsWhileExpanded() {
        state.expand(0L)
        assertEquals(false, state.appearance(60_000L).dimmed)
        assertNull(state.nextChangeAtMillis(60_000L))
    }

    @Test
    fun collapsingRestartsTheIdleTimer() {
        state.expand(0L)
        state.toggle(9_000L)
        assertEquals(ControlsAppearance(expanded = false, labelsVisible = false, dimmed = false), state.appearance(11_000L))
        assertEquals(12_000L, state.nextChangeAtMillis(11_000L))
        assertNull(state.nextChangeAtMillis(12_000L))
    }
}
