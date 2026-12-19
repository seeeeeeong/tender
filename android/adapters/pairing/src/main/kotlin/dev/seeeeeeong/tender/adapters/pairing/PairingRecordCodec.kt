package dev.seeeeeeong.tender.adapters.pairing

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.IOException

object PairingRecordCodec {
    private const val FORMAT_VERSION = 1
    private const val MAX_NAME_BYTES = 1024

    fun encode(pairings: List<Pairing>): ByteArray {
        val bytes = ByteArrayOutputStream()
        DataOutputStream(bytes).use { output ->
            output.writeByte(FORMAT_VERSION)
            output.writeInt(pairings.size)
            pairings.forEach { pairing ->
                output.write(pairing.macId.toByteArray())
                output.write(pairing.key.toByteArray())
                val name = pairing.macName.encodeToByteArray()
                output.writeShort(name.size)
                output.write(name)
            }
        }
        return bytes.toByteArray()
    }

    fun decode(bytes: ByteArray): List<Pairing> {
        val input = DataInputStream(ByteArrayInputStream(bytes))
        val version = input.readUnsignedByte()
        if (version != FORMAT_VERSION) throw IOException("Unsupported pairing record format $version")
        val count = input.readInt()
        if (count < 0) throw IOException("Negative pairing count $count")
        val pairings = List(count) {
            val macId = MacId(input.readBytes(MacId.SIZE))
            val key = PairingKey(input.readBytes(PairingKey.SIZE))
            val nameLength = input.readUnsignedShort()
            if (nameLength > MAX_NAME_BYTES) throw IOException("Mac name of $nameLength bytes is too long")
            Pairing(macId, key, input.readBytes(nameLength).decodeToString())
        }
        if (input.available() > 0) throw IOException("Trailing bytes after pairing records")
        return pairings
    }

    private fun DataInputStream.readBytes(count: Int): ByteArray = ByteArray(count).also(::readFully)
}
