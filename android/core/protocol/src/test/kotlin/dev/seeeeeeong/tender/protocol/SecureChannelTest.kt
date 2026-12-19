package dev.seeeeeeong.tender.protocol

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class SecureChannelTest {
    private val keys = HandshakeCrypto.sessionKeys(HandshakeVector.pairingKey, HandshakeVector.macNonce, HandshakeVector.phoneNonce)
    private val phone = SecureChannel.forPhone(keys)
    private val mac = SecureChannel.forMac(keys)
    private val streamStart = Message.StreamStart(2184, 1968)

    private fun seal(channel: SecureChannel, message: Message) = channel.seal(MessageEncoder.encode(message))

    @Test
    fun roundTripsBothDirectionsWithIncreasingCounters() {
        val frame = Message.VideoFrame.of(true, 42, ByteArray(5000) { it.toByte() })
        val toPhone = listOf(seal(mac, streamStart), seal(mac, frame))
        assertEquals(listOf(0L, 1L), toPhone.map { it.counter })
        assertEquals(listOf(streamStart, frame), toPhone.map(phone::open))

        val toMac = seal(phone, Message.KeyframeRequest)
        assertEquals(0L, toMac.counter)
        assertEquals(Message.KeyframeRequest, mac.open(toMac))
    }

    @Test
    fun openingFirstSealedVectorReproducesStreamStart() {
        val sealed = MessageDecoder().feed(HandshakeVector.readVector("sealed_stream_start.hex")).single() as Message.Sealed
        assertEquals(streamStart, phone.open(sealed))
    }

    @Test
    fun rejectsTamperedCiphertext() {
        val sealed = seal(mac, streamStart)
        val tampered = sealed.box.copyOf().also { it[0] = (it[0].toInt() xor 1).toByte() }
        assertFailsWith<ProtocolException> { phone.open(Message.Sealed(sealed.counter, tampered)) }
    }

    @Test
    fun rejectsTamperedTag() {
        val sealed = seal(mac, streamStart)
        val tampered = sealed.box.copyOf().also { it[it.lastIndex] = (it[it.lastIndex].toInt() xor 1).toByte() }
        assertFailsWith<ProtocolException> { phone.open(Message.Sealed(sealed.counter, tampered)) }
    }

    @Test
    fun rejectsSkippedCounter() {
        seal(mac, streamStart)
        val second = seal(mac, streamStart)
        assertFailsWith<ProtocolException> { phone.open(second) }
    }

    @Test
    fun rejectsReplayedMessage() {
        val first = seal(mac, streamStart)
        phone.open(first)
        assertFailsWith<ProtocolException> { phone.open(first) }
    }

    @Test
    fun rejectsRelabelledCounter() {
        val sealed = seal(mac, streamStart)
        val receiver = SecureChannel.forPhone(keys)
        assertFailsWith<ProtocolException> { receiver.open(Message.Sealed(1, sealed.box)) }
    }

    @Test
    fun rejectsMessageSealedForTheOtherDirection() {
        val fromPhone = seal(phone, Message.KeyframeRequest)
        assertFailsWith<ProtocolException> { SecureChannel.forPhone(keys).open(fromPhone) }
    }

    @Test
    fun rejectsMessageSealedWithAnotherKey() {
        val otherKeys = HandshakeCrypto.sessionKeys(ByteArray(32) { 9 }, HandshakeVector.macNonce, HandshakeVector.phoneNonce)
        val sealed = seal(SecureChannel.forMac(otherKeys), streamStart)
        assertFailsWith<ProtocolException> { phone.open(sealed) }
    }

    @Test
    fun rejectsNestedSealedAndHandshakeMessages() {
        val nested = seal(mac, Message.Sealed(0, ByteArray(16)))
        assertFailsWith<ProtocolException> { phone.open(nested) }
        val proof = seal(SecureChannel.forMac(keys), Message.AuthProof(ByteArray(32)))
        assertFailsWith<ProtocolException> { SecureChannel.forPhone(keys).open(proof) }
    }

    @Test
    fun rejectsInnerBytesThatAreNotOneCompleteMessage() {
        val twoMessages = mac.seal(MessageEncoder.encode(streamStart) + MessageEncoder.encode(streamStart))
        assertFailsWith<ProtocolException> { phone.open(twoMessages) }
    }

    @Test
    fun skipsUnknownInnerTypeButAdvancesCounter() {
        val unknown = mac.seal(byteArrayOf(0x7F, 0, 0, 0, 1, 9))
        assertNull(phone.open(unknown))
        assertEquals(streamStart, phone.open(seal(mac, streamStart)))
    }
}
