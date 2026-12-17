package dev.seeeeeeong.tender.domain

interface ClockPort {
    fun nowMillis(): Long
    fun schedule(delayMillis: Long, action: () -> Unit): ScheduledTask
}

fun interface ScheduledTask {
    fun cancel()
}
