package dev.seeeeeeong.tender.adapters.pairing

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import java.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class PairingRecordCodecTest {
    private val pairings = listOf(
        Pairing(MacId(ByteArray(16) { 1 }), PairingKey(ByteArray(32) { 2 }), "Lee’s MacBook Pro"),
        Pairing(MacId(ByteArray(16) { 3 }), PairingKey(ByteArray(32) { 4 }), "스튜디오"),
    )

    @Test
    fun roundTripsPairings() {
        assertEquals(pairings, PairingRecordCodec.decode(PairingRecordCodec.encode(pairings)))
    }

    @Test
    fun roundTripsEmptyList() {
        assertEquals(emptyList(), PairingRecordCodec.decode(PairingRecordCodec.encode(emptyList())))
    }

    @Test
    fun rejectsUnknownFormatVersion() {
        val bytes = PairingRecordCodec.encode(pairings).also { it[0] = 9 }
        assertFailsWith<IOException> { PairingRecordCodec.decode(bytes) }
    }

    @Test
    fun rejectsTruncatedRecords() {
        val bytes = PairingRecordCodec.encode(pairings)
        assertFailsWith<IOException> { PairingRecordCodec.decode(bytes.copyOf(bytes.size - 1)) }
    }

    @Test
    fun rejectsTrailingBytes() {
        val bytes = PairingRecordCodec.encode(pairings) + byteArrayOf(0)
        assertFailsWith<IOException> { PairingRecordCodec.decode(bytes) }
    }
}
