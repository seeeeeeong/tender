package dev.seeeeeeong.tender

import android.view.KeyCharacterMap
import android.view.KeyEvent
import dev.seeeeeeong.tender.domain.KeyModifiers
import dev.seeeeeeong.tender.domain.KeyboardKey

object KeyEventMapping {
    fun key(keyCode: Int): KeyboardKey? = when (keyCode) {
        KeyEvent.KEYCODE_DEL -> KeyboardKey.BACKSPACE
        KeyEvent.KEYCODE_FORWARD_DEL -> KeyboardKey.FORWARD_DELETE
        KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> KeyboardKey.ENTER
        KeyEvent.KEYCODE_TAB -> KeyboardKey.TAB
        KeyEvent.KEYCODE_ESCAPE -> KeyboardKey.ESCAPE
        KeyEvent.KEYCODE_DPAD_LEFT -> KeyboardKey.LEFT
        KeyEvent.KEYCODE_DPAD_RIGHT -> KeyboardKey.RIGHT
        KeyEvent.KEYCODE_DPAD_UP -> KeyboardKey.UP
        KeyEvent.KEYCODE_DPAD_DOWN -> KeyboardKey.DOWN
        else -> null
    }

    fun modifiers(metaState: Int): KeyModifiers = KeyModifiers(
        shift = metaState and KeyEvent.META_SHIFT_ON != 0,
        control = metaState and KeyEvent.META_CTRL_ON != 0,
        option = metaState and KeyEvent.META_ALT_ON != 0,
        command = metaState and KeyEvent.META_META_ON != 0,
    )

    fun typedText(unicodeChar: Int, metaState: Int): String? {
        if (unicodeChar == 0 || unicodeChar and KeyCharacterMap.COMBINING_ACCENT != 0) return null
        if (metaState and (KeyEvent.META_CTRL_ON or KeyEvent.META_META_ON) != 0) return null
        if (Character.isISOControl(unicodeChar)) return null
        return String(Character.toChars(unicodeChar))
    }
}
