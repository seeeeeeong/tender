package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.Wire

internal fun MacLinkEvents.dispatch(message: Message) {
    when (message) {
        is Message.StreamStart -> onStreamStart(StreamFormat(message.widthPixels, message.heightPixels))
        is Message.VideoFrame -> onFrame(EncodedFrame(message.isKeyframe, message.presentationTimeMicros, message.data))
        is Message.Hello, is Message.ScreenChanged, is Message.FrameRendered, Message.KeyframeRequest -> Unit
    }
}

internal fun ScreenSize.toHello(): Message.Hello =
    Message.Hello(Wire.PROTOCOL_VERSION, widthPixels, heightPixels, densityDpi)

internal fun ScreenSize.toScreenChanged(): Message.ScreenChanged =
    Message.ScreenChanged(widthPixels, heightPixels, densityDpi)
