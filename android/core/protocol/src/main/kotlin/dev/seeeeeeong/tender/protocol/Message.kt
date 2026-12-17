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
