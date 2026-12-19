package dev.seeeeeeong.tender.protocol

import java.io.File

object HandshakeVector {
    val vectorsDir = File(
        requireNotNull(System.getProperty("tender.protocolVectorsDir")) { "tender.protocolVectorsDir is not set" },
    )

    private val json: String by lazy { File(vectorsDir, "handshake.json").readText() }

    val pairingKey: ByteArray get() = hexField("pairingKey")
    val macId: ByteArray get() = hexField("macId")
    val deviceId: ByteArray get() = hexField("deviceId")
    val macNonce: ByteArray get() = hexField("macNonce")
    val phoneNonce: ByteArray get() = hexField("phoneNonce")
    val transcript: ByteArray get() = hexField("transcript")
    val phoneProof: ByteArray get() = hexField("phoneProof")
    val macProof: ByteArray get() = hexField("macProof")
    val macToPhoneKey: ByteArray get() = hexField("macToPhoneKey")
    val phoneToMacKey: ByteArray get() = hexField("phoneToMacKey")

    val sealed: List<SealedVector> by lazy {
        val entries = Regex("""\{[^{}]*"vector"[^{}]*}""").findAll(json).map { it.value }.toList()
        entries.map { entry ->
            SealedVector(
                vector = stringIn(entry, "vector"),
                direction = when (val direction = stringIn(entry, "direction")) {
                    "macToPhone" -> SealDirection.MAC_TO_PHONE
                    "phoneToMac" -> SealDirection.PHONE_TO_MAC
                    else -> error("Unknown direction $direction")
                },
                counter = requireNotNull(Regex(""""counter"\s*:\s*(\d+)""").find(entry)).groupValues[1].toLong(),
                inner = stringIn(entry, "inner"),
            )
        }
    }

    fun readVector(fileName: String): ByteArray = Hex.decode(File(vectorsDir, fileName).readText())

    private fun hexField(name: String): ByteArray = Hex.decode(stringIn(json, name))

    private fun stringIn(text: String, name: String): String =
        requireNotNull(Regex(""""$name"\s*:\s*"([^"]*)"""").find(text)) { "handshake.json has no $name" }.groupValues[1]

    data class SealedVector(
        val vector: String,
        val direction: SealDirection,
        val counter: Long,
        val inner: String,
    )
}
