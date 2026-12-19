package dev.seeeeeeong.tender.adapters.network

import dev.seeeeeeong.tender.domain.NetworkAddress
import java.net.InetAddress
import kotlin.test.Test
import kotlin.test.assertEquals

class AddressSelectionTest {
    private fun address(text: String): InetAddress = InetAddress.getByName(text)

    private fun network(text: String) = NetworkAddress(address(text).address)

    @Test
    fun keepsIpv4AndIpv6AndDropsLoopbackAndLinkLocal() {
        val selected = AddressSelection.select(
            listOf(
                InterfaceAddresses(
                    "wlan0",
                    listOf(address("fe80::1"), address("fd00::5"), address("192.168.0.10"), address("169.254.1.1")),
                ),
                InterfaceAddresses("lo", listOf(address("127.0.0.1"), address("::1"))),
            ),
        )
        assertEquals(listOf(network("192.168.0.10"), network("fd00::5")), selected)
    }

    @Test
    fun includesTailscaleAndPrefersWifiFirst() {
        val selected = AddressSelection.select(
            listOf(
                InterfaceAddresses("rmnet_data0", listOf(address("10.20.30.40"))),
                InterfaceAddresses("tun0", listOf(address("fd7a:115c:a1e0::1"), address("100.101.102.103"))),
                InterfaceAddresses("wlan0", listOf(address("192.168.0.10"))),
            ),
        )
        assertEquals(
            listOf(
                network("192.168.0.10"),
                network("100.101.102.103"),
                network("fd7a:115c:a1e0::1"),
                network("10.20.30.40"),
            ),
            selected,
        )
    }

    @Test
    fun removesDuplicatesAcrossInterfaces() {
        val selected = AddressSelection.select(
            listOf(
                InterfaceAddresses("wlan0", listOf(address("192.168.43.1"))),
                InterfaceAddresses("swlan0", listOf(address("192.168.43.1"))),
            ),
        )
        assertEquals(listOf(network("192.168.43.1")), selected)
    }

    @Test
    fun capsAtWhatOneMessageCarries() {
        val many = (0 until 300).map { address("10.0.${it / 256}.${it % 256}") }
        assertEquals(255, AddressSelection.select(listOf(InterfaceAddresses("eth0", many))).size)
    }
}
