package dev.seeeeeeong.tender.protocol

object Hex {
    fun decode(text: String): ByteArray {
        val digits = text.filterNot(Char::isWhitespace)
        require(digits.length % 2 == 0) { "Odd number of hex digits" }
        return ByteArray(digits.length / 2) { index -> digits.substring(index * 2, index * 2 + 2).toInt(16).toByte() }
    }
}
