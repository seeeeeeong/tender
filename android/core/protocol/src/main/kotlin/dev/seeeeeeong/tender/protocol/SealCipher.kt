package dev.seeeeeeong.tender.protocol

import java.nio.ByteBuffer
import java.security.GeneralSecurityException
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

enum class SealDirection(val code: Int) {
    MAC_TO_PHONE(1),
    PHONE_TO_MAC(2),
}

class SealCipher(key: ByteArray, private val direction: SealDirection) {
    private val keySpec = SecretKeySpec(key.copyOf().also { require(it.size == Wire.KEY_SIZE) { "AES-256 key must be 32 bytes" } }, "AES")
    private val cipher = Cipher.getInstance(TRANSFORMATION)

    fun seal(counter: Long, plaintext: ByteArray): ByteArray {
        cipher.init(Cipher.ENCRYPT_MODE, keySpec, GCMParameterSpec(TAG_BITS, nonce(counter)))
        return cipher.doFinal(plaintext)
    }

    fun open(counter: Long, box: ByteArray): ByteArray =
        try {
            cipher.init(Cipher.DECRYPT_MODE, keySpec, GCMParameterSpec(TAG_BITS, nonce(counter)))
            cipher.doFinal(box)
        } catch (error: GeneralSecurityException) {
            throw ProtocolException("Sealed message $counter failed authentication: ${error.javaClass.simpleName}")
        }

    private fun nonce(counter: Long): ByteArray =
        ByteBuffer.allocate(NONCE_SIZE)
            .put(direction.code.toByte())
            .put(ByteArray(3))
            .putLong(counter)
            .array()

    private companion object {
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val TAG_BITS = Wire.TAG_SIZE * 8
        const val NONCE_SIZE = 12
    }
}
