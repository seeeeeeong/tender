package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class PairingUriTest {
    private val macHex = "a0a1a2a3a4a5a6a7a8a9aaabacadaeaf"
    private val key = "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8"
    private val expected = Pairing(
        macId = requireNotNull(MacId.fromHex(macHex)),
        key = PairingKey(ByteArray(32) { it.toByte() }),
        macName = "Lee’s MacBook Pro",
    )

    private fun uri(
        version: String? = "2",
        mac: String? = macHex,
        key: String? = this.key,
        name: String? = "Lee%E2%80%99s%20MacBook%20Pro",
    ): String = "tender://pair?" + listOfNotNull(
        version?.let { "v=$it" },
        mac?.let { "mac=$it" },
        key?.let { "key=$it" },
        name?.let { "name=$it" },
    ).joinToString("&")

    @Test
    fun parsesDocumentedUri() {
        assertEquals(expected, PairingUri.parse(uri()))
    }

    @Test
    fun acceptsParametersInAnyOrderAndUppercaseHex() {
        val text = "tender://pair?name=Lee%E2%80%99s%20MacBook%20Pro&key=$key&mac=${macHex.uppercase()}&v=2&extra=1"
        assertEquals(expected, PairingUri.parse(text))
    }

    @Test
    fun keepsPlusAsLiteralCharacter() {
        assertEquals("Mac+Studio", PairingUri.parse(uri(name = "Mac+Studio"))?.macName)
    }

    @Test
    fun acceptsUnencodedUnicodeName() {
        assertEquals("이신성의 Mac", PairingUri.parse(uri(name = "이신성의 Mac"))?.macName)
    }

    @Test
    fun acceptsSurroundingWhitespace() {
        assertEquals(expected, PairingUri.parse("  ${uri()}\n"))
    }

    @Test
    fun rejectsOtherSchemesAndHosts() {
        assertNull(PairingUri.parse(uri().replace("tender://", "https://")))
        assertNull(PairingUri.parse(uri().replace("://pair", "://join")))
        assertNull(PairingUri.parse("tender://pair"))
        assertNull(PairingUri.parse(""))
    }

    @Test
    fun rejectsOtherVersions() {
        assertNull(PairingUri.parse(uri(version = "1")))
        assertNull(PairingUri.parse(uri(version = "3")))
        assertNull(PairingUri.parse(uri(version = null)))
    }

    @Test
    fun rejectsMalformedMacId() {
        assertNull(PairingUri.parse(uri(mac = macHex.dropLast(2))))
        assertNull(PairingUri.parse(uri(mac = macHex.replaceFirst('a', 'z'))))
        assertNull(PairingUri.parse(uri(mac = null)))
    }

    @Test
    fun rejectsMalformedKey() {
        assertNull(PairingUri.parse(uri(key = key.dropLast(4))))
        assertNull(PairingUri.parse(uri(key = "${key}AAAA")))
        assertNull(PairingUri.parse(uri(key = "+/v/+/v/+/v/+/v/+/v/+/v/+/v/+/v/+/v/+/v/+/v")))
        assertNull(PairingUri.parse(uri(key = "$key=")))
        assertNull(PairingUri.parse(uri(key = null)))
    }

    @Test
    fun rejectsMissingOrBlankName() {
        assertNull(PairingUri.parse(uri(name = null)))
        assertNull(PairingUri.parse(uri(name = "%20%20")))
    }

    @Test
    fun rejectsBrokenPercentEncoding() {
        assertNull(PairingUri.parse(uri(name = "Mac%2")))
        assertNull(PairingUri.parse(uri(name = "Mac%zz")))
        assertNull(PairingUri.parse(uri(name = "Mac%FF")))
    }

    @Test
    fun rejectsDuplicateParameters() {
        assertNull(PairingUri.parse(uri() + "&mac=b0b1b2b3b4b5b6b7b8b9babbbcbdbebf"))
    }
}
