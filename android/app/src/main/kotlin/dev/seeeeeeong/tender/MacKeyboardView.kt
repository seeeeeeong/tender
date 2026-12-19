package dev.seeeeeeong.tender

import android.content.Context
import android.text.InputType
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection
import android.view.inputmethod.InputMethodManager
import dev.seeeeeeong.tender.application.KeyboardInput

class MacKeyboardView(
    context: Context,
    private val keyboard: KeyboardInput,
    private val keys: KeyEventForwarder,
) : View(context) {
    private val inputMethods = context.getSystemService(InputMethodManager::class.java)

    init {
        isFocusable = true
        isFocusableInTouchMode = true
    }

    override fun onCheckIsTextEditor(): Boolean = true

    override fun onCreateInputConnection(outAttrs: EditorInfo): InputConnection {
        outAttrs.inputType = InputType.TYPE_CLASS_TEXT or
            InputType.TYPE_TEXT_FLAG_MULTI_LINE or
            InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
        outAttrs.imeOptions = EditorInfo.IME_ACTION_NONE or
            EditorInfo.IME_FLAG_NO_EXTRACT_UI or
            EditorInfo.IME_FLAG_NO_FULLSCREEN or
            EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING
        outAttrs.initialSelStart = 0
        outAttrs.initialSelEnd = 0
        keyboard.reset()
        return MacInputConnection(this, keyboard, keys)
    }

    fun show() {
        requestFocus()
        inputMethods?.restartInput(this)
        inputMethods?.showSoftInput(this, 0)
    }

    fun hide() {
        if (!hasFocus()) return
        inputMethods?.hideSoftInputFromWindow(windowToken, 0)
        clearFocus()
    }
}
