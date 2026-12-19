package dev.seeeeeeong.tender.protocol

object Hkdf {
    private const val MAX_LENGTH = 255 * HmacSha256.LENGTH

    fun deriveSha256(ikm: ByteArray, salt: ByteArray, info: ByteArray, length: Int): ByteArray {
        require(length in 1..MAX_LENGTH) { "HKDF-SHA256 output length must be 1..$MAX_LENGTH, got $length" }
        val pseudoRandomKey = HmacSha256.compute(if (salt.isEmpty()) ByteArray(HmacSha256.LENGTH) else salt, ikm)
        val output = ByteArray(length)
        var previous = ByteArray(0)
        var written = 0
        var counter = 1
        while (written < length) {
            previous = HmacSha256.compute(pseudoRandomKey, previous, info, byteArrayOf(counter.toByte()))
            val count = minOf(previous.size, length - written)
            System.arraycopy(previous, 0, output, written, count)
            written += count
            counter++
        }
        return output
    }
}
