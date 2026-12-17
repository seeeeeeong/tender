package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.application.FakeFrameDecoder.Call
import dev.seeeeeeong.tender.application.FakeMacLink.Sent
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamFormat
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ViewerSessionTest {
    private val unfolded = ScreenSize(2184, 1968, 374)
    private val folded = ScreenSize(1080, 2520, 374)
    private val format = StreamFormat(2184, 1968)
    private val keyframe = EncodedFrame(true, 0, byteArrayOf(0, 0, 0, 1, 0x65))
    private val deltaFrame = EncodedFrame(false, 16_666, byteArrayOf(0, 0, 0, 1, 0x41))

    private lateinit var link: FakeMacLink
    private lateinit var decoder: FakeFrameDecoder
    private lateinit var states: RecordingStateListener
    private lateinit var session: ViewerSession

    @BeforeTest
    fun setUp() {
        link = FakeMacLink()
        decoder = FakeFrameDecoder()
        states = RecordingStateListener()
        session = ViewerSession(link, decoder, states)
        session.start()
    }

    private val events get() = requireNotNull(link.events)

    @Test
    fun startOpensLinkAndListens() {
        assertEquals(session, link.events)
        assertEquals(listOf<ViewerState>(ViewerState.Listening), states.states)
    }

    @Test
    fun sendsHelloWithCurrentScreenOnConnect() {
        session.updateScreen(unfolded)
        events.onConnected()
        assertEquals(listOf<Sent>(Sent.Hello(unfolded)), link.sent)
        assertEquals(ViewerState.Connected, states.states.last())
    }

    @Test
    fun sendsHelloOnceScreenIsKnownWhenConnectedFirst() {
        events.onConnected()
        assertTrue(link.sent.isEmpty())
        session.updateScreen(unfolded)
        assertEquals(listOf<Sent>(Sent.Hello(unfolded)), link.sent)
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
        assertEquals(listOf(Sent.Hello(unfolded), Sent.ScreenChanged(folded)), link.sent)
    }

    @Test
    fun doesNotResendUnchangedScreen() {
        session.updateScreen(unfolded)
        events.onConnected()
        session.updateScreen(unfolded)
        assertEquals(listOf<Sent>(Sent.Hello(unfolded)), link.sent)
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
        assertEquals(listOf<Sent>(Sent.Hello(unfolded), Sent.Hello(folded)), link.sent)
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
}
