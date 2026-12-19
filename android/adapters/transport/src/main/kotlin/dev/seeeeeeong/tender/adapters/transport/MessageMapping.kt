package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.domain.CursorAction
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.KeyModifiers
import dev.seeeeeeong.tender.domain.KeyboardKey
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.NavigationDirection
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.Wire

internal fun MacLinkEvents.dispatch(message: Message) {
    when (message) {
        is Message.StreamStart -> onStreamStart(StreamFormat(message.widthPixels, message.heightPixels))
        is Message.VideoFrame -> onFrame(EncodedFrame(message.isKeyframe, message.presentationTimeMicros, message.data))
        is Message.Hello,
        is Message.ScreenChanged,
        is Message.FrameRendered,
        Message.KeyframeRequest,
        is Message.Pointer,
        is Message.Scroll,
        is Message.TextInput,
        is Message.KeyInput,
        is Message.Addresses,
        is Message.DeviceName,
        is Message.PointerDelta,
        is Message.CursorButton,
        is Message.CursorScroll,
        is Message.Navigate,
        is Message.AuthHello,
        is Message.AuthChallenge,
        is Message.AuthProof,
        is Message.AuthRejected,
        is Message.Sealed,
        -> Unit
    }
}

internal fun ScreenSize.toHello(): Message.Hello =
    Message.Hello(Wire.HELLO_VERSION, widthPixels, heightPixels, densityDpi)

internal fun ScreenSize.toScreenChanged(): Message.ScreenChanged =
    Message.ScreenChanged(widthPixels, heightPixels, densityDpi)

internal fun List<NetworkAddress>.toAddresses(port: Int): Message.Addresses =
    Message.Addresses(port, take(Message.Addresses.MAX_COUNT).map(NetworkAddress::toByteArray))

internal fun InputEvent.toMessage(): Message = when (this) {
    is InputEvent.Pointer -> Message.Pointer(action.wireCode, position.x, position.y)
    is InputEvent.Scroll -> Message.Scroll(position.x, position.y, deltaX, deltaY)
    is InputEvent.Text -> Message.TextInput(text)
    is InputEvent.Key -> Message.KeyInput(key.wireCode, modifiers.wireMask)
    is InputEvent.PointerDelta -> Message.PointerDelta(quarterDpX, quarterDpY)
    is InputEvent.CursorButton -> Message.CursorButton(action.wireCode)
    is InputEvent.CursorScroll -> Message.CursorScroll(quarterDpX, quarterDpY)
    is InputEvent.Navigate -> Message.Navigate(direction.wireCode)
}

private val PointerAction.wireCode: Int
    get() = when (this) {
        PointerAction.MOVE -> Message.Pointer.ACTION_MOVE
        PointerAction.PRIMARY_DOWN -> Message.Pointer.ACTION_PRIMARY_DOWN
        PointerAction.PRIMARY_UP -> Message.Pointer.ACTION_PRIMARY_UP
        PointerAction.SECONDARY_CLICK -> Message.Pointer.ACTION_SECONDARY_CLICK
    }

private val CursorAction.wireCode: Int
    get() = when (this) {
        CursorAction.PRIMARY_DOWN -> Message.CursorButton.ACTION_PRIMARY_DOWN
        CursorAction.PRIMARY_UP -> Message.CursorButton.ACTION_PRIMARY_UP
        CursorAction.SECONDARY_CLICK -> Message.CursorButton.ACTION_SECONDARY_CLICK
    }

private val NavigationDirection.wireCode: Int
    get() = when (this) {
        NavigationDirection.BACK -> Message.Navigate.DIRECTION_BACK
        NavigationDirection.FORWARD -> Message.Navigate.DIRECTION_FORWARD
    }

private val KeyboardKey.wireCode: Int
    get() = when (this) {
        KeyboardKey.BACKSPACE -> Message.KeyInput.KEY_BACKSPACE
        KeyboardKey.ENTER -> Message.KeyInput.KEY_ENTER
        KeyboardKey.TAB -> Message.KeyInput.KEY_TAB
        KeyboardKey.ESCAPE -> Message.KeyInput.KEY_ESCAPE
        KeyboardKey.LEFT -> Message.KeyInput.KEY_LEFT
        KeyboardKey.RIGHT -> Message.KeyInput.KEY_RIGHT
        KeyboardKey.UP -> Message.KeyInput.KEY_UP
        KeyboardKey.DOWN -> Message.KeyInput.KEY_DOWN
        KeyboardKey.FORWARD_DELETE -> Message.KeyInput.KEY_FORWARD_DELETE
    }

private val KeyModifiers.wireMask: Int
    get() = (if (shift) Message.KeyInput.MODIFIER_SHIFT else 0) or
        (if (control) Message.KeyInput.MODIFIER_CONTROL else 0) or
        (if (option) Message.KeyInput.MODIFIER_OPTION else 0) or
        (if (command) Message.KeyInput.MODIFIER_COMMAND else 0)
