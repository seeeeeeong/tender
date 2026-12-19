package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.MacId
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.PairingKey
import java.io.ByteArrayOutputStream
import java.util.Base64

object PairingUri {
    private const val PREFIX = "tender://pair?"
    private const val SUPPORTED_VERSION = "2"
    private val base64Url = Regex("^[A-Za-z0-9_-]+$")

    fun parse(text: String): Pairing? {
        val trimmed = text.trim()
        if (!trimmed.startsWith(PREFIX, ignoreCase = true)) return null
        val parameters = parameters(trimmed.substring(PREFIX.length).substringBefore('#')) ?: return null
        if (parameters["v"] != SUPPORTED_VERSION) return null
        val macId = parameters["mac"]?.let(MacId::fromHex) ?: return null
        val key = parameters["key"]?.let(::decodeKey) ?: return null
        val name = parameters["name"]?.trim()?.takeIf(String::isNotEmpty) ?: return null
        return Pairing(macId, key, name)
    }

    private fun parameters(query: String): Map<String, String>? {
        val result = mutableMapOf<String, String>()
        for (part in query.split('&')) {
            if (part.isEmpty()) continue
            val name = percentDecode(part.substringBefore('=')) ?: return null
            val value = percentDecode(part.substringAfter('=', "")) ?: return null
            if (result.containsKey(name)) return null
            result[name] = value
        }
        return result
    }

    private fun decodeKey(text: String): PairingKey? {
        if (!base64Url.matches(text)) return null
        val bytes = runCatching { Base64.getUrlDecoder().decode(text) }.getOrNull() ?: return null
        return if (bytes.size == PairingKey.SIZE) PairingKey(bytes) else null
    }

    private fun percentDecode(encoded: String): String? {
        val bytes = ByteArrayOutputStream()
        var index = 0
        while (index < encoded.length) {
            if (encoded[index] == '%') {
                if (index + 2 >= encoded.length) return null
                val high = Character.digit(encoded[index + 1], 16)
                val low = Character.digit(encoded[index + 2], 16)
                if (high < 0 || low < 0) return null
                bytes.write((high shl 4) or low)
                index += 3
            } else {
                val next = encoded.indexOf('%', index).takeIf { it >= 0 } ?: encoded.length
                bytes.write(encoded.substring(index, next).encodeToByteArray())
                index = next
            }
        }
        val decoded = bytes.toByteArray()
        val decodedText = decoded.decodeToString()
        return if (decodedText.encodeToByteArray().contentEquals(decoded)) decodedText else null
    }
}
