package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.ScheduledTask

internal class KeyframeRequestThrottle(
    private val clock: ClockPort,
    private val lock: Any,
    private val intervalMillis: Long,
    private val send: () -> Unit,
) {
    private var lastSentAtMillis: Long? = null
    private var deferredToken: Any? = null
    private var deferredTask: ScheduledTask? = null

    fun request() {
        if (deferredToken != null) return
        val now = clock.nowMillis()
        val waitMillis = lastSentAtMillis?.let { it + intervalMillis - now } ?: 0
        if (waitMillis <= 0) {
            sendAt(now)
            return
        }
        val token = Any()
        deferredToken = token
        deferredTask = clock.schedule(waitMillis) { sendDeferred(token) }
    }

    fun reset() {
        deferredTask?.cancel()
        deferredTask = null
        deferredToken = null
        lastSentAtMillis = null
    }

    private fun sendDeferred(token: Any) {
        synchronized(lock) {
            if (deferredToken !== token) return
            deferredToken = null
            deferredTask = null
            sendAt(clock.nowMillis())
        }
    }

    private fun sendAt(nowMillis: Long) {
        lastSentAtMillis = nowMillis
        send()
    }
}
