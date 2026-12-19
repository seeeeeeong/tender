package dev.seeeeeeong.tender

import android.content.Context
import android.graphics.Color
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import dev.seeeeeeong.tender.domain.PixelBounds
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.domain.StreamViewport

class StreamFrame(
    context: Context,
    private val surfaceView: SurfaceView,
    private val onAreaChanged: (widthPixels: Int, heightPixels: Int) -> Unit,
) : ViewGroup(context) {
    var format: StreamFormat? = null
        set(value) {
            if (field == value) return
            field = value
            requestLayout()
        }

    val viewport: StreamViewport?
        get() {
            val current = format ?: return null
            if (width <= 0 || height <= 0) return null
            return StreamViewport.fitting(width, height, current)
        }

    init {
        setBackgroundColor(Color.BLACK)
        addView(surfaceView)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = View.getDefaultSize(suggestedMinimumWidth, widthMeasureSpec)
        val height = View.getDefaultSize(suggestedMinimumHeight, heightMeasureSpec)
        setMeasuredDimension(width, height)
        val bounds = contentBounds(width, height)
        surfaceView.measure(exactly(bounds.width), exactly(bounds.height))
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        val bounds = contentBounds(right - left, bottom - top)
        surfaceView.layout(bounds.left, bounds.top, bounds.right, bounds.bottom)
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        super.onSizeChanged(width, height, oldWidth, oldHeight)
        onAreaChanged(width, height)
    }

    private fun contentBounds(width: Int, height: Int): PixelBounds {
        val current = format
        if (current == null || width <= 0 || height <= 0) return PixelBounds(0, 0, width, height)
        return StreamViewport.fitting(width, height, current).content.pixelBounds()
    }

    private fun exactly(size: Int): Int = MeasureSpec.makeMeasureSpec(maxOf(size, 0), MeasureSpec.EXACTLY)
}
