package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingLookup
import dev.seeeeeeong.tender.domain.PairingStorePort

class PairingRegistry(private val store: PairingStorePort) : PairingLookup {
    private val lock = Any()
    private var pairings: List<Pairing> = store.load().distinctBy(Pairing::macId)

    fun pairings(): List<Pairing> = synchronized(lock) { pairings }

    fun pair(uri: String): Pairing? {
        val pairing = PairingUri.parse(uri) ?: return null
        update { current -> current.filterNot { it.macId == pairing.macId } + pairing }
        return pairing
    }

    fun forget(macId: MacId): Boolean = synchronized(lock) {
        if (pairings.none { it.macId == macId }) return false
        update { current -> current.filterNot { it.macId == macId } }
        true
    }

    override fun find(macId: MacId): Pairing? = synchronized(lock) { pairings.firstOrNull { it.macId == macId } }

    private fun update(change: (List<Pairing>) -> List<Pairing>) {
        synchronized(lock) {
            val next = change(pairings)
            store.save(next)
            pairings = next
        }
    }
}
