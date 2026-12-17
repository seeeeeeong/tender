package dev.seeeeeeong.tender.adapters.transport

import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

internal class OutboundQueue(private val droppableCapacity: Int) {
    enum class Priority { ESSENTIAL, DROPPABLE }

    private val lock = ReentrantLock()
    private val available = lock.newCondition()
    private val messages = ArrayDeque<ByteArray>()
    private var closed = false

    fun offer(bytes: ByteArray, priority: Priority): Boolean = lock.withLock {
        if (closed) return false
        if (priority == Priority.DROPPABLE && messages.size >= droppableCapacity) return false
        messages.addLast(bytes)
        available.signal()
        true
    }

    fun takeBatch(timeoutMillis: Long = Long.MAX_VALUE): List<ByteArray>? = lock.withLock {
        var remainingNanos = TimeUnit.MILLISECONDS.toNanos(timeoutMillis)
        while (messages.isEmpty() && !closed) {
            if (remainingNanos <= 0) return emptyList()
            remainingNanos = available.awaitNanos(remainingNanos)
        }
        if (messages.isEmpty()) return null
        val batch = messages.toList()
        messages.clear()
        batch
    }

    fun close() {
        lock.withLock {
            closed = true
            available.signalAll()
        }
    }
}
