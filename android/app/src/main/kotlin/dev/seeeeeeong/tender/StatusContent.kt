package dev.seeeeeeong.tender

import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing

sealed interface StatusContent {
    data object NotPaired : StatusContent
    data class Waiting(val macName: String) : StatusContent
    data class Connecting(val macName: String?) : StatusContent
    data object Hidden : StatusContent

    companion object {
        fun of(state: ViewerState, pairings: List<Pairing>, connectedMacName: String?): StatusContent =
            when {
                state is ViewerState.Streaming -> Hidden
                state is ViewerState.Connected -> Connecting(connectedMacName)
                pairings.isEmpty() -> NotPaired
                else -> Waiting(pairings.first().macName)
            }
    }
}

data class StatusDetails(val pairings: List<Pairing>, val endpoints: List<String>, val port: Int) {
    companion object {
        fun of(pairings: List<Pairing>, addresses: List<NetworkAddress>, port: Int): StatusDetails =
            StatusDetails(pairings, addresses.filter(NetworkAddress::isIpv4).map { "$it:$port" }, port)
    }
}
