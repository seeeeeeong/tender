package dev.seeeeeeong.tender.protocol

import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

object HmacSha256 {
    const val LENGTH: Int = 32
    private const val ALGORITHM = "HmacSHA256"

    fun compute(key: ByteArray, vararg parts: ByteArray): ByteArray {
        val mac = Mac.getInstance(ALGORITHM)
        mac.init(SecretKeySpec(key, ALGORITHM))
        parts.forEach(mac::update)
        return mac.doFinal()
    }
}
