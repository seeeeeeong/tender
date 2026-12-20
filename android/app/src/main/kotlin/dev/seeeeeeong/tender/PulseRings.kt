package dev.seeeeeeong.tender

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.drawable.Drawable
import android.view.View
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.cos

class PulseRings(context: Context) : View(context) {
    var icon: Drawable? = null
        set(value) {
            field = value
            invalidate()
        }

    var pulsing: Boolean = false
        set(value) {
            if (field == value) return
            field = value
            updatePulse()
        }

    var ringScale: Float = 1f
        set(value) {
            field = value
            requestLayout()
            invalidate()
        }

    private val accent = context.getColor(R.color.tender_accent)
    private val density = resources.displayMetrics.density
    private val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = RING_STROKE_DP * density
        color = accent
    }
    private var phase = 0f
    private var pulse: ValueAnimator? = null

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val size = (OUTER_RADIUS_DP * PULSE_REACH * 2f * ringScale * density).toInt()
        setMeasuredDimension(resolveSize(size, widthMeasureSpec), resolveSize(size, heightMeasureSpec))
    }

    override fun onDraw(canvas: Canvas) {
        val centerX = width / 2f
        val centerY = height / 2f
        val outer = OUTER_RADIUS_DP * ringScale * density
        val inner = INNER_RADIUS_DP * ringScale * density
        if (pulse != null) {
            drawRing(canvas, centerX, centerY, inner + (outer * PULSE_REACH - inner) * phase, PULSE_ALPHA * (1f - phase))
        }
        val breath = if (pulse != null) (1f - cos(phase * 2f * PI.toFloat())) / 2f else 0f
        drawRing(canvas, centerX, centerY, outer * (1f + BREATH_GROWTH * breath), OUTER_ALPHA * (1f - BREATH_FADE * breath))
        drawRing(canvas, centerX, centerY, inner, INNER_ALPHA)
        icon?.let { drawable ->
            val iconWidth = drawable.intrinsicWidth * ringScale * ICON_SCALE
            val iconHeight = drawable.intrinsicHeight * ringScale * ICON_SCALE
            drawable.setBounds(
                (centerX - iconWidth / 2f).toInt(),
                (centerY - iconHeight / 2f).toInt(),
                (centerX + iconWidth / 2f).toInt(),
                (centerY + iconHeight / 2f).toInt(),
            )
            drawable.draw(canvas)
        }
    }

    override fun onVisibilityAggregated(isVisible: Boolean) {
        super.onVisibilityAggregated(isVisible)
        updatePulse()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        updatePulse()
    }

    override fun onDetachedFromWindow() {
        stopPulse()
        super.onDetachedFromWindow()
    }

    private fun drawRing(canvas: Canvas, centerX: Float, centerY: Float, radius: Float, alpha: Float) {
        ringPaint.color = Color.argb((alpha * 255).toInt().coerceIn(0, 255), Color.red(accent), Color.green(accent), Color.blue(accent))
        canvas.drawCircle(centerX, centerY, radius, ringPaint)
    }

    private fun updatePulse() {
        val shouldPulse = pulsing && isAttachedToWindow && isShown && ValueAnimator.areAnimatorsEnabled()
        if (shouldPulse && pulse == null) startPulse() else if (!shouldPulse) stopPulse()
    }

    private fun startPulse() {
        pulse = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = PULSE_MILLIS
            repeatCount = ValueAnimator.INFINITE
            interpolator = LinearInterpolator()
            addUpdateListener { animator ->
                phase = animator.animatedValue as Float
                invalidate()
            }
            start()
        }
    }

    private fun stopPulse() {
        pulse?.let { animator ->
            pulse = null
            animator.cancel()
            phase = 0f
            invalidate()
        }
    }

    private companion object {
        const val OUTER_RADIUS_DP = 56f
        const val INNER_RADIUS_DP = 38f
        const val RING_STROKE_DP = 2f
        const val OUTER_ALPHA = 0.25f
        const val INNER_ALPHA = 0.55f
        const val PULSE_ALPHA = 0.35f
        const val PULSE_REACH = 1.35f
        const val BREATH_GROWTH = 0.06f
        const val BREATH_FADE = 0.5f
        const val ICON_SCALE = 1.2f
        const val PULSE_MILLIS = 2_800L
    }
}
