package dev.seeeeeeong.tender.adapters.posture

import android.app.Activity
import android.view.View
import androidx.window.layout.FoldingFeature
import androidx.window.layout.WindowInfoTracker
import androidx.window.layout.WindowLayoutInfo
import dev.seeeeeeong.tender.domain.PixelBounds
import dev.seeeeeeong.tender.domain.Posture
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class WindowPostureWatcher(
    private val activity: Activity,
    private val reference: View,
    private val onChanged: (Posture) -> Unit,
) {
    private val tracker = WindowInfoTracker.getOrCreate(activity)
    private var scope: CoroutineScope? = null

    fun start() {
        if (scope != null) return
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate).also { started ->
            started.launch {
                tracker.windowLayoutInfo(activity).collect { info -> onChanged(postureOf(info)) }
            }
        }
    }

    fun stop() {
        scope?.cancel()
        scope = null
    }

    private fun postureOf(info: WindowLayoutInfo): Posture {
        val hinge = info.displayFeatures
            .filterIsInstance<FoldingFeature>()
            .firstOrNull { it.state == FoldingFeature.State.HALF_OPENED && it.orientation == FoldingFeature.Orientation.HORIZONTAL }
            ?: return Posture.Flat
        val origin = IntArray(2).also(reference::getLocationInWindow)
        val bounds = hinge.bounds
        return Posture.Tabletop(
            PixelBounds(
                left = bounds.left - origin[0],
                top = bounds.top - origin[1],
                right = bounds.right - origin[0],
                bottom = bounds.bottom - origin[1],
            ),
        )
    }
}
