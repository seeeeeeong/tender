package dev.seeeeeeong.tender.domain

sealed interface InputEvent {
    data class Pointer(val action: PointerAction, val position: StreamPoint) : InputEvent

    data class Scroll(val position: StreamPoint, val deltaX: Int, val deltaY: Int) : InputEvent

    data class Text(val text: String) : InputEvent

    data class Key(val key: KeyboardKey, val modifiers: KeyModifiers = KeyModifiers.NONE) : InputEvent

    data class PointerDelta(val quarterDpX: Int, val quarterDpY: Int) : InputEvent {
        init {
            require(quarterDpX in DELTA_RANGE && quarterDpY in DELTA_RANGE) {
                "Pointer delta ($quarterDpX, $quarterDpY) is outside $DELTA_RANGE"
            }
        }

        companion object {
            val DELTA_RANGE: IntRange = Short.MIN_VALUE..Short.MAX_VALUE
        }
    }

    data class CursorButton(val action: CursorAction) : InputEvent

    data class CursorScroll(val quarterDpX: Int, val quarterDpY: Int) : InputEvent

    data class Navigate(val direction: NavigationDirection) : InputEvent
}

enum class PointerAction { MOVE, PRIMARY_DOWN, PRIMARY_UP, SECONDARY_CLICK }

enum class CursorAction { PRIMARY_DOWN, PRIMARY_UP, SECONDARY_CLICK }

enum class NavigationDirection { BACK, FORWARD }

enum class KeyboardKey { BACKSPACE, ENTER, TAB, ESCAPE, LEFT, RIGHT, UP, DOWN, FORWARD_DELETE }

data class KeyModifiers(
    val shift: Boolean = false,
    val control: Boolean = false,
    val option: Boolean = false,
    val command: Boolean = false,
) {
    companion object {
        val NONE = KeyModifiers()
    }
}
