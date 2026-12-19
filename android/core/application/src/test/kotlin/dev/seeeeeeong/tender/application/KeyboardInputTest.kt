package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.KeyModifiers
import dev.seeeeeeong.tender.domain.KeyboardKey
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class KeyboardInputTest {
    private lateinit var sink: RecordingInputSink
    private lateinit var keyboard: KeyboardInput

    @BeforeTest
    fun setUp() {
        sink = RecordingInputSink()
        keyboard = KeyboardInput(sink)
    }

    @Test
    fun committedTextIsSentAsTextInput() {
        keyboard.commit("hello")
        assertEquals(listOf<InputEvent>(InputEvent.Text("hello")), sink.events)
    }

    @Test
    fun composingTextIsNotSent() {
        keyboard.compose("ㅎ")
        keyboard.compose("하")
        keyboard.compose("한")
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun commitReplacesCompositionAndSendsOnlyCommittedText() {
        keyboard.compose("한")
        keyboard.commit("한")
        keyboard.compose("ㄱ")
        keyboard.compose("글")
        keyboard.commit("글")
        assertEquals(listOf<InputEvent>(InputEvent.Text("한"), InputEvent.Text("글")), sink.events)
    }

    @Test
    fun finishingCompositionSendsComposingText() {
        keyboard.compose("한")
        keyboard.finishComposing()
        keyboard.finishComposing()
        assertEquals(listOf<InputEvent>(InputEvent.Text("한")), sink.events)
    }

    @Test
    fun resetDiscardsComposition() {
        keyboard.compose("한")
        keyboard.reset()
        keyboard.finishComposing()
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun lineBreaksInCommittedTextBecomeEnterKeys() {
        keyboard.commit("a\nb\r\n\n")
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Text("a"),
                InputEvent.Key(KeyboardKey.ENTER),
                InputEvent.Text("b"),
                InputEvent.Key(KeyboardKey.ENTER),
                InputEvent.Key(KeyboardKey.ENTER),
            ),
            sink.events,
        )
    }

    @Test
    fun emptyCommitSendsNothing() {
        keyboard.commit("")
        assertTrue(sink.events.isEmpty())
    }

    @Test
    fun deletionsBecomeBackspaceAndForwardDeleteKeys() {
        keyboard.deleteBackward(2)
        keyboard.deleteForward(1)
        keyboard.deleteBackward(-1)
        assertEquals(
            listOf<InputEvent>(
                InputEvent.Key(KeyboardKey.BACKSPACE),
                InputEvent.Key(KeyboardKey.BACKSPACE),
                InputEvent.Key(KeyboardKey.FORWARD_DELETE),
            ),
            sink.events,
        )
    }

    @Test
    fun pressSendsKeyWithModifiers() {
        val modifiers = KeyModifiers(shift = true, command = true)
        keyboard.press(KeyboardKey.TAB, modifiers)
        assertEquals(listOf<InputEvent>(InputEvent.Key(KeyboardKey.TAB, modifiers)), sink.events)
    }
}
