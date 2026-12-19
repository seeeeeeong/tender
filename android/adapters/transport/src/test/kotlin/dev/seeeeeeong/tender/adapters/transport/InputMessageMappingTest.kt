package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.domain.CursorAction
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.KeyModifiers
import dev.seeeeeeong.tender.domain.KeyboardKey
import dev.seeeeeeong.tender.domain.NavigationDirection
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.StreamPoint
import dev.seeeeeeong.tender.protocol.Message
import kotlin.test.Test
import kotlin.test.assertEquals

class InputMessageMappingTest {
    @Test
    fun mapsPointerActionsToWireCodes() {
        val position = StreamPoint(32768, 16384)
        assertEquals(
            listOf(0, 1, 2, 3),
            PointerAction.entries.map { action ->
                (InputEvent.Pointer(action, position).toMessage() as Message.Pointer).action
            },
        )
        assertEquals(
            Message.Pointer(Message.Pointer.ACTION_PRIMARY_DOWN, 32768, 16384),
            InputEvent.Pointer(PointerAction.PRIMARY_DOWN, position).toMessage(),
        )
    }

    @Test
    fun mapsScrollWithSignedDeltas() {
        assertEquals(
            Message.Scroll(32768, 32768, -10, 40),
            InputEvent.Scroll(StreamPoint(32768, 32768), -10, 40).toMessage(),
        )
    }

    @Test
    fun mapsTextInput() {
        assertEquals(Message.TextInput("한abc"), InputEvent.Text("한abc").toMessage())
    }

    @Test
    fun mapsKeysToWireCodes() {
        assertEquals(
            (1..9).toList(),
            KeyboardKey.entries.map { key -> (InputEvent.Key(key).toMessage() as Message.KeyInput).key },
        )
    }

    @Test
    fun mapsPointerDeltaInQuarterDp() {
        assertEquals(Message.PointerDelta(-10, 40), InputEvent.PointerDelta(-10, 40).toMessage())
    }

    @Test
    fun mapsCursorButtonsToWireCodes() {
        assertEquals(
            listOf(1, 2, 3),
            CursorAction.entries.map { action -> (InputEvent.CursorButton(action).toMessage() as Message.CursorButton).action },
        )
    }

    @Test
    fun mapsCursorScrollWithSignedDeltas() {
        assertEquals(Message.CursorScroll(0, -80), InputEvent.CursorScroll(0, -80).toMessage())
    }

    @Test
    fun mapsNavigationDirectionsToWireCodes() {
        assertEquals(
            listOf(1, 2),
            NavigationDirection.entries.map { direction -> (InputEvent.Navigate(direction).toMessage() as Message.Navigate).direction },
        )
    }

    @Test
    fun mapsModifiersToBitmask() {
        fun mask(modifiers: KeyModifiers) =
            (InputEvent.Key(KeyboardKey.ENTER, modifiers).toMessage() as Message.KeyInput).modifiers
        assertEquals(0, mask(KeyModifiers.NONE))
        assertEquals(1, mask(KeyModifiers(shift = true)))
        assertEquals(2, mask(KeyModifiers(control = true)))
        assertEquals(4, mask(KeyModifiers(option = true)))
        assertEquals(8, mask(KeyModifiers(command = true)))
        assertEquals(9, mask(KeyModifiers(shift = true, command = true)))
    }
}
