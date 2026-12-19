package dev.seeeeeeong.tender

import android.view.KeyEvent
import dev.seeeeeeong.tender.application.KeyboardInput

class KeyEventForwarder(private val keyboard: KeyboardInput) {
    fun forward(event: KeyEvent): Boolean {
        val key = KeyEventMapping.key(event.keyCode)
        if (key != null) {
            if (event.action == KeyEvent.ACTION_DOWN) keyboard.press(key, KeyEventMapping.modifiers(event.metaState))
            return true
        }
        val text = KeyEventMapping.typedText(event.unicodeChar, event.metaState) ?: return false
        if (event.action == KeyEvent.ACTION_DOWN) keyboard.commit(text)
        return true
    }
}
