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
    private val wifi = NetworkAddress(byteArrayOf(192.toByte(), 168.toByte(), 0, 10))
    private val tailscale = NetworkAddress(byteArrayOf(100, 101, 102, 103))
    private val ipv6 = NetworkAddress(ByteArray(16) { if (it == 15) 1 else 0 })
    private val port = 7420

    @Test
    fun asksToPairWhenNoMacIsPaired() {
        assertEquals(StatusContent.NotPaired, StatusContent.of(ViewerState.Listening, emptyList(), listOf(wifi), port))
    }

    @Test
    fun waitsWithPairedMacsAndIpv4Endpoints() {
        assertEquals(
            StatusContent.Waiting(listOf(studio), listOf("192.168.0.10:7420", "100.101.102.103:7420")),
            StatusContent.of(ViewerState.Listening, listOf(studio), listOf(wifi, ipv6, tailscale), port),
        )
    }

    @Test
    fun waitsWithoutEndpointsWhenOffline() {
        assertEquals(
            StatusContent.Waiting(listOf(studio), emptyList()),
            StatusContent.of(ViewerState.Listening, listOf(studio), emptyList(), port),
        )
    }

    @Test
    fun showsConnectedUntilTheStreamStarts() {
        assertEquals(StatusContent.Connected, StatusContent.of(ViewerState.Connected, listOf(studio), listOf(wifi), port))
    }

    @Test
    fun hidesWhileStreaming() {
        val streaming = ViewerState.Streaming(StreamFormat(2184, 1968))
        assertEquals(StatusContent.Hidden, StatusContent.of(streaming, listOf(studio), listOf(wifi), port))
    }
}
