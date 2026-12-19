package dev.seeeeeeong.tender.protocol

import java.security.SecureRandom

fun interface HandshakeKeys {
    fun keyFor(macId: ByteArray): ByteArray?
}

sealed interface HandshakeStep {
    class Challenge(val reply: Message.AuthChallenge) : HandshakeStep
    class Rejected(val reply: Message.AuthRejected) : HandshakeStep
    class Established(val macId: ByteArray, val channel: SecureChannel) : HandshakeStep
}

class PhoneHandshake(
    deviceId: ByteArray,
    private val keys: HandshakeKeys,
    private val nonces: () -> ByteArray = ::secureNonce,
) {
    private val deviceId = deviceId.copyOf().also { require(it.size == Wire.ID_SIZE) { "deviceId must be ${Wire.ID_SIZE} bytes" } }
    private var state: State = State.AwaitingHello

    fun receive(message: Message): HandshakeStep {
        val current = state
        return when {
            current is State.AwaitingHello && message is Message.AuthHello -> answer(message)
            current is State.AwaitingProof && message is Message.AuthProof -> verify(current, message)
            else -> {
                state = State.Finished
                throw ProtocolException("Unexpected ${message.javaClass.simpleName} during the handshake")
            }
        }
    }

    private fun answer(hello: Message.AuthHello): HandshakeStep {
        if (hello.protocolVersion != Wire.PROTOCOL_VERSION) {
            return reject(Message.AuthRejected.REASON_UNSUPPORTED_VERSION)
        }
        val key = keys.keyFor(hello.macId) ?: return reject(Message.AuthRejected.REASON_UNKNOWN_MAC)
        val phoneNonce = nonces().also { require(it.size == Wire.NONCE_SIZE) { "Nonce must be ${Wire.NONCE_SIZE} bytes" } }
        val transcript = HandshakeCrypto.transcript(hello.macId, deviceId, hello.macNonce, phoneNonce)
        state = State.AwaitingProof(hello.macId, key, hello.macNonce, phoneNonce, transcript)
        return HandshakeStep.Challenge(
            Message.AuthChallenge(deviceId, phoneNonce, HandshakeCrypto.phoneProof(key, transcript)),
        )
    }

    private fun verify(pending: State.AwaitingProof, proof: Message.AuthProof): HandshakeStep {
        val expected = HandshakeCrypto.macProof(pending.key, pending.transcript)
        if (!HandshakeCrypto.proofsMatch(expected, proof.macProof)) {
            return reject(Message.AuthRejected.REASON_BAD_PROOF)
        }
        state = State.Finished
        val sessionKeys = HandshakeCrypto.sessionKeys(pending.key, pending.macNonce, pending.phoneNonce)
        return HandshakeStep.Established(pending.macId, SecureChannel.forPhone(sessionKeys))
    }

    private fun reject(reason: Int): HandshakeStep {
        state = State.Finished
        return HandshakeStep.Rejected(Message.AuthRejected(reason))
    }

    private sealed interface State {
        data object AwaitingHello : State

        class AwaitingProof(
            val macId: ByteArray,
            val key: ByteArray,
            val macNonce: ByteArray,
            val phoneNonce: ByteArray,
            val transcript: ByteArray,
        ) : State

        data object Finished : State
    }
}

private val secureRandom = SecureRandom()

private fun secureNonce(): ByteArray = ByteArray(Wire.NONCE_SIZE).also(secureRandom::nextBytes)
