package dev.seeeeeeong.tender

import android.view.KeyEvent
import android.view.View
import android.view.inputmethod.BaseInputConnection
import dev.seeeeeeong.tender.application.KeyboardInput
import dev.seeeeeeong.tender.domain.KeyboardKey

class MacInputConnection(
    view: View,
    private val keyboard: KeyboardInput,
    private val keys: KeyEventForwarder,
) : BaseInputConnection(view, true) {
    override fun setComposingText(text: CharSequence, newCursorPosition: Int): Boolean {
        keyboard.compose(text)
        return super.setComposingText(text, newCursorPosition)
    }

    override fun finishComposingText(): Boolean {
        keyboard.finishComposing()
        return super.finishComposingText()
    }

    override fun commitText(text: CharSequence, newCursorPosition: Int): Boolean {
        keyboard.commit(text)
        return super.commitText(text, newCursorPosition)
    }

    override fun deleteSurroundingText(beforeLength: Int, afterLength: Int): Boolean {
        keyboard.deleteBackward(beforeLength)
        keyboard.deleteForward(afterLength)
        return super.deleteSurroundingText(beforeLength, afterLength)
    }

    override fun deleteSurroundingTextInCodePoints(beforeLength: Int, afterLength: Int): Boolean {
        keyboard.deleteBackward(beforeLength)
        keyboard.deleteForward(afterLength)
        return super.deleteSurroundingTextInCodePoints(beforeLength, afterLength)
    }

    override fun sendKeyEvent(event: KeyEvent): Boolean {
        keys.forward(event)
        return true
    }

    override fun performEditorAction(actionCode: Int): Boolean {
        keyboard.press(KeyboardKey.ENTER)
        return true
    }
}
