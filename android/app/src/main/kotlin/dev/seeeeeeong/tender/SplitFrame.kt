package dev.seeeeeeong.tender

import android.content.Context
import android.view.View
import android.view.ViewGroup
import dev.seeeeeeong.tender.application.ViewerLayout
import dev.seeeeeeong.tender.domain.PixelBounds

class SplitFrame(
    context: Context,
    private val stream: View,
    private val trackpad: View,
    private val layoutFor: (widthPixels: Int, heightPixels: Int) -> ViewerLayout,
    private val onTrackpadChanged: (shown: Boolean) -> Unit,
) : ViewGroup(context) {
    private var trackpadShown = false

    init {
        addView(stream)
        addView(trackpad)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = View.getDefaultSize(suggestedMinimumWidth, widthMeasureSpec)
        val height = View.getDefaultSize(suggestedMinimumHeight, heightMeasureSpec)
        setMeasuredDimension(width, height)
        val layout = layoutFor(width, height)
        measure(stream, layout.stream)
        measure(trackpad, layout.trackpad ?: EMPTY)
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        val layout = layoutFor(right - left, bottom - top)
        place(stream, layout.stream)
        place(trackpad, layout.trackpad ?: EMPTY)
        if (layout.hasTrackpad != trackpadShown) {
            trackpadShown = layout.hasTrackpad
            post { onTrackpadChanged(trackpadShown) }
        }
    }

    private fun measure(child: View, bounds: PixelBounds) {
        child.measure(exactly(bounds.width), exactly(bounds.height))
    }

    private fun place(child: View, bounds: PixelBounds) {
        child.layout(bounds.left, bounds.top, bounds.right, bounds.bottom)
    }

    private fun exactly(size: Int): Int = MeasureSpec.makeMeasureSpec(maxOf(size, 0), MeasureSpec.EXACTLY)

    private companion object {
        val EMPTY = PixelBounds(0, 0, 0, 0)
    }
}
