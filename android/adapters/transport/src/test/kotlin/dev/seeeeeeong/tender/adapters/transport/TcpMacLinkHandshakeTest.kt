package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.adapters.transport.RecordingLinkEvents.Event
import dev.seeeeeeong.tender.domain.DeviceId
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.Wire
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class TcpMacLinkHandshakeTest {
    private val deviceId = DeviceId(ByteArray(16) { (0xB0 + it).toByte() })
    private val macId = MacId(ByteArray(16) { (0xA0 + it).toByte() })
    private val key = PairingKey(ByteArray(32) { it.toByte() })
    private val pairings = mutableMapOf(macId to Pairing(macId, key, "Studio"))
    private val events = RecordingLinkEvents()
    private val link = TcpMacLink(
        deviceId = deviceId,
        pairings = { id -> pairings[id] },
        port = 0,
        handshakeTimeoutMillis = 500,
    )
    private val macs = mutableListOf<FakeMac>()

    private fun port(): Int {
        val deadline = System.currentTimeMillis() + 3000
        while (System.currentTimeMillis() < deadline) {
            link.listeningPort?.let { return it }
            Thread.sleep(10)
        }
        error("Link did not start listening")
    }

    private fun mac(id: MacId = macId, pairingKey: PairingKey = key) = FakeMac(port(), id, pairingKey).also(macs::add)

    private fun connectedMac(): FakeMac {
        val mac = mac()
        mac.authenticate()
        assertEquals(Event.Connected, events.next())
        return mac
    }

    @AfterTest
    fun tearDown() {
        macs.forEach(FakeMac::close)
        link.close()
    }

    @Test
    fun authenticatedMacConnectsAndExchangesSealedMessages() {
        link.open(events)
        val mac = mac()
        val challenge = mac.authenticate()
        assertContentEquals(deviceId.toByteArray(), challenge.deviceId)
        assertEquals(Event.Connected, events.next())

        mac.sendSealed(Message.StreamStart(2184, 1968))
        mac.sendSealed(Message.VideoFrame.of(true, 7, byteArrayOf(0, 0, 0, 1, 0x65)))
        assertEquals(Event.StreamStart(StreamFormat(2184, 1968)), events.next())
        assertEquals(Event.Frame(EncodedFrame(true, 7, byteArrayOf(0, 0, 0, 1, 0x65))), events.next())

        val wifi = NetworkAddress(byteArrayOf(192.toByte(), 168.toByte(), 0, 10))
        link.sendHello(ScreenSize(2184, 1968, 374))
        link.sendDeviceName("Galaxy Z Fold8")
        link.sendAddresses(listOf(wifi))
        link.sendKeyframeRequest()
        assertEquals(Message.Hello(Wire.HELLO_VERSION, 2184, 1968, 374), mac.receiveSealed())
        assertEquals(Message.DeviceName("Galaxy Z Fold8"), mac.receiveSealed())
        assertEquals(Message.Addresses(0, listOf(wifi.toByteArray())), mac.receiveSealed())
        assertEquals(Message.KeyframeRequest, mac.receiveSealed())
    }

    @Test
    fun acceptsSealedMessagesPipelinedWithTheProof() {
        link.open(events)
        val mac = mac()
        mac.sendHello()
        val challenge = mac.receivePlain() as Message.AuthChallenge
        val proofAndStart = mac.proofAndSealed(challenge, Message.StreamStart(100, 200))
        mac.sendRaw(proofAndStart)
        assertEquals(Event.Connected, events.next())
        assertEquals(Event.StreamStart(StreamFormat(100, 200)), events.next())
    }

    @Test
    fun rejectsUnknownMac() {
        link.open(events)
        val stranger = mac(id = MacId(ByteArray(16) { 9 }))
        stranger.sendHello()
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_UNKNOWN_MAC), stranger.receivePlain())
        assertTrue(stranger.isClosedByPhone())
        assertTrue(events.nothingWithin(200))
    }

    @Test
    fun rejectsUnsupportedVersion() {
        link.open(events)
        val mac = mac()
        mac.sendHello(version = 1)
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_UNSUPPORTED_VERSION), mac.receivePlain())
        assertTrue(mac.isClosedByPhone())
    }

    @Test
    fun rejectsBadProof() {
        link.open(events)
        val mac = mac()
        mac.authenticate(proofKey = PairingKey(ByteArray(32) { 5 }))
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_BAD_PROOF), mac.receivePlain())
        assertTrue(mac.isClosedByPhone())
        assertTrue(events.nothingWithin(200))
    }

    @Test
    fun closesSilentPeerAfterHandshakeTimeout() {
        link.open(events)
        val silent = mac()
        Thread.sleep(700)
        assertTrue(silent.isClosedByPhone())
        assertTrue(events.nothingWithin(100))
    }

    @Test
    fun closesPeerThatSendsPlainMessagesBeforeTheHandshake() {
        link.open(events)
        val legacy = mac()
        legacy.sendPlain(Message.StreamStart(100, 200))
        assertTrue(legacy.isClosedByPhone())
        assertTrue(events.nothingWithin(100))
    }

    @Test
    fun disconnectsOnPlainMessageAfterHandshake() {
        link.open(events)
        val mac = connectedMac()
        mac.sendPlain(Message.StreamStart(100, 200))
        assertEquals(Event.Disconnected, events.next())
    }

    @Test
    fun disconnectsOnOutOfOrderCounter() {
        link.open(events)
        val mac = connectedMac()
        mac.sealed(Message.StreamStart(1, 1))
        mac.sendSealed(Message.StreamStart(2, 2))
        assertEquals(Event.Disconnected, events.next())
    }

    @Test
    fun disconnectsOnTamperedMessage() {
        link.open(events)
        val mac = connectedMac()
        val sealed = mac.sealed(Message.StreamStart(1, 1))
        val tampered = sealed.box.copyOf().also { it[0] = (it[0].toInt() xor 1).toByte() }
        mac.sendPlain(Message.Sealed(sealed.counter, tampered))
        assertEquals(Event.Disconnected, events.next())
    }

    @Test
    fun unauthenticatedConnectionDoesNotReplaceCurrentMac() {
        link.open(events)
        val mac = connectedMac()
        val stranger = mac(id = MacId(ByteArray(16) { 9 }))
        stranger.sendHello()
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_UNKNOWN_MAC), stranger.receivePlain())

        mac.sendSealed(Message.StreamStart(100, 200))
        assertEquals(Event.StreamStart(StreamFormat(100, 200)), events.next())
        link.sendKeyframeRequest()
        assertEquals(Message.KeyframeRequest, mac.receiveSealed())
    }

    @Test
    fun authenticatedConnectionReplacesCurrentMac() {
        link.open(events)
        val first = connectedMac()
        val second = mac()
        second.authenticate()
        assertEquals(Event.Disconnected, events.next())
        assertEquals(Event.Connected, events.next())
        assertTrue(first.isClosedByPhone())
        link.sendKeyframeRequest()
        assertEquals(Message.KeyframeRequest, second.receiveSealed())
    }

    @Test
    fun disconnectDropsOnlyTheNamedMac() {
        link.open(events)
        val mac = connectedMac()
        link.disconnect(MacId(ByteArray(16) { 9 }))
        assertTrue(events.nothingWithin(200))
        link.disconnect(macId)
        assertEquals(Event.Disconnected, events.next())
        assertTrue(mac.isClosedByPhone())
    }

    @Test
    fun acceptsTheMacAgainAfterItDisconnects() {
        link.open(events)
        val first = connectedMac()
        first.close()
        assertEquals(Event.Disconnected, events.next())

        val second = connectedMac()
        second.sendSealed(Message.StreamStart(1512, 982))
        assertEquals(Event.StreamStart(StreamFormat(1512, 982)), events.next())
        link.sendKeyframeRequest()
        assertEquals(Message.KeyframeRequest, second.receiveSealed())
    }

    @Test
    fun forgottenMacCannotReconnect() {
        link.open(events)
        pairings.remove(macId)
        val mac = mac()
        mac.sendHello()
        assertEquals(Message.AuthRejected(Message.AuthRejected.REASON_UNKNOWN_MAC), mac.receivePlain())
    }
}
