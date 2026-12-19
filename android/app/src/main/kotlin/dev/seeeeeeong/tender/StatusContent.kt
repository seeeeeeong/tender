package dev.seeeeeeong.tender

import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing

sealed interface StatusContent {
    data object NotPaired : StatusContent
    data class Waiting(val pairings: List<Pairing>, val endpoints: List<String>) : StatusContent
    data object Connected : StatusContent
    data object Hidden : StatusContent

    companion object {
        fun of(state: ViewerState, pairings: List<Pairing>, addresses: List<NetworkAddress>, port: Int): StatusContent =
            when {
                state is ViewerState.Streaming -> Hidden
                state is ViewerState.Connected -> Connected
                pairings.isEmpty() -> NotPaired
                else -> Waiting(pairings, addresses.filter(NetworkAddress::isIpv4).map { "$it:$port" })
            }
    }
}
