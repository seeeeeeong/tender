package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.application.FakeFrameDecoder.Call
import dev.seeeeeeong.tender.application.FakeMacLink.Sent
import dev.seeeeeeong.tender.domain.CursorAction
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.KeyboardKey
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.PointerAction
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.domain.StreamPoint
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class ViewerSessionTest {
    private val unfolded = ScreenSize(2184, 1968, 374)
    private val folded = ScreenSize(1080, 2520, 374)
    private val format = StreamFormat(2184, 1968)
    private val keyframe = EncodedFrame(true, 0, byteArrayOf(0, 0, 0, 1, 0x65))
    private val deltaFrame = EncodedFrame(false, 16_666, byteArrayOf(0, 0, 0, 1, 0x41))

    private val deviceName = "Galaxy Z Fold8"
    private val wifi = NetworkAddress(byteArrayOf(192.toByte(), 168.toByte(), 0, 10))
    private val tailscale = NetworkAddress(byteArrayOf(100, 101, 102, 103))

    private fun introduction(screen: ScreenSize, addresses: List<NetworkAddress> = emptyList()) =
        listOf(Sent.Hello(screen), Sent.DeviceName(deviceName), Sent.Addresses(addresses))

    private lateinit var link: FakeMacLink
    private lateinit var decoder: FakeFrameDecoder
    private lateinit var clock: FakeClock
    private lateinit var states: RecordingStateListener
    private lateinit var session: ViewerSession

    @BeforeTest
    fun setUp() {
        link = FakeMacLink()
        decoder = FakeFrameDecoder()
        clock = FakeClock()
        states = RecordingStateListener()
        session = ViewerSession(link, decoder, clock, states, deviceName)
        session.start()
    }

    private val events get() = requireNotNull(link.events)
    private val decoderEvents get() = requireNotNull(decoder.events)

    private fun startStreaming() {
        session.updateScreen(unfolded)
        events.onConnected()
        events.onStreamStart(format)
        link.sent.clear()
    }

    @Test
    fun startOpensLinkBindsDecoderAndListens() {
        assertNotNull(link.events)
        assertNotNull(decoder.events)
        assertEquals(listOf<ViewerState>(ViewerState.Listening), states.states)
    }

    @Test
    fun sendsHelloWithCurrentScreenOnConnect() {
        session.updateScreen(unfolded)
        events.onConnected()
        assertEquals(introduction(unfolded), link.sent)
        assertEquals(ViewerState.Connected, states.states.last())
    }

    @Test
    fun sendsHelloOnceScreenIsKnownWhenConnectedFirst() {
        events.onConnected()
        assertTrue(link.sent.isEmpty())
        session.updateScreen(unfolded)
        assertEquals(introduction(unfolded), link.sent)
    }

    @Test
    fun configuresDecoderOnStreamStart() {
        session.updateScreen(unfolded)
        events.onConnected()
        decoder.calls.clear()
        events.onStreamStart(format)
        assertEquals(listOf<Call>(Call.Configure(format)), decoder.calls)
        assertEquals(ViewerState.Streaming(format), states.states.last())
    }

    @Test
    fun reconfiguresDecoderOnNextStreamStart() {
        events.onConnected()
        events.onStreamStart(format)
        val resized = StreamFormat(2520, 1080)
        events.onStreamStart(resized)
        assertEquals(Call.Configure(resized), decoder.calls.last())
        assertEquals(ViewerState.Streaming(resized), states.states.last())
    }

    @Test
    fun forwardsFramesToDecoder() {
        events.onConnected()
        events.onStreamStart(format)
        decoder.calls.clear()
        events.onFrame(keyframe)
        events.onFrame(deltaFrame)
        assertEquals(listOf<Call>(Call.Decode(keyframe), Call.Decode(deltaFrame)), decoder.calls)
    }

    @Test
    fun ignoresFramesBeforeStreamStart() {
        events.onConnected()
        decoder.calls.clear()
        events.onFrame(keyframe)
        assertTrue(decoder.calls.isEmpty())
    }

    @Test
    fun sendsScreenChangedWhenScreenChanges() {
        session.updateScreen(unfolded)
        events.onConnected()
        session.updateScreen(folded)
        assertEquals(introduction(unfolded) + Sent.ScreenChanged(folded), link.sent)
    }

    @Test
    fun doesNotResendUnchangedScreen() {
        session.updateScreen(unfolded)
        events.onConnected()
        session.updateScreen(unfolded)
        assertEquals(introduction(unfolded), link.sent)
    }

    @Test
    fun sendsNothingWhileDisconnected() {
        session.updateScreen(unfolded)
        session.updateScreen(folded)
        assertTrue(link.sent.isEmpty())
    }

    @Test
    fun releasesDecoderOnDisconnectAndWaitsForNextConnection() {
        session.updateScreen(unfolded)
        events.onConnected()
        events.onStreamStart(format)
        decoder.calls.clear()
        events.onDisconnected()
        assertEquals(listOf<Call>(Call.Release), decoder.calls)
        assertEquals(ViewerState.Listening, states.states.last())

        decoder.calls.clear()
        events.onFrame(keyframe)
        assertTrue(decoder.calls.isEmpty())
    }

    @Test
    fun sendsHelloAgainOnReconnect() {
        session.updateScreen(unfolded)
        events.onConnected()
        events.onDisconnected()
        session.updateScreen(folded)
        events.onConnected()
        assertEquals(introduction(unfolded) + introduction(folded), link.sent)
    }

    @Test
    fun ignoresStreamStartWhileDisconnected() {
        decoder.calls.clear()
        events.onStreamStart(format)
        assertTrue(decoder.calls.isEmpty())
    }

    @Test
    fun stopClosesLinkAndReleasesDecoder() {
        events.onConnected()
        events.onStreamStart(format)
        session.stop()
        assertTrue(link.closed)
        assertEquals(Call.Release, decoder.calls.last())
    }

    @Test
    fun forwardsRenderedFramesAsFrameRendered() {
        startStreaming()
        decoderEvents.onFrameRendered(1_000_000)
        decoderEvents.onFrameRendered(1_016_666)
        assertEquals(listOf<Sent>(Sent.FrameRendered(1_000_000), Sent.FrameRendered(1_016_666)), link.sent)
    }

    @Test
    fun ignoresRenderedFramesWhenNotStreaming() {
        decoderEvents.onFrameRendered(1)
        events.onConnected()
        decoderEvents.onFrameRendered(2)
        assertTrue(link.sent.none { it is Sent.FrameRendered })
    }

    @Test
    fun sendsKeyframeRequestWhenDecoderNeedsKeyframe() {
        startStreaming()
        decoderEvents.onKeyframeNeeded()
        assertEquals(listOf<Sent>(Sent.KeyframeRequest), link.sent)
    }

    @Test
    fun throttlesKeyframeRequestsToOnePerSecond() {
        startStreaming()
        decoderEvents.onKeyframeNeeded()
        clock.advanceBy(300)
        decoderEvents.onKeyframeNeeded()
        decoderEvents.onKeyframeNeeded()
        assertEquals(1, link.sent.count { it == Sent.KeyframeRequest })
        assertEquals(1, clock.scheduledCount)

        clock.advanceBy(699)
        assertEquals(1, link.sent.count { it == Sent.KeyframeRequest })
        clock.advanceBy(1)
        assertEquals(2, link.sent.count { it == Sent.KeyframeRequest })
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun sendsImmediatelyOnceIntervalHasPassed() {
        startStreaming()
        decoderEvents.onKeyframeNeeded()
        clock.advanceBy(1000)
        decoderEvents.onKeyframeNeeded()
        assertEquals(listOf<Sent>(Sent.KeyframeRequest, Sent.KeyframeRequest), link.sent)
        assertEquals(0, clock.scheduledCount)
    }

    @Test
    fun ignoresKeyframeNeededWhenNotStreaming() {
        decoderEvents.onKeyframeNeeded()
        events.onConnected()
        decoderEvents.onKeyframeNeeded()
        assertTrue(link.sent.none { it == Sent.KeyframeRequest })
    }

    @Test
    fun dropsDeferredKeyframeRequestOnDisconnect() {
        startStreaming()
        decoderEvents.onKeyframeNeeded()
        decoderEvents.onKeyframeNeeded()
        events.onDisconnected()
        assertEquals(0, clock.scheduledCount)
        clock.advanceBy(2000)
        assertEquals(listOf<Sent>(Sent.KeyframeRequest), link.sent)
    }

    @Test
    fun newConnectionMayRequestKeyframeImmediately() {
        startStreaming()
        decoderEvents.onKeyframeNeeded()
        events.onDisconnected()
        startStreaming()
        decoderEvents.onKeyframeNeeded()
        assertEquals(listOf<Sent>(Sent.KeyframeRequest), link.sent)
    }

    @Test
    fun forwardsInputWhileStreaming() {
        startStreaming()
        val click = InputEvent.Pointer(PointerAction.PRIMARY_DOWN, StreamPoint(10, 20))
        val enter = InputEvent.Key(KeyboardKey.ENTER)
        session.sendInput(click)
        session.sendInput(enter)
        assertEquals(listOf<Sent>(Sent.Input(click), Sent.Input(enter)), link.sent)
    }

    @Test
    fun forwardsTrackpadInputWhileStreaming() {
        startStreaming()
        val trackpad = listOf<InputEvent>(
            InputEvent.PointerDelta(-10, 40),
            InputEvent.CursorButton(CursorAction.PRIMARY_DOWN),
            InputEvent.CursorScroll(0, -80),
        )
        trackpad.forEach(session::sendInput)
        assertEquals(trackpad.map<InputEvent, Sent>(Sent::Input), link.sent)
    }

    @Test
    fun dropsTrackpadInputWhenNotStreaming() {
        val click = InputEvent.CursorButton(CursorAction.SECONDARY_CLICK)
        session.sendInput(click)
        session.updateScreen(unfolded)
        events.onConnected()
        session.sendInput(InputEvent.PointerDelta(1, 1))
        assertTrue(link.sent.none { it is Sent.Input })
    }

    @Test
    fun dropsInputWhenNotStreaming() {
        val text = InputEvent.Text("a")
        session.sendInput(text)
        session.updateScreen(unfolded)
        events.onConnected()
        session.sendInput(text)
        events.onStreamStart(format)
        events.onDisconnected()
        session.sendInput(text)
        assertTrue(link.sent.none { it is Sent.Input })
    }

    @Test
    fun introducesWithCurrentAddresses() {
        session.updateAddresses(listOf(wifi, tailscale))
        session.updateScreen(unfolded)
        events.onConnected()
        assertEquals(introduction(unfolded, listOf(wifi, tailscale)), link.sent)
    }

    @Test
    fun resendsAddressesWhenTheyChange() {
        session.updateAddresses(listOf(wifi))
        session.updateScreen(unfolded)
        events.onConnected()
        link.sent.clear()
        session.updateAddresses(listOf(wifi, tailscale))
        session.updateAddresses(listOf(wifi, tailscale))
        session.updateAddresses(emptyList())
        assertEquals(listOf<Sent>(Sent.Addresses(listOf(wifi, tailscale)), Sent.Addresses(emptyList())), link.sent)
    }

    @Test
    fun holdsAddressesUntilHelloIsSent() {
        events.onConnected()
        session.updateAddresses(listOf(wifi))
        assertTrue(link.sent.isEmpty())
        session.updateScreen(unfolded)
        assertEquals(introduction(unfolded, listOf(wifi)), link.sent)
    }

    @Test
    fun sendsNoAddressesWhileDisconnected() {
        session.updateScreen(unfolded)
        session.updateAddresses(listOf(wifi))
        assertTrue(link.sent.isEmpty())
    }

    @Test
    fun reintroducesAfterReconnect() {
        session.updateAddresses(listOf(wifi))
        session.updateScreen(unfolded)
        events.onConnected()
        events.onDisconnected()
        events.onConnected()
        assertEquals(introduction(unfolded, listOf(wifi)) + introduction(unfolded, listOf(wifi)), link.sent)
    }
}
