package dev.seeeeeeong.tender.adapters.transport

import dev.seeeeeeong.tender.adapters.transport.OutboundQueue.Priority
import kotlin.concurrent.thread
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class OutboundQueueTest {
    private fun message(id: Int) = byteArrayOf(id.toByte())

    private fun OutboundQueue.drainIds(): List<Int> = takeBatch(0).orEmpty().map { it.single().toInt() }

    @Test
    fun deliversMessagesInOrder() {
        val queue = OutboundQueue(droppableCapacity = 8)
        queue.offer(message(1), Priority.ESSENTIAL)
        queue.offer(message(2), Priority.DROPPABLE)
        queue.offer(message(3), Priority.ESSENTIAL)
        assertEquals(listOf(1, 2, 3), queue.drainIds())
    }

    @Test
    fun dropsDroppableMessagesWhenFull() {
        val queue = OutboundQueue(droppableCapacity = 2)
        assertTrue(queue.offer(message(1), Priority.DROPPABLE))
        assertTrue(queue.offer(message(2), Priority.DROPPABLE))
        assertFalse(queue.offer(message(3), Priority.DROPPABLE))
        assertEquals(listOf(1, 2), queue.drainIds())
    }

    @Test
    fun neverDropsEssentialMessages() {
        val queue = OutboundQueue(droppableCapacity = 1)
        queue.offer(message(1), Priority.DROPPABLE)
        assertFalse(queue.offer(message(2), Priority.DROPPABLE))
        assertTrue(queue.offer(message(3), Priority.ESSENTIAL))
        assertTrue(queue.offer(message(4), Priority.ESSENTIAL))
        assertEquals(listOf(1, 3, 4), queue.drainIds())
    }

    @Test
    fun acceptsDroppableAgainAfterDrain() {
        val queue = OutboundQueue(droppableCapacity = 1)
        queue.offer(message(1), Priority.DROPPABLE)
        queue.drainIds()
        assertTrue(queue.offer(message(2), Priority.DROPPABLE))
    }

    @Test
    fun returnsEmptyBatchOnTimeout() {
        assertEquals(emptyList(), OutboundQueue(droppableCapacity = 1).takeBatch(10))
    }

    @Test
    fun closeWakesBlockedTakerAndRejectsOffers() {
        val queue = OutboundQueue(droppableCapacity = 1)
        var result: List<ByteArray>? = emptyList()
        val taker = thread { result = queue.takeBatch() }
        Thread.sleep(50)
        queue.close()
        taker.join(1000)
        assertFalse(taker.isAlive)
        assertNull(result)
        assertFalse(queue.offer(message(1), Priority.ESSENTIAL))
    }

    @Test
    fun blockedTakerReceivesOfferedMessage() {
        val queue = OutboundQueue(droppableCapacity = 1)
        var result: List<ByteArray>? = null
        val taker = thread { result = queue.takeBatch() }
        Thread.sleep(50)
        queue.offer(message(7), Priority.ESSENTIAL)
        taker.join(1000)
        assertEquals(listOf(7), result?.map { it.single().toInt() })
    }
}
