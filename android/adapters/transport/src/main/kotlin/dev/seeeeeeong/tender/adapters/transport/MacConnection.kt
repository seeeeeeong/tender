package dev.seeeeeeong.tender.adapters.transport

import android.util.Log
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.protocol.MessageDecoder
import java.io.BufferedOutputStream
import java.io.IOException
import java.net.Socket

internal class MacConnection(
    private val socket: Socket,
    private val events: MacLinkEvents,
    private val wifiLock: LowLatencyWifiLock?,
) {
    private val outbound = OutboundQueue(DROPPABLE_CAPACITY)
    private val reader = Thread(::readLoop, "tender-link-reader")
    private val writer = Thread(::writeLoop, "tender-link-writer")

    val remoteAddress: String = socket.remoteSocketAddress.toString()

    fun start() {
        writer.start()
        reader.start()
    }

    fun enqueue(bytes: ByteArray, priority: OutboundQueue.Priority) {
        outbound.offer(bytes, priority)
    }

    fun close() {
        outbound.close()
        quietly { socket.close() }
    }

    fun closeAndJoin() {
        close()
        if (Thread.currentThread() !== reader) reader.join(JOIN_TIMEOUT_MILLIS)
        if (Thread.currentThread() !== writer) writer.join(JOIN_TIMEOUT_MILLIS)
    }

    private fun writeLoop() {
        try {
            val output = BufferedOutputStream(socket.getOutputStream(), WRITE_BUFFER_SIZE)
            while (true) {
                val batch = outbound.takeBatch() ?: break
                batch.forEach(output::write)
                output.flush()
            }
        } catch (error: IOException) {
            if (!socket.isClosed) Log.w(TAG, "Write to $remoteAddress failed", error)
            close()
        }
    }

    private fun readLoop() {
        wifiLock?.acquire()
        Log.i(TAG, "Mac connected from $remoteAddress")
        try {
            events.onConnected()
            val decoder = MessageDecoder()
            val input = socket.getInputStream()
            val chunk = ByteArray(READ_CHUNK_SIZE)
            while (true) {
                val count = input.read(chunk)
                if (count < 0) break
                decoder.feed(chunk, 0, count).forEach(events::dispatch)
            }
        } catch (error: Exception) {
            if (!socket.isClosed) Log.w(TAG, "Connection from $remoteAddress ended", error)
        } finally {
            close()
            wifiLock?.release()
            Log.i(TAG, "Mac disconnected from $remoteAddress")
            events.onDisconnected()
        }
    }

    private companion object {
        const val TAG = "TenderLink"
        const val READ_CHUNK_SIZE = 256 * 1024
        const val WRITE_BUFFER_SIZE = 8 * 1024
        const val DROPPABLE_CAPACITY = 32
        const val JOIN_TIMEOUT_MILLIS = 3000L
    }
}
