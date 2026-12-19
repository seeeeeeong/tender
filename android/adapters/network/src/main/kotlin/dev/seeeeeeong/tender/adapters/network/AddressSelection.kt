package dev.seeeeeeong.tender.adapters.network

import dev.seeeeeeong.tender.domain.NetworkAddress
import java.net.InetAddress

class InterfaceAddresses(
    val name: String,
    val addresses: List<InetAddress>,
)

object AddressSelection {
    private const val MAX_ADDRESSES = 255
    private val preferredPrefixes = listOf("wlan", "swlan", "ap", "tun", "rndis", "usb")

    fun select(interfaces: List<InterfaceAddresses>): List<NetworkAddress> =
        interfaces
            .sortedBy(::rank)
            .flatMap { networkInterface -> networkInterface.addresses.filter(::isReachable).sortedBy(::familyRank) }
            .map { NetworkAddress(it.address) }
            .distinct()
            .take(MAX_ADDRESSES)

    private fun rank(networkInterface: InterfaceAddresses): Int =
        preferredPrefixes.indexOfFirst(networkInterface.name::startsWith).let { if (it < 0) preferredPrefixes.size else it }

    private fun familyRank(address: InetAddress): Int = if (address.address.size == NetworkAddress.IPV4_SIZE) 0 else 1

    private fun isReachable(address: InetAddress): Boolean =
        !address.isLoopbackAddress &&
            !address.isLinkLocalAddress &&
            !address.isAnyLocalAddress &&
            !address.isMulticastAddress
}
