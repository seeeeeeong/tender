package dev.seeeeeeong.tender

import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import dev.seeeeeeong.tender.domain.StreamFormat
import kotlin.test.Test
import kotlin.test.assertEquals

class StatusContentTest {
    private val studio = Pairing(MacId(ByteArray(16) { 1 }), PairingKey(ByteArray(32) { 2 }), "Studio")
    private val laptop = Pairing(MacId(ByteArray(16) { 3 }), PairingKey(ByteArray(32) { 4 }), "Laptop")
    private val wifi = NetworkAddress(byteArrayOf(192.toByte(), 168.toByte(), 0, 10))
    private val tailscale = NetworkAddress(byteArrayOf(100, 101, 102, 103))
    private val ipv6 = NetworkAddress(ByteArray(16) { if (it == 15) 1 else 0 })
    private val port = 7420

    @Test
    fun asksToPairWhenNoMacIsPaired() {
        assertEquals(StatusContent.NotPaired, StatusContent.of(ViewerState.Listening, emptyList(), null))
    }

    @Test
    fun waitsForTheFirstPairedMac() {
        assertEquals(StatusContent.Waiting("Studio"), StatusContent.of(ViewerState.Listening, listOf(studio, laptop), null))
    }

    @Test
    fun namesTheConnectingMacUntilTheStreamStarts() {
        assertEquals(StatusContent.Connecting("Laptop"), StatusContent.of(ViewerState.Connected, listOf(studio, laptop), "Laptop"))
    }

    @Test
    fun connectsWithoutANameWhenTheMacIsUnknown() {
        assertEquals(StatusContent.Connecting(null), StatusContent.of(ViewerState.Connected, listOf(studio), null))
    }

    @Test
    fun hidesWhileStreaming() {
        val streaming = ViewerState.Streaming(StreamFormat(2184, 1968))
        assertEquals(StatusContent.Hidden, StatusContent.of(streaming, listOf(studio), "Studio"))
    }

    @Test
    fun detailsListIpv4Endpoints() {
        assertEquals(
            StatusDetails(listOf(studio), listOf("192.168.0.10:7420", "100.101.102.103:7420"), port),
            StatusDetails.of(listOf(studio), listOf(wifi, ipv6, tailscale), port),
        )
    }

    @Test
    fun detailsHaveNoEndpointsWhenOffline() {
        assertEquals(StatusDetails(listOf(studio), emptyList(), port), StatusDetails.of(listOf(studio), emptyList(), port))
    }
}
