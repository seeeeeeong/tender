package dev.seeeeeeong.tender.protocol

import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertIs

class HandshakeVectorsTest {
    private val vector = HandshakeVector

    @Test
    fun transcriptConcatenatesIdsAndNonces() {
        assertContentEquals(
            vector.transcript,
            HandshakeCrypto.transcript(vector.macId, vector.deviceId, vector.macNonce, vector.phoneNonce),
        )
    }

    @Test
    fun proofsMatchVector() {
        assertContentEquals(vector.phoneProof, HandshakeCrypto.phoneProof(vector.pairingKey, vector.transcript))
        assertContentEquals(vector.macProof, HandshakeCrypto.macProof(vector.pairingKey, vector.transcript))
    }

    @Test
    fun sessionKeysMatchVector() {
        val keys = HandshakeCrypto.sessionKeys(vector.pairingKey, vector.macNonce, vector.phoneNonce)
        assertContentEquals(vector.macToPhoneKey, keys.macToPhone)
        assertContentEquals(vector.phoneToMacKey, keys.phoneToMac)
    }

    @Test
    fun hkdfMatchesRfc5869TestCaseOne() {
        val okm = Hkdf.deriveSha256(
            ikm = Hex.decode("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b"),
            salt = Hex.decode("000102030405060708090a0b0c"),
            info = Hex.decode("f0f1f2f3f4f5f6f7f8f9"),
            length = 42,
        )
        assertContentEquals(
            Hex.decode("3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865"),
            okm,
        )
    }

    @Test
    fun phoneAnswersVectorHelloWithVectorChallenge() {
        val handshake = vectorHandshake()
        val step = handshake.receive(decodeVector("auth_hello.hex"))
        val challenge = assertIs<HandshakeStep.Challenge>(step).reply
        assertContentEquals(vector.readVector("auth_challenge.hex"), MessageEncoder.encode(challenge))
    }

    @Test
    fun phoneAcceptsVectorProofAndOpensVectorSealedMessage() {
        val handshake = vectorHandshake()
        handshake.receive(decodeVector("auth_hello.hex"))
        val established = assertIs<HandshakeStep.Established>(handshake.receive(decodeVector("auth_proof.hex")))
        assertContentEquals(vector.macId, established.macId)
        val sealed = decodeVector("sealed_stream_start.hex") as Message.Sealed
        assertEquals(decodeVector("stream_start.hex"), established.channel.open(sealed))
    }

    @Test
    fun sealedVectorsOpenToInnerVectorsAndResealIdentically() {
        assertEquals(setOf("sealed_stream_start", "sealed_keyframe_request"), vector.sealed.map { it.vector }.toSet())
        vector.sealed.forEach { sealedVector ->
            val sealed = decodeVector("${sealedVector.vector}.hex") as Message.Sealed
            val inner = vector.readVector("${sealedVector.inner}.hex")
            assertEquals(sealedVector.counter, sealed.counter, sealedVector.vector)
            assertContentEquals(inner, cipher(sealedVector.direction).open(sealed.counter, sealed.box), sealedVector.vector)
            val resealed = Message.Sealed(sealedVector.counter, cipher(sealedVector.direction).seal(sealedVector.counter, inner))
            assertContentEquals(vector.readVector("${sealedVector.vector}.hex"), MessageEncoder.encode(resealed), sealedVector.vector)
        }
    }

    private fun cipher(direction: SealDirection): SealCipher = when (direction) {
        SealDirection.MAC_TO_PHONE -> SealCipher(vector.macToPhoneKey, direction)
        SealDirection.PHONE_TO_MAC -> SealCipher(vector.phoneToMacKey, direction)
    }

    private fun vectorHandshake() = PhoneHandshake(
        deviceId = vector.deviceId,
        keys = { macId -> vector.pairingKey.takeIf { macId.contentEquals(vector.macId) } },
        nonces = { vector.phoneNonce },
    )

    private fun decodeVector(fileName: String): Message = MessageDecoder().feed(vector.readVector(fileName)).single()
}
