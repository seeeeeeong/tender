package dev.seeeeeeong.tender.adapters.network

import dev.seeeeeeong.tender.domain.NetworkAddress
import java.net.NetworkInterface

object LocalAddresses {
    fun current(): List<NetworkAddress> =
        runCatching {
            AddressSelection.select(
                NetworkInterface.getNetworkInterfaces().toList()
                    .filter { it.isUp && !it.isLoopback }
                    .map { InterfaceAddresses(it.name, it.inetAddresses.toList()) },
            )
        }.getOrDefault(emptyList())
}
