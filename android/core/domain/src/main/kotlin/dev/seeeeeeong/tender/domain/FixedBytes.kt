package dev.seeeeeeong.tender.domain

abstract class FixedBytes protected constructor(bytes: ByteArray, size: Int) {
    private val value: ByteArray = bytes.copyOf()

    init {
        require(bytes.size == size) { "${javaClass.simpleName} must be $size bytes, got ${bytes.size}" }
    }

    val hex: String get() = value.joinToString("") { "%02x".format(it.toInt() and 0xFF) }

    fun toByteArray(): ByteArray = value.copyOf()

    override fun equals(other: Any?): Boolean =
        other != null && other.javaClass == javaClass && value.contentEquals((other as FixedBytes).value)

    override fun hashCode(): Int = value.contentHashCode()

    override fun toString(): String = "${javaClass.simpleName}($hex)"

    companion object {
        fun parseHex(text: String, size: Int): ByteArray? {
            if (text.length != size * 2) return null
            val digits = text.map { Character.digit(it, 16) }
            if (digits.any { it < 0 }) return null
            return ByteArray(size) { index -> (digits[index * 2] shl 4 or digits[index * 2 + 1]).toByte() }
        }
    }
}

class MacId(bytes: ByteArray) : FixedBytes(bytes, SIZE) {
    companion object {
        const val SIZE: Int = 16

        fun fromHex(text: String): MacId? = parseHex(text, SIZE)?.let(::MacId)
    }
}

class DeviceId(bytes: ByteArray) : FixedBytes(bytes, SIZE) {
    companion object {
        const val SIZE: Int = 16

        fun fromHex(text: String): DeviceId? = parseHex(text, SIZE)?.let(::DeviceId)
    }
}

class PairingKey(bytes: ByteArray) : FixedBytes(bytes, SIZE) {
    override fun toString(): String = "PairingKey(redacted)"

    companion object {
        const val SIZE: Int = 32
    }
}
