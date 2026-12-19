package dev.seeeeeeong.tender.adapters.transport

import android.util.Log
import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.protocol.HandshakeStep
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.MessageDecoder
import dev.seeeeeeong.tender.protocol.MessageEncoder
import dev.seeeeeeong.tender.protocol.PhoneHandshake
import dev.seeeeeeong.tender.protocol.ProtocolException
import dev.seeeeeeong.tender.protocol.SecureChannel
import java.io.BufferedOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.net.Socket

internal class MacConnection(
    private val socket: Socket,
    private val handshake: PhoneHandshake,
    private val handshakeTimeoutMillis: Long,
    private val events: MacLinkEvents,
    private val wifiLock: LowLatencyWifiLock?,
    private val gate: Gate,
) {
    interface Gate {
        fun admit(connection: MacConnection): Boolean
        fun dismiss(connection: MacConnection)
    }

    private val outbound = OutboundQueue(DROPPABLE_CAPACITY)
    private val reader = Thread(::readLoop, "tender-link-reader")
    private val writer = Thread(::writeLoop, "tender-link-writer")
    private lateinit var channel: SecureChannel

    @Volatile
    var macId: MacId? = null
        private set

    val remoteAddress: String = socket.remoteSocketAddress.toString()

    fun start() {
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
        if (Thread.currentThread() !== reader && reader.isAlive) reader.join(JOIN_TIMEOUT_MILLIS)
        if (Thread.currentThread() !== writer && writer.isAlive) writer.join(JOIN_TIMEOUT_MILLIS)
    }

    private fun writeLoop() {
        try {
            val output = BufferedOutputStream(socket.getOutputStream(), WRITE_BUFFER_SIZE)
            while (true) {
                val batch = outbound.takeBatch() ?: break
                batch.forEach { inner -> output.write(MessageEncoder.encode(channel.seal(inner))) }
                output.flush()
            }
        } catch (error: IOException) {
            if (!socket.isClosed) Log.w(TAG, "Write to $remoteAddress failed", error)
            close()
        }
    }

    private fun readLoop() {
        var admitted = false
        try {
            val decoder = MessageDecoder()
            val input = socket.getInputStream()
            val pending = authenticate(decoder, input, socket.getOutputStream()) ?: return
            admitted = gate.admit(this)
            if (!admitted) return
            wifiLock?.acquire()
            Log.i(TAG, "Mac $macId authenticated from $remoteAddress")
            writer.start()
            events.onConnected()
            pending.forEach(::receiveSealed)
            val chunk = ByteArray(READ_CHUNK_SIZE)
            while (true) {
                val count = input.read(chunk)
                if (count < 0) break
                decoder.feed(chunk, 0, count).forEach(::receiveSealed)
            }
        } catch (error: Exception) {
            if (!socket.isClosed) Log.w(TAG, "Connection from $remoteAddress ended", error)
        } finally {
            close()
            if (admitted) {
                wifiLock?.release()
                Log.i(TAG, "Mac disconnected from $remoteAddress")
                events.onDisconnected()
            } else {
                gate.dismiss(this)
            }
        }
    }

    private fun authenticate(decoder: MessageDecoder, input: InputStream, output: OutputStream): List<Message>? {
        val deadline = System.nanoTime() + handshakeTimeoutMillis * NANOS_PER_MILLI
        val chunk = ByteArray(HANDSHAKE_CHUNK_SIZE)
        try {
            while (true) {
                val remainingMillis = (deadline - System.nanoTime()) / NANOS_PER_MILLI
                if (remainingMillis <= 0) throw ProtocolException("Handshake timed out")
                socket.soTimeout = remainingMillis.toInt()
                val count = input.read(chunk)
                if (count < 0) return null
                val messages = decoder.feed(chunk, 0, count)
                messages.forEachIndexed { index, message ->
                    when (val step = handshake.receive(message)) {
                        is HandshakeStep.Challenge -> output.write(MessageEncoder.encode(step.reply))
                        is HandshakeStep.Rejected -> {
                            output.write(MessageEncoder.encode(step.reply))
                            output.flush()
                            Log.i(TAG, "Rejected $remoteAddress with reason ${step.reply.reason}")
                            return null
                        }
                        is HandshakeStep.Established -> {
                            channel = step.channel
                            macId = MacId(step.macId)
                            return messages.drop(index + 1)
                        }
                    }
                }
                output.flush()
            }
        } finally {
            quietly { socket.soTimeout = 0 }
        }
    }

    private fun receiveSealed(message: Message) {
        val sealed = message as? Message.Sealed
            ?: throw ProtocolException("Plain ${message.javaClass.simpleName} after the handshake")
        channel.open(sealed)?.let(events::dispatch)
    }

    private companion object {
        const val TAG = "TenderLink"
        const val READ_CHUNK_SIZE = 256 * 1024
        const val HANDSHAKE_CHUNK_SIZE = 4 * 1024
        const val WRITE_BUFFER_SIZE = 8 * 1024
        const val DROPPABLE_CAPACITY = 32
        const val JOIN_TIMEOUT_MILLIS = 3000L
        const val NANOS_PER_MILLI = 1_000_000L
    }
}
