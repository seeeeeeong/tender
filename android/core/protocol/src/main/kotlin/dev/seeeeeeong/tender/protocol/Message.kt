package dev.seeeeeeong.tender.protocol

sealed interface Message {
    data class Hello(
        val protocolVersion: Int,
        val widthPixels: Int,
        val heightPixels: Int,
        val densityDpi: Int,
    ) : Message

    data class ScreenChanged(
        val widthPixels: Int,
        val heightPixels: Int,
        val densityDpi: Int,
    ) : Message

    data class FrameRendered(
        val presentationTimeMicros: Long,
    ) : Message

    data object KeyframeRequest : Message

    data class Pointer(
        val action: Int,
        val x: Int,
        val y: Int,
    ) : Message {
        companion object {
            const val ACTION_MOVE: Int = 0
            const val ACTION_PRIMARY_DOWN: Int = 1
            const val ACTION_PRIMARY_UP: Int = 2
            const val ACTION_SECONDARY_CLICK: Int = 3
        }
    }

    data class Scroll(
        val x: Int,
        val y: Int,
        val deltaX: Int,
        val deltaY: Int,
    ) : Message

    data class TextInput(
        val text: String,
    ) : Message

    data class KeyInput(
        val key: Int,
        val modifiers: Int,
    ) : Message {
        companion object {
            const val KEY_BACKSPACE: Int = 1
            const val KEY_ENTER: Int = 2
            const val KEY_TAB: Int = 3
            const val KEY_ESCAPE: Int = 4
            const val KEY_LEFT: Int = 5
            const val KEY_RIGHT: Int = 6
            const val KEY_UP: Int = 7
            const val KEY_DOWN: Int = 8
            const val KEY_FORWARD_DELETE: Int = 9

            const val MODIFIER_SHIFT: Int = 0x01
            const val MODIFIER_CONTROL: Int = 0x02
            const val MODIFIER_OPTION: Int = 0x04
            const val MODIFIER_COMMAND: Int = 0x08
        }
    }

    data class StreamStart(
        val widthPixels: Int,
        val heightPixels: Int,
    ) : Message

    class VideoFrame(
        val flags: Int,
        val presentationTimeMicros: Long,
        val data: ByteArray,
    ) : Message {
        val isKeyframe: Boolean get() = flags and KEYFRAME_FLAG != 0

        override fun equals(other: Any?): Boolean =
            other is VideoFrame &&
                flags == other.flags &&
                presentationTimeMicros == other.presentationTimeMicros &&
                data.contentEquals(other.data)

        override fun hashCode(): Int =
            31 * (31 * flags + presentationTimeMicros.hashCode()) + data.contentHashCode()

        override fun toString(): String =
            "VideoFrame(flags=$flags, presentationTimeMicros=$presentationTimeMicros, size=${data.size})"

        companion object {
            const val KEYFRAME_FLAG: Int = 0x01

            fun of(isKeyframe: Boolean, presentationTimeMicros: Long, data: ByteArray): VideoFrame =
                VideoFrame(if (isKeyframe) KEYFRAME_FLAG else 0, presentationTimeMicros, data)
        }
    }
}
