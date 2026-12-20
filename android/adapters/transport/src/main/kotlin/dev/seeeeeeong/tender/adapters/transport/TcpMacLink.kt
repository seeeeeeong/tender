package dev.seeeeeeong.tender.adapters.transport

import android.util.Log
import dev.seeeeeeong.tender.adapters.transport.OutboundQueue.Priority
import dev.seeeeeeong.tender.domain.DeviceId
import dev.seeeeeeong.tender.domain.InputEvent
import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.MacLinkEvents
import dev.seeeeeeong.tender.domain.MacLinkPort
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.PairingLookup
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.MessageEncoder
import dev.seeeeeeong.tender.protocol.PhoneHandshake
import dev.seeeeeeong.tender.protocol.Wire
import java.io.IOException
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket

class TcpMacLink(
    private val deviceId: DeviceId,
    private val pairings: PairingLookup,
    private val port: Int = Wire.PORT,
    private val wifiLock: LowLatencyWifiLock? = null,
    private val handshakeTimeoutMillis: Long = HANDSHAKE_TIMEOUT_MILLIS,
) : MacLinkPort {
    private val stateLock = Any()
    private val admissionLock = Any()
    private var serverSocket: ServerSocket? = null
    private var acceptThread: Thread? = null
    private var connection: MacConnection? = null
    private val handshaking = mutableSetOf<MacConnection>()

    @Volatile
    private var open = false

    internal val listeningPort: Int?
        get() = synchronized(stateLock) { serverSocket?.localPort }

    val connectedMac: MacId?
        get() = synchronized(stateLock) { connection?.macId }

    override fun open(events: MacLinkEvents) {
        synchronized(stateLock) {
            check(!open) { "Link is already open" }
            open = true
            acceptThread = Thread({ acceptLoop(events) }, "tender-link-accept").apply { start() }
        }
    }

    override fun close() {
        val closing = synchronized(stateLock) {
            open = false
            Closing(serverSocket, acceptThread, listOfNotNull(connection) + handshaking).also {
                serverSocket = null
                acceptThread = null
                connection = null
                handshaking.clear()
            }
        }
        quietly { closing.server?.close() }
        closing.accept?.interrupt()
        closing.accept?.join(JOIN_TIMEOUT_MILLIS)
        closing.connections.forEach(MacConnection::closeAndJoin)
    }

    fun disconnect(macId: MacId) {
        val target = synchronized(stateLock) { connection?.takeIf { it.macId == macId } }
        target?.close()
    }

    override fun sendHello(screen: ScreenSize) = send(screen.toHello(), Priority.ESSENTIAL)

    override fun sendScreenChanged(screen: ScreenSize) = send(screen.toScreenChanged(), Priority.ESSENTIAL)

    override fun sendDeviceName(name: String) = send(Message.DeviceName(name), Priority.ESSENTIAL)

    override fun sendAddresses(addresses: List<NetworkAddress>) = send(addresses.toAddresses(port), Priority.ESSENTIAL)

    override fun sendFrameRendered(presentationTimeMicros: Long) =
        send(Message.FrameRendered(presentationTimeMicros), Priority.DROPPABLE)

    override fun sendKeyframeRequest() = send(Message.KeyframeRequest, Priority.ESSENTIAL)

    override fun sendInput(event: InputEvent) = send(event.toMessage(), Priority.ESSENTIAL)

    private fun send(message: Message, priority: Priority) {
        val target = synchronized(stateLock) { connection } ?: return
        target.enqueue(MessageEncoder.encode(message), priority)
    }

    private val gate = object : MacConnection.Gate {
        override fun admit(connection: MacConnection): Boolean = synchronized(admissionLock) {
            val previous = synchronized(stateLock) {
                if (!open || !handshaking.remove(connection)) return false
                this@TcpMacLink.connection.also { this@TcpMacLink.connection = null }
            }
            previous?.closeAndJoin()
            synchronized(stateLock) {
                if (open) this@TcpMacLink.connection = connection
                open
            }
        }

        override fun dismiss(connection: MacConnection) {
            synchronized(stateLock) { handshaking.remove(connection) }
        }
    }

    private fun acceptLoop(events: MacLinkEvents) {
        while (open) {
            val server = bindServer() ?: return
            try {
                while (open) {
                    val socket = server.accept().apply { tcpNoDelay = true }
                    startHandshake(socket, events)
                }
            } catch (error: IOException) {
                if (open) Log.w(TAG, "Accept failed; rebinding", error)
            } finally {
                quietly { server.close() }
            }
        }
    }

    private fun startHandshake(socket: Socket, events: MacLinkEvents) {
        val candidate = MacConnection(socket, newHandshake(), handshakeTimeoutMillis, events, wifiLock, gate)
        val accepted = synchronized(stateLock) {
            val admissible = open && handshaking.size < MAX_PENDING_HANDSHAKES
            if (admissible) handshaking += candidate
            admissible
        }
        if (accepted) candidate.start() else quietly { socket.close() }
    }

    private fun newHandshake() = PhoneHandshake(
        deviceId = deviceId.toByteArray(),
        keys = { macId -> pairings.find(MacId(macId))?.key?.toByteArray() },
    )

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
                    Log.i(TAG, "Listening on port ${server.localPort}")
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

    private class Closing(
        val server: ServerSocket?,
        val accept: Thread?,
        val connections: List<MacConnection>,
    )

    private companion object {
        const val TAG = "TenderLink"
        const val RECEIVE_BUFFER_SIZE = 4 * 1024 * 1024
        const val RETRY_DELAY_MILLIS = 1000L
        const val JOIN_TIMEOUT_MILLIS = 3000L
        const val HANDSHAKE_TIMEOUT_MILLIS = 5000L
        const val MAX_PENDING_HANDSHAKES = 8
    }
}
