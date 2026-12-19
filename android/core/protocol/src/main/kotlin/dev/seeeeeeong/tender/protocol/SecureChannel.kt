package dev.seeeeeeong.tender.protocol

class SecureChannel private constructor(
    private val sender: SealCipher,
    private val receiver: SealCipher,
) {
    private var sendCounter = 0L
    private var receiveCounter = 0L

    fun seal(inner: ByteArray): Message.Sealed {
        val sealed = Message.Sealed(sendCounter, sender.seal(sendCounter, inner))
        sendCounter++
        return sealed
    }

    fun open(sealed: Message.Sealed): Message? {
        if (sealed.counter != receiveCounter) {
            throw ProtocolException("Sealed counter ${sealed.counter} arrived, expected $receiveCounter")
        }
        val inner = MessageDecoder.decodeExactly(receiver.open(sealed.counter, sealed.box))
        receiveCounter++
        if (inner != null && inner.isHandshakeOrSealed()) {
            throw ProtocolException("${inner.javaClass.simpleName} is not allowed inside SEALED")
        }
        return inner
    }

    private fun Message.isHandshakeOrSealed(): Boolean =
        this is Message.Sealed ||
            this is Message.AuthHello ||
            this is Message.AuthChallenge ||
            this is Message.AuthProof ||
            this is Message.AuthRejected

    companion object {
        fun forPhone(keys: SessionKeys): SecureChannel = SecureChannel(
            sender = SealCipher(keys.phoneToMac, SealDirection.PHONE_TO_MAC),
            receiver = SealCipher(keys.macToPhone, SealDirection.MAC_TO_PHONE),
        )

        fun forMac(keys: SessionKeys): SecureChannel = SecureChannel(
            sender = SealCipher(keys.macToPhone, SealDirection.MAC_TO_PHONE),
            receiver = SealCipher(keys.phoneToMac, SealDirection.PHONE_TO_MAC),
        )
    }
}
