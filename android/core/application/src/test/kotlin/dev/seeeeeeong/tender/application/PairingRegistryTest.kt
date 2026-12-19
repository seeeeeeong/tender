package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PairingRegistryTest {
    private val studioId = MacId(ByteArray(16) { 1 })
    private val airId = MacId(ByteArray(16) { 2 })
    private val studio = Pairing(studioId, PairingKey(ByteArray(32) { 1 }), "Studio")
    private val air = Pairing(airId, PairingKey(ByteArray(32) { 2 }), "Air")

    private fun uriFor(macId: MacId, keyByte: Int, name: String): String {
        val key = java.util.Base64.getUrlEncoder().withoutPadding().encodeToString(ByteArray(32) { keyByte.toByte() })
        return "tender://pair?v=2&mac=${macId.hex}&key=$key&name=$name"
    }

    @Test
    fun loadsStoredPairings() {
        val registry = PairingRegistry(FakePairingStore(listOf(studio, air)))
        assertEquals(listOf(studio, air), registry.pairings())
        assertEquals(air, registry.find(airId))
        assertNull(registry.find(MacId(ByteArray(16))))
    }

    @Test
    fun pairsFromUriAndPersists() {
        val store = FakePairingStore()
        val registry = PairingRegistry(store)
        val paired = registry.pair(uriFor(studioId, 1, "Studio"))
        assertEquals(studio, paired)
        assertEquals(listOf(studio), store.stored)
        assertEquals(studio, registry.find(studioId))
    }

    @Test
    fun ignoresInvalidUriWithoutSaving() {
        val store = FakePairingStore(listOf(studio))
        val registry = PairingRegistry(store)
        assertNull(registry.pair("https://example.com"))
        assertEquals(0, store.saves)
        assertEquals(listOf(studio), registry.pairings())
    }

    @Test
    fun repairingSameMacReplacesKeyAndName() {
        val store = FakePairingStore(listOf(studio, air))
        val registry = PairingRegistry(store)
        val renewed = registry.pair(uriFor(studioId, 9, "Studio%202"))
        assertEquals(Pairing(studioId, PairingKey(ByteArray(32) { 9 }), "Studio 2"), renewed)
        assertEquals(listOf(air, renewed), store.stored)
        assertEquals(renewed, registry.find(studioId))
    }

    @Test
    fun forgetRemovesAndPersists() {
        val store = FakePairingStore(listOf(studio, air))
        val registry = PairingRegistry(store)
        assertTrue(registry.forget(studioId))
        assertEquals(listOf(air), store.stored)
        assertNull(registry.find(studioId))
    }

    @Test
    fun forgettingUnknownMacChangesNothing() {
        val store = FakePairingStore(listOf(studio))
        val registry = PairingRegistry(store)
        assertFalse(registry.forget(airId))
        assertEquals(0, store.saves)
    }

    @Test
    fun keepsPreviousPairingsWhenSaveFails() {
        val store = FakePairingStore(listOf(studio))
        val registry = PairingRegistry(store)
        store.failSaves = true
        assertFailsWith<IllegalStateException> { registry.pair(uriFor(airId, 2, "Air")) }
        assertFailsWith<IllegalStateException> { registry.forget(studioId) }
        assertEquals(listOf(studio), registry.pairings())
        assertNull(registry.find(airId))
    }

    @Test
    fun dropsDuplicateStoredRecords() {
        val registry = PairingRegistry(FakePairingStore(listOf(studio, studio.copy(macName = "Old"))))
        assertEquals(listOf(studio), registry.pairings())
    }
}
