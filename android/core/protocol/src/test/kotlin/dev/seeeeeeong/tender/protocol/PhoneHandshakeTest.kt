package dev.seeeeeeong.tender.protocol

import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs

class PhoneHandshakeTest {
    private val vector = HandshakeVector
    private val hello = Message.AuthHello(Wire.PROTOCOL_VERSION, vector.macId, vector.macNonce)

    private fun handshake(keys: HandshakeKeys = HandshakeKeys { macId -> vector.pairingKey.takeIf { macId.contentEquals(vector.macId) } }) =
        PhoneHandshake(vector.deviceId, keys) { vector.phoneNonce }

    @Test
    fun rejectsUnknownMac() {
        val step = handshake(keys = { null }).receive(hello)
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_UNKNOWN_MAC), assertIs<HandshakeStep.Rejected>(step).reply)
    }

    @Test
    fun rejectsUnsupportedVersionBeforeLookingUpKey() {
        var lookups = 0
        val step = handshake(keys = { lookups++; vector.pairingKey }).receive(Message.AuthHello(1, vector.macId, vector.macNonce))
        assertEquals(
            Message.AuthRejected(Message.AuthRejected.REASON_UNSUPPORTED_VERSION),
            assertIs<HandshakeStep.Rejected>(step).reply,
        )
        assertEquals(0, lookups)
    }

    @Test
    fun rejectsWrongMacProof() {
        val phone = handshake()
        phone.receive(hello)
        val tampered = vector.macProof.copyOf().also { it[0] = (it[0].toInt() xor 1).toByte() }
        val step = phone.receive(Message.AuthProof(tampered))
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_BAD_PROOF), assertIs<HandshakeStep.Rejected>(step).reply)
    }

    @Test
    fun rejectsProofMadeWithAnotherKey() {
        val phone = handshake()
        phone.receive(hello)
        val otherKey = ByteArray(Wire.KEY_SIZE) { 0x55 }
        val step = phone.receive(Message.AuthProof(HandshakeCrypto.macProof(otherKey, vector.transcript)))
        assertIs<HandshakeStep.Rejected>(step)
    }

    @Test
    fun rejectsProofBeforeHello() {
        assertFailsWith<ProtocolException> { handshake().receive(Message.AuthProof(vector.macProof)) }
    }

    @Test
    fun rejectsSecondHello() {
        val phone = handshake()
        phone.receive(hello)
        assertFailsWith<ProtocolException> { phone.receive(hello) }
    }

    @Test
    fun rejectsNonHandshakeMessage() {
        assertFailsWith<ProtocolException> { handshake().receive(Message.KeyframeRequest) }
    }

    @Test
    fun rejectsAnythingAfterEstablishing() {
        val phone = handshake()
        phone.receive(hello)
        phone.receive(Message.AuthProof(vector.macProof))
        assertFailsWith<ProtocolException> { phone.receive(Message.AuthProof(vector.macProof)) }
    }

    @Test
    fun usesFreshNonceForEachHandshake() {
        val nonces = ArrayDeque(listOf(ByteArray(32) { 1 }, ByteArray(32) { 2 }))
        val keys = HandshakeKeys { vector.pairingKey }
        val first = PhoneHandshake(vector.deviceId, keys) { nonces.removeFirst() }.receive(hello)
        val second = PhoneHandshake(vector.deviceId, keys) { nonces.removeFirst() }.receive(hello)
        val firstChallenge = assertIs<HandshakeStep.Challenge>(first).reply
        val secondChallenge = assertIs<HandshakeStep.Challenge>(second).reply
        assertContentEquals(ByteArray(32) { 1 }, firstChallenge.phoneNonce)
        assertContentEquals(ByteArray(32) { 2 }, secondChallenge.phoneNonce)
    }

    @Test
    fun defaultNoncesAreRandom() {
        val keys = HandshakeKeys { vector.pairingKey }
        val first = assertIs<HandshakeStep.Challenge>(PhoneHandshake(vector.deviceId, keys).receive(hello)).reply
        val second = assertIs<HandshakeStep.Challenge>(PhoneHandshake(vector.deviceId, keys).receive(hello)).reply
        assertEquals(false, first.phoneNonce.contentEquals(second.phoneNonce))
    }
}
