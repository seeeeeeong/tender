package dev.seeeeeeong.tender.adapters.decoder

import android.media.MediaCodecInfo
import android.media.MediaCodecInfo.CodecCapabilities
import android.media.MediaCodecList
import android.media.MediaFormat
import dev.seeeeeeong.tender.domain.StreamFormat

internal data class AvcDecoderChoice(
    val codecName: String,
    val supportsLowLatency: Boolean,
)

internal object AvcDecoderSelector {
    const val MIME_TYPE: String = MediaFormat.MIMETYPE_VIDEO_AVC

    fun choose(format: StreamFormat): AvcDecoderChoice? =
        MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
            .asSequence()
            .filter { info -> !info.isEncoder && info.supportedTypes.any { it.equals(MIME_TYPE, ignoreCase = true) } }
            .mapNotNull { info -> candidate(info, format) }
            .sortedByDescending { it.score }
            .firstOrNull()
            ?.choice

    private fun candidate(info: MediaCodecInfo, format: StreamFormat): Candidate? {
        val capabilities = runCatching { info.getCapabilitiesForType(MIME_TYPE) }.getOrNull() ?: return null
        val sizeSupported = capabilities.videoCapabilities
            ?.isSizeSupported(format.widthPixels, format.heightPixels) ?: false
        if (!sizeSupported) return null
        val lowLatency = capabilities.isFeatureSupported(CodecCapabilities.FEATURE_LowLatency)
        val score = (if (info.isHardwareAccelerated) 2 else 0) + (if (lowLatency) 1 else 0)
        return Candidate(AvcDecoderChoice(info.name, lowLatency), score)
    }

    private class Candidate(val choice: AvcDecoderChoice, val score: Int)
}
