package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.PairingKey
import dev.seeeeeeong.tender.protocol.HandshakeCrypto
import dev.seeeeeeong.tender.protocol.Message
import dev.seeeeeeong.tender.protocol.MessageDecoder
import dev.seeeeeeong.tender.protocol.MessageEncoder
import dev.seeeeeeong.tender.protocol.SecureChannel
import dev.seeeeeeong.tender.protocol.Wire
import java.io.Closeable
import java.net.InetSocketAddress
import java.net.Socket
import java.net.SocketTimeoutException

class FakeMac(port: Int, private val macId: MacId, private val key: PairingKey) : Closeable {
    private val socket = Socket().apply {
        connect(InetSocketAddress("127.0.0.1", port), TIMEOUT_MILLIS)
        soTimeout = TIMEOUT_MILLIS
    }
    private val decoder = MessageDecoder()
    private val received = ArrayDeque<Message>()
    private val macNonce = ByteArray(Wire.NONCE_SIZE) { (it * 7).toByte() }
    private var channel: SecureChannel? = null

    fun sendPlain(message: Message) {
        sendRaw(MessageEncoder.encode(message))
    }

    fun sendRaw(bytes: ByteArray) {
        socket.getOutputStream().apply {
            write(bytes)
            flush()
        }
    }

    fun sendHello(version: Int = Wire.PROTOCOL_VERSION) {
        sendPlain(Message.AuthHello(version, macId.toByteArray(), macNonce))
    }

    fun authenticate(proofKey: PairingKey = key): Message.AuthChallenge {
        sendHello()
        val challenge = receivePlain() as Message.AuthChallenge
        val transcript = HandshakeCrypto.transcript(macId.toByteArray(), challenge.deviceId, macNonce, challenge.phoneNonce)
        check(HandshakeCrypto.proofsMatch(HandshakeCrypto.phoneProof(key.toByteArray(), transcript), challenge.phoneProof)) {
            "Phone proof does not verify"
        }
        sendPlain(Message.AuthProof(HandshakeCrypto.macProof(proofKey.toByteArray(), transcript)))
        channel = SecureChannel.forMac(HandshakeCrypto.sessionKeys(key.toByteArray(), macNonce, challenge.phoneNonce))
        return challenge
    }

    fun proofAndSealed(challenge: Message.AuthChallenge, message: Message): ByteArray {
        val transcript = HandshakeCrypto.transcript(macId.toByteArray(), challenge.deviceId, macNonce, challenge.phoneNonce)
        val proof = Message.AuthProof(HandshakeCrypto.macProof(key.toByteArray(), transcript))
        channel = SecureChannel.forMac(HandshakeCrypto.sessionKeys(key.toByteArray(), macNonce, challenge.phoneNonce))
        return MessageEncoder.encode(proof) + MessageEncoder.encode(sealed(message))
    }

    fun sealed(message: Message): Message.Sealed = requireNotNull(channel).seal(MessageEncoder.encode(message))

    fun sendSealed(message: Message) {
        sendPlain(sealed(message))
    }

    fun receivePlain(): Message = nextMessage()

    fun receiveSealed(): Message {
        val sealed = nextMessage() as Message.Sealed
        return requireNotNull(requireNotNull(channel).open(sealed))
    }

    fun isClosedByPhone(): Boolean =
        try {
            socket.getInputStream().read() < 0
        } catch (_: SocketTimeoutException) {
            false
        } catch (_: java.io.IOException) {
            true
        }

    private fun nextMessage(): Message {
        val buffer = ByteArray(64 * 1024)
        while (received.isEmpty()) {
            val count = socket.getInputStream().read(buffer)
            check(count >= 0) { "Phone closed the connection" }
            received.addAll(decoder.feed(buffer, 0, count))
        }
        return received.removeFirst()
    }

    override fun close() {
        socket.close()
    }

    private companion object {
        const val TIMEOUT_MILLIS = 3000
    }
}
