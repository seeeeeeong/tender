package dev.seeeeeeong.tender.adapters.transport

internal inline fun quietly(block: () -> Unit) {
    try {
        block()
    } catch (_: Exception) {
    }
}
