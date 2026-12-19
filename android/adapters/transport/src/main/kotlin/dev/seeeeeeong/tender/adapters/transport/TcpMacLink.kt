package dev.seeeeeeong.tender.adapters.transport

import android.util.Log
import dev.seeeeeeong.tender.adapters.transport.OutboundQueue.Priority
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.MacLinkPort
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.MessageEncoder
import dev.seeeeeeong.tender.protocol.Wire
import java.io.IOException
import java.net.InetSocketAddress
import java.net.ServerSocket

class TcpMacLink(
    private val port: Int = Wire.PORT,
    private val wifiLock: LowLatencyWifiLock? = null,
) : MacLinkPort {
    private val stateLock = Any()
    private var serverSocket: ServerSocket? = null
    private var acceptThread: Thread? = null
    private var connection: MacConnection? = null

    @Volatile
    private var open = false

    override fun open(events: MacLinkEvents) {
        synchronized(stateLock) {
            check(!open) { "Link is already open" }
            open = true
            acceptThread = Thread({ acceptLoop(events) }, "tender-link-accept").apply { start() }
        }
    }

    override fun close() {
        val (server, accept, current) = synchronized(stateLock) {
            open = false
            Closing(serverSocket, acceptThread, connection).also {
                serverSocket = null
                acceptThread = null
                connection = null
            }
        }
        quietly { server?.close() }
        accept?.interrupt()
        accept?.join(JOIN_TIMEOUT_MILLIS)
        current?.closeAndJoin()
    }

    override fun sendHello(screen: ScreenSize) = send(screen.toHello(), Priority.ESSENTIAL)

    override fun sendScreenChanged(screen: ScreenSize) = send(screen.toScreenChanged(), Priority.ESSENTIAL)

    override fun sendFrameRendered(presentationTimeMicros: Long) =
        send(Message.FrameRendered(presentationTimeMicros), Priority.DROPPABLE)

    override fun sendKeyframeRequest() = send(Message.KeyframeRequest, Priority.ESSENTIAL)

    override fun sendInput(event: InputEvent) = send(event.toMessage(), Priority.ESSENTIAL)

    private fun send(message: Message, priority: Priority) {
        val target = synchronized(stateLock) { connection } ?: return
        target.enqueue(MessageEncoder.encode(message), priority)
    }

    private fun acceptLoop(events: MacLinkEvents) {
        while (open) {
            val server = bindServer() ?: return
            try {
                while (open) {
                    val socket = server.accept().apply { tcpNoDelay = true }
                    val previous = synchronized(stateLock) { connection }
                    previous?.closeAndJoin()
                    val next = MacConnection(socket, events, wifiLock)
                    val accepted = synchronized(stateLock) {
                        if (open) connection = next
                        open
                    }
                    if (accepted) next.start() else quietly { socket.close() }
                }
            } catch (error: IOException) {
                if (open) Log.w(TAG, "Accept failed; rebinding", error)
            } finally {
                quietly { server.close() }
            }
        }
    }

    private fun bindServer(): ServerSocket? {
        while (open) {
            try {
                val server = ServerSocket().apply {
                    reuseAddress = true
                    receiveBufferSize = RECEIVE_BUFFER_SIZE
                    bind(InetSocketAddress(port))
                }
                val stillOpen = synchronized(stateLock) {
                    if (open) serverSocket = server
                    open
                }
                if (stillOpen) {
                    Log.i(TAG, "Listening on port $port")
                    return server
                }
                server.close()
                return null
            } catch (error: IOException) {
                Log.w(TAG, "Cannot bind port $port; retrying", error)
                try {
                    Thread.sleep(RETRY_DELAY_MILLIS)
                } catch (_: InterruptedException) {
                    return null
                }
            }
        }
        return null
    }

    private data class Closing(
        val server: ServerSocket?,
        val accept: Thread?,
        val connection: MacConnection?,
    )

    private companion object {
        const val TAG = "TenderLink"
        const val RECEIVE_BUFFER_SIZE = 4 * 1024 * 1024
        const val RETRY_DELAY_MILLIS = 1000L
        const val JOIN_TIMEOUT_MILLIS = 3000L
    }
}
