package dev.seeeeeeong.tender.protocol

import java.io.File
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ProtocolVectorsTest {
    private val vectorsDir = HandshakeVector.vectorsDir

    private val expected: Map<String, Message> = mapOf(
        "hello.hex" to Message.Hello(protocolVersion = 1, widthPixels = 2184, heightPixels = 1968, densityDpi = 374),
        "screen_changed.hex" to Message.ScreenChanged(widthPixels = 2520, heightPixels = 1080, densityDpi = 374),
        "frame_rendered.hex" to Message.FrameRendered(presentationTimeMicros = 1_000_000),
        "keyframe_request.hex" to Message.KeyframeRequest,
        "stream_start.hex" to Message.StreamStart(widthPixels = 2184, heightPixels = 1968),
        "video_frame.hex" to Message.VideoFrame.of(
            isKeyframe = true,
            presentationTimeMicros = 1_000_000,
            data = byteArrayOf(0x00, 0x00, 0x00, 0x01, 0x65),
        ),
        "pointer.hex" to Message.Pointer(action = Message.Pointer.ACTION_PRIMARY_DOWN, x = 32768, y = 16384),
        "scroll.hex" to Message.Scroll(x = 32768, y = 32768, deltaX = -10, deltaY = 40),
        "text_input.hex" to Message.TextInput(text = "한abc"),
        "key_input.hex" to Message.KeyInput(
            key = Message.KeyInput.KEY_ENTER,
            modifiers = Message.KeyInput.MODIFIER_SHIFT or Message.KeyInput.MODIFIER_COMMAND,
        ),
        "addresses.hex" to Message.Addresses(
            port = 7420,
            addresses = listOf(Hex.decode("c0a8000a"), Hex.decode("fd7a115ca1e000000000000000000001")),
        ),
        "device_name.hex" to Message.DeviceName(name = "Galaxy Z Fold8"),
        "pointer_delta.hex" to Message.PointerDelta(deltaX = -10, deltaY = 40),
        "cursor_button.hex" to Message.CursorButton(action = Message.CursorButton.ACTION_PRIMARY_DOWN),
        "cursor_scroll.hex" to Message.CursorScroll(deltaX = 0, deltaY = -80),
        "navigate.hex" to Message.Navigate(direction = Message.Navigate.DIRECTION_BACK),
        "auth_hello.hex" to Message.AuthHello(
            protocolVersion = 2,
            macId = HandshakeVector.macId,
            macNonce = HandshakeVector.macNonce,
        ),
        "auth_challenge.hex" to Message.AuthChallenge(
            deviceId = HandshakeVector.deviceId,
            phoneNonce = HandshakeVector.phoneNonce,
            phoneProof = HandshakeVector.phoneProof,
        ),
        "auth_proof.hex" to Message.AuthProof(macProof = HandshakeVector.macProof),
        "auth_rejected.hex" to Message.AuthRejected(reason = Message.AuthRejected.REASON_BAD_PROOF),
        "sealed_stream_start.hex" to Message.Sealed(
            counter = 0,
            box = Hex.decode("75b9e74980fb4428fd97a64206a8c4daed5cf5bd8f758d6fec84a2732b"),
        ),
        "sealed_keyframe_request.hex" to Message.Sealed(
            counter = 7,
            box = Hex.decode("9ccc5329ef5b848837d766d8ad11a92bbaeadbb061"),
        ),
    )

    @Test
    fun everyVectorFileHasAnExpectation() {
        val files = vectorsDir.listFiles { file -> file.extension == "hex" }.orEmpty().map(File::getName).toSet()
        assertTrue(files.isNotEmpty(), "No vectors found in $vectorsDir")
        assertEquals(expected.keys, files)
    }

    @Test
    fun vectorsDecodeToDocumentedValues() {
        expected.forEach { (fileName, message) ->
            val decoded = MessageDecoder().feed(readVector(fileName))
            assertEquals(listOf(message), decoded, fileName)
        }
    }

    @Test
    fun vectorsReencodeToIdenticalBytes() {
        expected.keys.forEach { fileName ->
            val bytes = readVector(fileName)
            val decoded = MessageDecoder().feed(bytes).single()
            assertContentEquals(bytes, MessageEncoder.encode(decoded), fileName)
        }
    }

    @Test
    fun videoFrameVectorIsKeyframe() {
        val frame = MessageDecoder().feed(readVector("video_frame.hex")).single() as Message.VideoFrame
        assertTrue(frame.isKeyframe)
    }

    private fun readVector(fileName: String): ByteArray = HandshakeVector.readVector(fileName)
}
