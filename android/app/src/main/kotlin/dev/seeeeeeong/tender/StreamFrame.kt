package dev.seeeeeeong.tender

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Color
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.view.animation.DecelerateInterpolator
import dev.seeeeeeong.tender.domain.PixelBounds
import dev.seeeeeeong.tender.domain.StreamFormat
import dev.seeeeeeong.tender.domain.StreamViewport
import dev.seeeeeeong.tender.domain.StreamZoom

class StreamFrame(
    context: Context,
    private val surfaceView: SurfaceView,
    private val onAreaChanged: (widthPixels: Int, heightPixels: Int) -> Unit,
) : ViewGroup(context) {
    var format: StreamFormat? = null
        set(value) {
            if (field == value) return
            field = value
            stopZoomReset()
            displayedZoom = StreamZoom.NONE
            requestLayout()
        }

    val viewport: StreamViewport?
        get() {
            val current = format ?: return null
            if (width <= 0 || height <= 0) return null
            return StreamViewport.fitting(width, height, current)
        }

    private var displayedZoom: StreamZoom = StreamZoom.NONE
    private var zoomReset: ValueAnimator? = null

    init {
        setBackgroundColor(Color.BLACK)
        addView(surfaceView)
    }

    fun showZoom(zoom: StreamZoom) {
        stopZoomReset()
        if (zoom == StreamZoom.NONE && displayedZoom.isZoomed) animateReset(displayedZoom) else display(zoom)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = View.getDefaultSize(suggestedMinimumWidth, widthMeasureSpec)
        val height = View.getDefaultSize(suggestedMinimumHeight, heightMeasureSpec)
        setMeasuredDimension(width, height)
        val bounds = surfaceBounds(width, height)
        surfaceView.measure(exactly(bounds.width), exactly(bounds.height))
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        placeSurface(right - left, bottom - top)
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        super.onSizeChanged(width, height, oldWidth, oldHeight)
        stopZoomReset()
        displayedZoom = StreamZoom.NONE
        onAreaChanged(width, height)
    }

    override fun onDetachedFromWindow() {
        stopZoomReset()
        super.onDetachedFromWindow()
    }

    private fun display(zoom: StreamZoom) {
        if (zoom == displayedZoom) return
        displayedZoom = zoom
        if (width > 0 && height > 0) placeSurface(width, height)
    }

    private fun animateReset(from: StreamZoom) {
        zoomReset = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = ZOOM_RESET_MILLIS
            interpolator = DecelerateInterpolator()
            addUpdateListener { animator -> display(from.towards(StreamZoom.NONE, animator.animatedFraction)) }
            start()
        }
    }

    private fun stopZoomReset() {
        zoomReset?.let { animator ->
            zoomReset = null
            animator.cancel()
        }
    }

    private fun placeSurface(width: Int, height: Int) {
        val bounds = surfaceBounds(width, height)
        if (surfaceView.measuredWidth != bounds.width || surfaceView.measuredHeight != bounds.height) {
            surfaceView.measure(exactly(bounds.width), exactly(bounds.height))
        }
        surfaceView.layout(bounds.left, bounds.top, bounds.right, bounds.bottom)
    }

    private fun surfaceBounds(width: Int, height: Int): PixelBounds {
        val current = format
        if (current == null || width <= 0 || height <= 0) return PixelBounds(0, 0, width, height)
        return StreamViewport.fitting(width, height, current).zoomed(displayedZoom).content.pixelBounds()
    }

    private fun exactly(size: Int): Int = MeasureSpec.makeMeasureSpec(maxOf(size, 0), MeasureSpec.EXACTLY)

    private companion object {
        const val ZOOM_RESET_MILLIS = 160L
    }
}
