package dev.seeeeeeong.tender.domain

class NetworkAddress(bytes: ByteArray) {
    private val value: ByteArray = bytes.copyOf()

    init {
        require(bytes.size == IPV4_SIZE || bytes.size == IPV6_SIZE) { "Address must be 4 or 16 bytes, got ${bytes.size}" }
    }

    val isIpv4: Boolean get() = value.size == IPV4_SIZE

    fun toByteArray(): ByteArray = value.copyOf()

    override fun equals(other: Any?): Boolean = other is NetworkAddress && value.contentEquals(other.value)

    override fun hashCode(): Int = value.contentHashCode()

    override fun toString(): String =
        if (isIpv4) {
            value.joinToString(".") { (it.toInt() and 0xFF).toString() }
        } else {
            (0 until IPV6_SIZE step 2).joinToString(":") { index ->
                Integer.toHexString(((value[index].toInt() and 0xFF) shl 8) or (value[index + 1].toInt() and 0xFF))
            }
        }

    companion object {
        const val IPV4_SIZE: Int = 4
        const val IPV6_SIZE: Int = 16
    }
}
