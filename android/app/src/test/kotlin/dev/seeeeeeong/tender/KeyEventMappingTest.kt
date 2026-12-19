package dev.seeeeeeong.tender

import android.view.KeyCharacterMap
import android.view.KeyEvent
import dev.seeeeeeong.tender.domain.KeyModifiers
import dev.seeeeeeong.tender.domain.KeyboardKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class KeyEventMappingTest {
    @Test
    fun mapsEditingAndNavigationKeys() {
        val expected = mapOf(
            KeyEvent.KEYCODE_DEL to KeyboardKey.BACKSPACE,
            KeyEvent.KEYCODE_FORWARD_DEL to KeyboardKey.FORWARD_DELETE,
            KeyEvent.KEYCODE_ENTER to KeyboardKey.ENTER,
            KeyEvent.KEYCODE_NUMPAD_ENTER to KeyboardKey.ENTER,
            KeyEvent.KEYCODE_TAB to KeyboardKey.TAB,
            KeyEvent.KEYCODE_ESCAPE to KeyboardKey.ESCAPE,
            KeyEvent.KEYCODE_DPAD_LEFT to KeyboardKey.LEFT,
            KeyEvent.KEYCODE_DPAD_RIGHT to KeyboardKey.RIGHT,
            KeyEvent.KEYCODE_DPAD_UP to KeyboardKey.UP,
            KeyEvent.KEYCODE_DPAD_DOWN to KeyboardKey.DOWN,
        )
        expected.forEach { (keyCode, key) -> assertEquals(key, KeyEventMapping.key(keyCode), "keyCode $keyCode") }
    }

    @Test
    fun leavesOtherKeysUnmapped() {
        assertNull(KeyEventMapping.key(KeyEvent.KEYCODE_A))
        assertNull(KeyEventMapping.key(KeyEvent.KEYCODE_BACK))
        assertNull(KeyEventMapping.key(KeyEvent.KEYCODE_VOLUME_UP))
    }

    @Test
    fun mapsMetaStateToModifiers() {
        assertEquals(KeyModifiers.NONE, KeyEventMapping.modifiers(0))
        assertEquals(KeyModifiers(shift = true), KeyEventMapping.modifiers(KeyEvent.META_SHIFT_ON or KeyEvent.META_SHIFT_LEFT_ON))
        assertEquals(KeyModifiers(control = true), KeyEventMapping.modifiers(KeyEvent.META_CTRL_ON or KeyEvent.META_CTRL_RIGHT_ON))
        assertEquals(KeyModifiers(option = true), KeyEventMapping.modifiers(KeyEvent.META_ALT_ON))
        assertEquals(KeyModifiers(command = true), KeyEventMapping.modifiers(KeyEvent.META_META_ON))
        assertEquals(
            KeyModifiers(shift = true, control = true, option = true, command = true),
            KeyEventMapping.modifiers(
                KeyEvent.META_SHIFT_ON or KeyEvent.META_CTRL_ON or KeyEvent.META_ALT_ON or KeyEvent.META_META_ON,
            ),
        )
    }

    @Test
    fun typesPrintableCharacters() {
        assertEquals("a", KeyEventMapping.typedText('a'.code, 0))
        assertEquals("A", KeyEventMapping.typedText('A'.code, KeyEvent.META_SHIFT_ON))
        assertEquals(" ", KeyEventMapping.typedText(' '.code, 0))
        assertEquals("é", KeyEventMapping.typedText('é'.code, KeyEvent.META_ALT_ON))
    }

    @Test
    fun doesNotTypeShortcutsControlCharactersOrDeadKeys() {
        assertNull(KeyEventMapping.typedText(0, 0))
        assertNull(KeyEventMapping.typedText('c'.code, KeyEvent.META_CTRL_ON))
        assertNull(KeyEventMapping.typedText('c'.code, KeyEvent.META_META_ON))
        assertNull(KeyEventMapping.typedText('\n'.code, 0))
        assertNull(KeyEventMapping.typedText('`'.code or KeyCharacterMap.COMBINING_ACCENT, 0))
    }
}
