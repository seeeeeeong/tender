package dev.seeeeeeong.tender.adapters.decoder

import android.media.MediaCodec
import android.media.MediaFormat
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.util.Log
import android.view.Surface
import dev.seeeeeeong.tender.domain.EncodedFrame
import dev.seeeeeeong.tender.domain.FrameDecoderEvents
import dev.seeeeeeong.tender.domain.FrameDecoderPort
import dev.seeeeeeong.tender.domain.StreamFormat
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class MediaCodecFrameDecoder : FrameDecoderPort {
    private val thread = HandlerThread("tender-decoder").apply { start() }
    private val handler = Handler(thread.looper)

    private var surface: Surface? = null
    private var format: StreamFormat? = null
    private var codec: MediaCodec? = null
    private val freeInputBuffers = ArrayDeque<Int>()
    private val pendingFrames = ArrayDeque<EncodedFrame>()
    private var awaitingKeyframe = true

    @Volatile
    private var events: FrameDecoderEvents? = null

    fun attachSurface(surface: Surface) {
        handler.post {
            this.surface = surface
            restartCodec()
        }
    }

    fun detachSurface() {
        runOnDecoderThreadAndWait {
            stopCodec()
            surface = null
        }
    }

    fun shutdown() {
        runOnDecoderThreadAndWait {
            stopCodec()
            format = null
            surface = null
        }
        thread.quitSafely()
    }

    override fun bind(events: FrameDecoderEvents) {
        this.events = events
    }

    override fun configure(format: StreamFormat) {
        handler.post {
            this.format = format
            restartCodec()
        }
    }

    override fun decode(frame: EncodedFrame) {
        handler.post { enqueue(frame) }
    }

    override fun release() {
        handler.post {
            stopCodec()
            format = null
        }
    }

    private fun enqueue(frame: EncodedFrame) {
        if (codec == null) return
        if (frame.isKeyframe) {
            pendingFrames.clear()
            awaitingKeyframe = false
        }
        if (awaitingKeyframe) {
            events?.onKeyframeNeeded()
            return
        }
        if (pendingFrames.size >= MAX_PENDING_FRAMES) {
            dropUntilKeyframe("Decoder is falling behind")
            return
        }
        pendingFrames.addLast(frame)
        feedCodec()
    }

    private fun feedCodec() {
        val activeCodec = codec ?: return
        while (freeInputBuffers.isNotEmpty() && pendingFrames.isNotEmpty()) {
            val index = freeInputBuffers.first()
            val frame = pendingFrames.removeFirst()
            val buffer = activeCodec.getInputBuffer(index)
            if (buffer == null) {
                dropUntilKeyframe("Input buffer $index is unavailable")
                return
            }
            if (frame.annexB.size > buffer.capacity()) {
                dropUntilKeyframe("Frame of ${frame.annexB.size} bytes exceeds input buffer of ${buffer.capacity()} bytes")
                return
            }
            freeInputBuffers.removeFirst()
            buffer.clear()
            buffer.put(frame.annexB)
            val flags = if (frame.isKeyframe) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
            activeCodec.queueInputBuffer(index, 0, frame.annexB.size, frame.presentationTimeMicros, flags)
        }
    }

    private fun dropUntilKeyframe(reason: String) {
        pendingFrames.clear()
        awaitingKeyframe = true
        Log.w(TAG, "$reason; dropping frames until the next keyframe")
        events?.onKeyframeNeeded()
    }

    private fun restartCodec() {
        stopCodec()
        val target = surface ?: return
        val streamFormat = format ?: return
        val choice = AvcDecoderSelector.choose(streamFormat)
        val newCodec = try {
            choice?.let { MediaCodec.createByCodecName(it.codecName) }
                ?: MediaCodec.createDecoderByType(AvcDecoderSelector.MIME_TYPE)
        } catch (error: Exception) {
            Log.e(TAG, "Cannot create an H.264 decoder", error)
            return
        }
        try {
            newCodec.setCallback(callback, handler)
            newCodec.configure(mediaFormat(streamFormat, choice?.supportsLowLatency == true), target, null, 0)
            newCodec.start()
        } catch (error: Exception) {
            Log.e(TAG, "Cannot start ${newCodec.name} for $streamFormat", error)
            quietly { newCodec.release() }
            return
        }
        codec = newCodec
        awaitingKeyframe = true
        events?.onKeyframeNeeded()
        Log.i(TAG, "Decoder ${newCodec.name} started for $streamFormat, lowLatency=${choice?.supportsLowLatency == true}")
    }

    private fun stopCodec() {
        val activeCodec = codec ?: return
        codec = null
        quietly { activeCodec.stop() }
        quietly { activeCodec.release() }
        freeInputBuffers.clear()
        pendingFrames.clear()
    }

    private fun mediaFormat(streamFormat: StreamFormat, lowLatency: Boolean): MediaFormat =
        MediaFormat.createVideoFormat(AvcDecoderSelector.MIME_TYPE, streamFormat.widthPixels, streamFormat.heightPixels)
            .apply {
                setInteger(
                    MediaFormat.KEY_MAX_INPUT_SIZE,
                    maxOf(streamFormat.widthPixels * streamFormat.heightPixels, MIN_INPUT_BUFFER_SIZE),
                )
                setInteger(MediaFormat.KEY_PRIORITY, REALTIME_PRIORITY)
                if (lowLatency) setInteger(MediaFormat.KEY_LOW_LATENCY, 1)
            }

    private fun runOnDecoderThreadAndWait(block: () -> Unit) {
        if (Looper.myLooper() == thread.looper) {
            block()
            return
        }
        val done = CountDownLatch(1)
        val posted = handler.post {
            try {
                block()
            } finally {
                done.countDown()
            }
        }
        if (posted) done.await(BLOCKING_TIMEOUT_MILLIS, TimeUnit.MILLISECONDS)
    }

    private val callback = object : MediaCodec.Callback() {
        override fun onInputBufferAvailable(source: MediaCodec, index: Int) {
            if (source !== codec) return
            freeInputBuffers.addLast(index)
            feedCodec()
        }

        override fun onOutputBufferAvailable(source: MediaCodec, index: Int, info: MediaCodec.BufferInfo) {
            if (source !== codec) return
            source.releaseOutputBuffer(index, true)
            if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                events?.onFrameRendered(info.presentationTimeUs)
            }
        }

        override fun onError(source: MediaCodec, error: MediaCodec.CodecException) {
            if (source !== codec) return
            Log.e(TAG, "Decoder error, restarting", error)
            restartCodec()
        }

        override fun onOutputFormatChanged(source: MediaCodec, format: MediaFormat) = Unit
    }

    private companion object {
        const val TAG = "TenderDecoder"
        const val MAX_PENDING_FRAMES = 4
        const val MIN_INPUT_BUFFER_SIZE = 1024 * 1024
        const val REALTIME_PRIORITY = 0
        const val BLOCKING_TIMEOUT_MILLIS = 2000L
    }
}
