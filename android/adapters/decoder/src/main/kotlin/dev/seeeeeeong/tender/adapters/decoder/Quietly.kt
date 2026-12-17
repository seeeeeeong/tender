package dev.seeeeeeong.tender.adapters.decoder

internal inline fun quietly(block: () -> Unit) {
    try {
        block()
    } catch (_: Exception) {
    }
}
