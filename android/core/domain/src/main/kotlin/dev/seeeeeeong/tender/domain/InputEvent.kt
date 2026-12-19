package dev.seeeeeeong.tender.domain

sealed interface InputEvent {
    data class Pointer(val action: PointerAction, val position: StreamPoint) : InputEvent

    data class Scroll(val position: StreamPoint, val deltaX: Int, val deltaY: Int) : InputEvent

    data class Text(val text: String) : InputEvent

    data class Key(val key: KeyboardKey, val modifiers: KeyModifiers = KeyModifiers.NONE) : InputEvent

    data class Navigate(val direction: NavigationDirection) : InputEvent
}

enum class PointerAction { MOVE, PRIMARY_DOWN, PRIMARY_UP, SECONDARY_CLICK }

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
