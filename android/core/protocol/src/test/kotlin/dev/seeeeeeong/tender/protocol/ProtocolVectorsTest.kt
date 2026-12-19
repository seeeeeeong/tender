package dev.seeeeeeong.tender.protocol

import java.io.File
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ProtocolVectorsTest {
    private val vectorsDir = File(
        requireNotNull(System.getProperty("tender.protocolVectorsDir")) { "tender.protocolVectorsDir is not set" },
    )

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

    private fun readVector(fileName: String): ByteArray = Hex.decode(File(vectorsDir, fileName).readText())
}
