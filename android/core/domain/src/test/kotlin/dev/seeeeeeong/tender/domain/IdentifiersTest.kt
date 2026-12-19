package dev.seeeeeeong.tender.domain

import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNull

class IdentifiersTest {
    @Test
    fun parsesHexInEitherCase() {
        val expected = ByteArray(16) { (0xA0 + it).toByte() }
        assertContentEquals(expected, MacId.fromHex("a0a1a2a3a4a5a6a7a8a9aaabacadaeaf")?.toByteArray())
        assertEquals(MacId(expected), MacId.fromHex("A0A1A2A3A4A5A6A7A8A9AAABACADAEAF"))
        assertEquals("a0a1a2a3a4a5a6a7a8a9aaabacadaeaf", MacId(expected).hex)
    }

    @Test
    fun rejectsMalformedHex() {
        assertNull(MacId.fromHex("a0a1"))
        assertNull(MacId.fromHex("g0a1a2a3a4a5a6a7a8a9aaabacadaeaf"))
        assertNull(DeviceId.fromHex("a0a1a2a3a4a5a6a7a8a9aaabacadaeaf00"))
    }

    @Test
    fun rejectsWrongSize() {
        assertFailsWith<IllegalArgumentException> { MacId(ByteArray(15)) }
        assertFailsWith<IllegalArgumentException> { PairingKey(ByteArray(16)) }
    }

    @Test
    fun comparesByContentAndType() {
        val bytes = ByteArray(16) { 1 }
        assertEquals(MacId(bytes), MacId(bytes.copyOf()))
        assertNotEquals<Any>(MacId(bytes), DeviceId(bytes))
        assertFalse(MacId(bytes) == MacId(ByteArray(16)))
    }

    @Test
    fun copiesInputAndOutput() {
        val bytes = ByteArray(16)
        val macId = MacId(bytes)
        bytes[0] = 1
        macId.toByteArray()[1] = 1
        assertEquals(MacId(ByteArray(16)), macId)
    }

    @Test
    fun keyNeverPrintsItsBytes() {
        assertEquals("PairingKey(redacted)", PairingKey(ByteArray(32) { 7 }).toString())
    }

    @Test
    fun formatsNetworkAddresses() {
        assertEquals("192.168.0.10", NetworkAddress(byteArrayOf(192.toByte(), 168.toByte(), 0, 10)).toString())
        val ipv6 = NetworkAddress(byteArrayOf(0xFD.toByte(), 0x7A, 0x11, 0x5C, 0xA1.toByte(), 0xE0.toByte()) + ByteArray(9) + byteArrayOf(1))
        assertEquals("fd7a:115c:a1e0:0:0:0:0:1", ipv6.toString())
        assertFailsWith<IllegalArgumentException> { NetworkAddress(ByteArray(5)) }
    }
}
