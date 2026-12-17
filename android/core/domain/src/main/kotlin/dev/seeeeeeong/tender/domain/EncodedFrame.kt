package dev.seeeeeeong.tender.domain

class EncodedFrame(
    val isKeyframe: Boolean,
    val presentationTimeMicros: Long,
    val annexB: ByteArray,
) {
    override fun equals(other: Any?): Boolean =
        other is EncodedFrame &&
            isKeyframe == other.isKeyframe &&
            presentationTimeMicros == other.presentationTimeMicros &&
            annexB.contentEquals(other.annexB)

    override fun hashCode(): Int =
        31 * (31 * isKeyframe.hashCode() + presentationTimeMicros.hashCode()) + annexB.contentHashCode()

    override fun toString(): String =
        "EncodedFrame(isKeyframe=$isKeyframe, presentationTimeMicros=$presentationTimeMicros, size=${annexB.size})"
}
