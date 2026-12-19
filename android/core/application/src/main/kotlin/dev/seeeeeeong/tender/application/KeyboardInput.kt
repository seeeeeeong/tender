package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.KeyModifiers
import dev.seeeeeeong.tender.domain.KeyboardKey

class KeyboardInput(private val sink: InputSink) {
    private var composing = ""

    fun compose(text: CharSequence) {
        composing = text.toString()
    }

    fun finishComposing() {
        val pending = composing
        composing = ""
        sendText(pending)
    }

    fun commit(text: CharSequence) {
        composing = ""
        sendText(text.toString())
    }

    fun deleteBackward(count: Int) {
        repeat(count.coerceAtLeast(0)) { press(KeyboardKey.BACKSPACE) }
    }

    fun deleteForward(count: Int) {
        repeat(count.coerceAtLeast(0)) { press(KeyboardKey.FORWARD_DELETE) }
    }

    fun press(key: KeyboardKey, modifiers: KeyModifiers = KeyModifiers.NONE) {
        sink.send(InputEvent.Key(key, modifiers))
    }

    fun reset() {
        composing = ""
    }

    private fun sendText(text: String) {
        text.split(LINE_BREAK).forEachIndexed { index, line ->
            if (index > 0) press(KeyboardKey.ENTER)
            if (line.isNotEmpty()) sink.send(InputEvent.Text(line))
        }
    }

    private companion object {
        val LINE_BREAK = Regex("\r\n|\n|\r")
    }
}
