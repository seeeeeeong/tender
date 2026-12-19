package dev.seeeeeeong.tender.adapters.network

internal inline fun quietly(block: () -> Unit) {
    try {
        block()
    } catch (_: Exception) {
    }
}
