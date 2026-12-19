package dev.seeeeeeong.tender.protocol

import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class MessageDecoderTest {
    private val hello = Message.Hello(1, 2184, 1968, 374)
    private val streamStart = Message.StreamStart(2184, 1968)
    private val frame = Message.VideoFrame.of(true, 42, ByteArray(3000) { it.toByte() })

    @Test
    fun decodesMessagesSplitAcrossChunks() {
        val bytes = MessageEncoder.encode(hello) + MessageEncoder.encode(streamStart) + MessageEncoder.encode(frame)
        listOf(1, 2, 3, 7, 64, 1000).forEach { chunkSize ->
            val decoder = MessageDecoder()
            val decoded = bytes.toList().chunked(chunkSize).flatMap { decoder.feed(it.toByteArray()) }
            assertEquals(listOf(hello, streamStart, frame), decoded, "chunk size $chunkSize")
        }
    }

    @Test
    fun decodesPhoneToMacMessagesSplitAcrossChunks() {
        val messages = listOf(
            hello,
            Message.FrameRendered(123_456_789),
            Message.KeyframeRequest,
            Message.ScreenChanged(2520, 1080, 374),
            Message.KeyframeRequest,
        )
        val bytes = messages.map(MessageEncoder::encode).reduce(ByteArray::plus)
        val decoder = MessageDecoder()
        val decoded = bytes.toList().chunked(3).flatMap { decoder.feed(it.toByteArray()) }
        assertEquals(messages, decoded)
    }

    @Test
    fun decodesInputMessagesSplitAcrossChunks() {
        val messages = listOf(
            Message.Pointer(Message.Pointer.ACTION_MOVE, 0, 65535),
            Message.Scroll(65535, 0, Int.MIN_VALUE, Int.MAX_VALUE),
            Message.TextInput("가나다 😀"),
            Message.TextInput(""),
            Message.KeyInput(Message.KeyInput.KEY_FORWARD_DELETE, 0x0F),
            Message.PointerDelta(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()),
            Message.CursorButton(Message.CursorButton.ACTION_SECONDARY_CLICK),
            Message.CursorScroll(Int.MIN_VALUE, Int.MAX_VALUE),
            Message.Navigate(Message.Navigate.DIRECTION_BACK),
            Message.Navigate(Message.Navigate.DIRECTION_FORWARD),
        )
        val bytes = messages.map(MessageEncoder::encode).reduce(ByteArray::plus)
        val decoder = MessageDecoder()
        val decoded = bytes.toList().chunked(2).flatMap { decoder.feed(it.toByteArray()) }
        assertEquals(messages, decoded)
    }

    @Test
    fun encodesTextInputAsUtf8() {
        val encoded = MessageEncoder.encode(Message.TextInput("é"))
        assertContentEquals(byteArrayOf(Wire.TYPE_TEXT_INPUT.toByte(), 0, 0, 0, 2, 0xC3.toByte(), 0xA9.toByte()), encoded)
    }

    @Test
    fun rejectsPointerWithWrongPayloadLength() {
        val shortPointer = byteArrayOf(Wire.TYPE_POINTER.toByte(), 0, 0, 0, 4, 0, 0, 0, 0)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(shortPointer) }
    }

    @Test
    fun rejectsTrackpadMessagesWithWrongPayloadLength() {
        val shortDelta = byteArrayOf(Wire.TYPE_POINTER_DELTA.toByte(), 0, 0, 0, 2, 0, 0)
        val longButton = byteArrayOf(Wire.TYPE_CURSOR_BUTTON.toByte(), 0, 0, 0, 2, 1, 0)
        val shortScroll = byteArrayOf(Wire.TYPE_CURSOR_SCROLL.toByte(), 0, 0, 0, 4, 0, 0, 0, 0)
        val emptyNavigate = byteArrayOf(Wire.TYPE_NAVIGATE.toByte(), 0, 0, 0, 0)
        val longNavigate = byteArrayOf(Wire.TYPE_NAVIGATE.toByte(), 0, 0, 0, 2, 1, 0)
        listOf(shortDelta, longButton, shortScroll, emptyNavigate, longNavigate).forEach { bytes ->
            assertFailsWith<ProtocolException> { MessageDecoder().feed(bytes) }
        }
    }

    @Test
    fun rejectsKeyframeRequestWithPayload() {
        val keyframeRequestWithPayload = byteArrayOf(Wire.TYPE_KEYFRAME_REQUEST.toByte(), 0, 0, 0, 1, 0)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(keyframeRequestWithPayload) }
    }

    @Test
    fun decodesSeveralMessagesFromOneChunk() {
        val bytes = MessageEncoder.encode(streamStart) + MessageEncoder.encode(frame)
        assertEquals(listOf(streamStart, frame), MessageDecoder().feed(bytes))
    }

    @Test
    fun respectsOffsetAndLength() {
        val encoded = MessageEncoder.encode(streamStart)
        val padded = byteArrayOf(9, 9) + encoded + byteArrayOf(9)
        assertEquals(listOf(streamStart), MessageDecoder().feed(padded, 2, encoded.size))
    }

    @Test
    fun yieldsNothingUntilMessageIsComplete() {
        val bytes = MessageEncoder.encode(streamStart)
        val decoder = MessageDecoder()
        assertTrue(decoder.feed(bytes.copyOfRange(0, bytes.size - 1)).isEmpty())
        assertEquals(listOf(streamStart), decoder.feed(bytes.copyOfRange(bytes.size - 1, bytes.size)))
    }

    @Test
    fun skipsUnknownTypes() {
        val unknown = byteArrayOf(0x7F, 0, 0, 0, 3, 1, 2, 3)
        val emptyUnknown = byteArrayOf(0x7E, 0, 0, 0, 0)
        val bytes = unknown + MessageEncoder.encode(streamStart) + emptyUnknown + MessageEncoder.encode(frame)
        assertEquals(listOf(streamStart, frame), MessageDecoder().feed(bytes))
    }

    @Test
    fun rejectsLengthAboveLimit() {
        val oversized = byteArrayOf(Wire.TYPE_VIDEO_FRAME.toByte(), 0x00, 0x80.toByte(), 0x00, 0x01)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(oversized) }
    }

    @Test
    fun rejectsUnsignedLengthWithHighBitSet() {
        val oversized = byteArrayOf(0x7F, 0xFF.toByte(), 0xFF.toByte(), 0xFF.toByte(), 0xFF.toByte())
        assertFailsWith<ProtocolException> { MessageDecoder().feed(oversized) }
    }

    @Test
    fun acceptsLengthAtLimit() {
        val payload = ByteArray(Wire.MAX_PAYLOAD_LENGTH.toInt())
        val header = byteArrayOf(0x7F, 0x00, 0x80.toByte(), 0x00, 0x00)
        val decoder = MessageDecoder()
        assertTrue(decoder.feed(header + payload).isEmpty())
        assertEquals(listOf(streamStart), decoder.feed(MessageEncoder.encode(streamStart)))
    }

    @Test
    fun rejectsKnownTypeWithWrongPayloadLength() {
        val shortStreamStart = byteArrayOf(Wire.TYPE_STREAM_START.toByte(), 0, 0, 0, 4, 0, 0, 0, 1)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(shortStreamStart) }
    }

    @Test
    fun decodesStageSevenMessagesSplitAcrossChunks() {
        val messages = listOf(
            Message.AuthHello(2, ByteArray(16) { 1 }, ByteArray(32) { 2 }),
            Message.AuthChallenge(ByteArray(16) { 3 }, ByteArray(32) { 4 }, ByteArray(32) { 5 }),
            Message.AuthProof(ByteArray(32) { 6 }),
            Message.AuthRejected(Message.AuthRejected.REASON_UNKNOWN_MAC),
            Message.Sealed(Long.MAX_VALUE, ByteArray(40) { 7 }),
            Message.DeviceName("갤럭시 Fold"),
            Message.Addresses(7420, emptyList()),
            Message.Addresses(65535, listOf(byteArrayOf(100, 64, 0, 1), ByteArray(16) { 8 })),
        )
        val bytes = messages.map(MessageEncoder::encode).reduce(ByteArray::plus)
        val decoder = MessageDecoder()
        val decoded = bytes.toList().chunked(5).flatMap { decoder.feed(it.toByteArray()) }
        assertEquals(messages, decoded)
    }

    @Test
    fun rejectsAddressesWithUnknownFamily() {
        val bytes = byteArrayOf(Wire.TYPE_ADDRESSES.toByte(), 0, 0, 0, 8, 0x1C, 0xFC.toByte(), 1, 5, 1, 2, 3, 4)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(bytes) }
    }

    @Test
    fun rejectsAddressesWithMissingEntries() {
        val bytes = byteArrayOf(Wire.TYPE_ADDRESSES.toByte(), 0, 0, 0, 8, 0x1C, 0xFC.toByte(), 2, 4, 1, 2, 3, 4)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(bytes) }
    }

    @Test
    fun rejectsAddressesWithTrailingBytes() {
        val bytes = byteArrayOf(Wire.TYPE_ADDRESSES.toByte(), 0, 0, 0, 9, 0x1C, 0xFC.toByte(), 1, 4, 1, 2, 3, 4, 0)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(bytes) }
    }

    @Test
    fun rejectsSealedShorterThanCounterAndTag() {
        val bytes = byteArrayOf(Wire.TYPE_SEALED.toByte(), 0, 0, 0, 23) + ByteArray(23)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(bytes) }
    }

    @Test
    fun rejectsAuthHelloWithWrongLength() {
        val bytes = byteArrayOf(Wire.TYPE_AUTH_HELLO.toByte(), 0, 0, 0, 48) + ByteArray(48)
        assertFailsWith<ProtocolException> { MessageDecoder().feed(bytes) }
    }

    @Test
    fun decodeExactlyRejectsLengthMismatch() {
        val encoded = MessageEncoder.encode(streamStart)
        assertEquals(streamStart, MessageDecoder.decodeExactly(encoded))
        assertFailsWith<ProtocolException> { MessageDecoder.decodeExactly(encoded + byteArrayOf(0)) }
        assertFailsWith<ProtocolException> { MessageDecoder.decodeExactly(encoded.copyOf(encoded.size - 1)) }
        assertFailsWith<ProtocolException> { MessageDecoder.decodeExactly(byteArrayOf(1, 0)) }
    }
}
