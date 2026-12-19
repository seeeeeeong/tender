package dev.seeeeeeong.tender.domain

data class Pairing(
    val macId: MacId,
    val key: PairingKey,
    val macName: String,
)

interface PairingStorePort {
    fun load(): List<Pairing>
    fun save(pairings: List<Pairing>)
}

fun interface PairingLookup {
    fun find(macId: MacId): Pairing?
}
