package dev.seeeeeeong.tender.protocol

import java.security.MessageDigest

object HandshakeCrypto {
    private val PHONE_PROOF_LABEL = "tender v2 phone proof".encodeToByteArray()
    private val MAC_PROOF_LABEL = "tender v2 mac proof".encodeToByteArray()
    private val SESSION_INFO = "tender v2 session".encodeToByteArray()

    fun transcript(macId: ByteArray, deviceId: ByteArray, macNonce: ByteArray, phoneNonce: ByteArray): ByteArray =
        macId + deviceId + macNonce + phoneNonce

    fun phoneProof(key: ByteArray, transcript: ByteArray): ByteArray = HmacSha256.compute(key, PHONE_PROOF_LABEL, transcript)

    fun macProof(key: ByteArray, transcript: ByteArray): ByteArray = HmacSha256.compute(key, MAC_PROOF_LABEL, transcript)

    fun sessionKeys(key: ByteArray, macNonce: ByteArray, phoneNonce: ByteArray): SessionKeys {
        val material = Hkdf.deriveSha256(ikm = key, salt = macNonce + phoneNonce, info = SESSION_INFO, length = 2 * Wire.KEY_SIZE)
        return SessionKeys(
            macToPhone = material.copyOfRange(0, Wire.KEY_SIZE),
            phoneToMac = material.copyOfRange(Wire.KEY_SIZE, 2 * Wire.KEY_SIZE),
        )
    }

    fun proofsMatch(expected: ByteArray, received: ByteArray): Boolean = MessageDigest.isEqual(expected, received)
}

class SessionKeys(
    val macToPhone: ByteArray,
    val phoneToMac: ByteArray,
)
