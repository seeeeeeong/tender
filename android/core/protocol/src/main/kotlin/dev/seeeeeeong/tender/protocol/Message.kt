package dev.seeeeeeong.tender.protocol

sealed interface Message {
    data class Hello(
        val protocolVersion: Int,
        val widthPixels: Int,
        val heightPixels: Int,
        val densityDpi: Int,
    ) : Message

    data class ScreenChanged(
        val widthPixels: Int,
        val heightPixels: Int,
        val densityDpi: Int,
    ) : Message

    data class FrameRendered(
        val presentationTimeMicros: Long,
    ) : Message

    data object KeyframeRequest : Message

    data class Pointer(
        val action: Int,
        val x: Int,
        val y: Int,
    ) : Message {
        companion object {
            const val ACTION_MOVE: Int = 0
            const val ACTION_PRIMARY_DOWN: Int = 1
            const val ACTION_PRIMARY_UP: Int = 2
            const val ACTION_SECONDARY_CLICK: Int = 3
        }
    }

    data class Scroll(
        val x: Int,
        val y: Int,
        val deltaX: Int,
        val deltaY: Int,
    ) : Message

    data class TextInput(
        val text: String,
    ) : Message

    data class KeyInput(
        val key: Int,
        val modifiers: Int,
    ) : Message {
        companion object {
            const val KEY_BACKSPACE: Int = 1
            const val KEY_ENTER: Int = 2
            const val KEY_TAB: Int = 3
            const val KEY_ESCAPE: Int = 4
            const val KEY_LEFT: Int = 5
            const val KEY_RIGHT: Int = 6
            const val KEY_UP: Int = 7
            const val KEY_DOWN: Int = 8
            const val KEY_FORWARD_DELETE: Int = 9

            const val MODIFIER_SHIFT: Int = 0x01
            const val MODIFIER_CONTROL: Int = 0x02
            const val MODIFIER_OPTION: Int = 0x04
            const val MODIFIER_COMMAND: Int = 0x08
        }
    }

    data class PointerDelta(
        val deltaX: Int,
        val deltaY: Int,
    ) : Message

    data class CursorButton(
        val action: Int,
    ) : Message {
        companion object {
            const val ACTION_PRIMARY_DOWN: Int = 1
            const val ACTION_PRIMARY_UP: Int = 2
            const val ACTION_SECONDARY_CLICK: Int = 3
        }
    }

    data class CursorScroll(
        val deltaX: Int,
        val deltaY: Int,
    ) : Message

    data class Navigate(
        val direction: Int,
    ) : Message {
        companion object {
            const val DIRECTION_BACK: Int = 1
            const val DIRECTION_FORWARD: Int = 2
        }
    }

    data class StreamStart(
        val widthPixels: Int,
        val heightPixels: Int,
    ) : Message

    class VideoFrame(
        val flags: Int,
        val presentationTimeMicros: Long,
        val data: ByteArray,
    ) : Message {
        val isKeyframe: Boolean get() = flags and KEYFRAME_FLAG != 0

        override fun equals(other: Any?): Boolean =
            other is VideoFrame &&
                flags == other.flags &&
                presentationTimeMicros == other.presentationTimeMicros &&
                data.contentEquals(other.data)

        override fun hashCode(): Int =
            31 * (31 * flags + presentationTimeMicros.hashCode()) + data.contentHashCode()

        override fun toString(): String =
            "VideoFrame(flags=$flags, presentationTimeMicros=$presentationTimeMicros, size=${data.size})"

        companion object {
            const val KEYFRAME_FLAG: Int = 0x01

            fun of(isKeyframe: Boolean, presentationTimeMicros: Long, data: ByteArray): VideoFrame =
                VideoFrame(if (isKeyframe) KEYFRAME_FLAG else 0, presentationTimeMicros, data)
        }
    }

    data class DeviceName(
        val name: String,
    ) : Message

    class Addresses(
        val port: Int,
        addresses: List<ByteArray>,
    ) : Message {
        val addresses: List<ByteArray> = addresses.map(ByteArray::copyOf)

        init {
            require(addresses.size <= MAX_COUNT) { "At most $MAX_COUNT addresses fit, got ${addresses.size}" }
            require(addresses.all { it.size == IPV4_SIZE || it.size == IPV6_SIZE }) { "Addresses must be 4 or 16 bytes" }
        }

        override fun equals(other: Any?): Boolean =
            other is Addresses &&
                port == other.port &&
                addresses.size == other.addresses.size &&
                addresses.zip(other.addresses).all { (mine, theirs) -> mine.contentEquals(theirs) }

        override fun hashCode(): Int = addresses.fold(port) { hash, address -> 31 * hash + address.contentHashCode() }

        override fun toString(): String = "Addresses(port=$port, count=${addresses.size})"

        companion object {
            const val MAX_COUNT: Int = 255
            const val IPV4_SIZE: Int = 4
            const val IPV6_SIZE: Int = 16
            const val FAMILY_IPV4: Int = 4
            const val FAMILY_IPV6: Int = 6
        }
    }

    class AuthHello(
        val protocolVersion: Int,
        macId: ByteArray,
        macNonce: ByteArray,
    ) : Message {
        val macId: ByteArray = macId.requireSize(Wire.ID_SIZE, "macId")
        val macNonce: ByteArray = macNonce.requireSize(Wire.NONCE_SIZE, "macNonce")

        override fun equals(other: Any?): Boolean =
            other is AuthHello &&
                protocolVersion == other.protocolVersion &&
                macId.contentEquals(other.macId) &&
                macNonce.contentEquals(other.macNonce)

        override fun hashCode(): Int =
            31 * (31 * protocolVersion + macId.contentHashCode()) + macNonce.contentHashCode()

        override fun toString(): String = "AuthHello(protocolVersion=$protocolVersion, macId=${macId.toHex()})"
    }

    class AuthChallenge(
        deviceId: ByteArray,
        phoneNonce: ByteArray,
        phoneProof: ByteArray,
    ) : Message {
        val deviceId: ByteArray = deviceId.requireSize(Wire.ID_SIZE, "deviceId")
        val phoneNonce: ByteArray = phoneNonce.requireSize(Wire.NONCE_SIZE, "phoneNonce")
        val phoneProof: ByteArray = phoneProof.requireSize(Wire.PROOF_SIZE, "phoneProof")

        override fun equals(other: Any?): Boolean =
            other is AuthChallenge &&
                deviceId.contentEquals(other.deviceId) &&
                phoneNonce.contentEquals(other.phoneNonce) &&
                phoneProof.contentEquals(other.phoneProof)

        override fun hashCode(): Int =
            31 * (31 * deviceId.contentHashCode() + phoneNonce.contentHashCode()) + phoneProof.contentHashCode()

        override fun toString(): String = "AuthChallenge(deviceId=${deviceId.toHex()})"
    }

    class AuthProof(
        macProof: ByteArray,
    ) : Message {
        val macProof: ByteArray = macProof.requireSize(Wire.PROOF_SIZE, "macProof")

        override fun equals(other: Any?): Boolean = other is AuthProof && macProof.contentEquals(other.macProof)

        override fun hashCode(): Int = macProof.contentHashCode()

        override fun toString(): String = "AuthProof"
    }

    data class AuthRejected(
        val reason: Int,
    ) : Message {
        companion object {
            const val REASON_UNKNOWN_MAC: Int = 1
            const val REASON_BAD_PROOF: Int = 2
            const val REASON_UNSUPPORTED_VERSION: Int = 3
        }
    }

    class Sealed(
        val counter: Long,
        box: ByteArray,
    ) : Message {
        val box: ByteArray = box.also {
            require(it.size >= Wire.TAG_SIZE) { "Sealed box must hold at least the ${Wire.TAG_SIZE} byte tag" }
        }

        override fun equals(other: Any?): Boolean =
            other is Sealed && counter == other.counter && box.contentEquals(other.box)

        override fun hashCode(): Int = 31 * counter.hashCode() + box.contentHashCode()

        override fun toString(): String = "Sealed(counter=$counter, size=${box.size})"
    }
}

private fun ByteArray.requireSize(size: Int, name: String): ByteArray {
    require(this.size == size) { "$name must be $size bytes, got ${this.size}" }
    return copyOf()
}

internal fun ByteArray.toHex(): String = joinToString("") { "%02x".format(it.toInt() and 0xFF) }
