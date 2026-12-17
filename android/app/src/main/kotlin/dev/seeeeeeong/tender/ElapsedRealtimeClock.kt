package dev.seeeeeeong.tender

import android.os.SystemClock
import dev.seeeeeeong.tender.domain.ClockPort
import dev.seeeeeeong.tender.domain.ScheduledTask
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class ElapsedRealtimeClock : ClockPort {
    private val scheduler = Executors.newSingleThreadScheduledExecutor { task -> Thread(task, "tender-clock") }

    override fun nowMillis(): Long = SystemClock.elapsedRealtime()

    override fun schedule(delayMillis: Long, action: () -> Unit): ScheduledTask {
        val future = scheduler.schedule(action, delayMillis, TimeUnit.MILLISECONDS)
        return ScheduledTask { future.cancel(false) }
    }

    fun shutdown() {
        scheduler.shutdownNow()
    }
}
