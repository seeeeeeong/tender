package dev.seeeeeeong.tender

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.animation.DecelerateInterpolator
import kotlin.math.hypot

class CornerButton(context: Context, private val listener: Listener) : View(context) {
    interface Listener {
        fun onTap()
        fun onDragStart()
        fun onDrag(deltaX: Float, deltaY: Float)
        fun onDragEnd()
    }

    private val density = resources.displayMetrics.density
    private val touchSlop = ViewConfiguration.get(context).scaledTouchSlop
    private val longPressMillis = ViewConfiguration.getLongPressTimeout().toLong()
    private val closeIcon = context.getDrawable(R.drawable.ic_control_close)
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = density
    }
    private val centerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = context.getColor(R.color.glass_dot_center) }
    private val dotFill = context.getColor(R.color.glass_dot_fill)
    private val dotBorder = context.getColor(R.color.glass_dot_border)
    private val closeFill = context.getColor(R.color.glass_close_fill)
    private val shadow = context.getColor(R.color.glass_shadow)
    private var openness = 0f
    private var openAnimation: ValueAnimator? = null
    private var downX = 0f
    private var downY = 0f
    private var lastX = 0f
    private var lastY = 0f
    private var tracking = false
    private var dragging = false
    private val startDrag = Runnable {
        dragging = true
        performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
        listener.onDragStart()
    }

    init {
        isClickable = true
        isFocusable = true
        contentDescription = context.getString(R.string.controls_open)
        setOnClickListener { listener.onTap() }
    }

    fun showOpen(open: Boolean) {
        contentDescription = context.getString(if (open) R.string.controls_close else R.string.controls_open)
        val target = if (open) 1f else 0f
        openAnimation?.cancel()
        openAnimation = ValueAnimator.ofFloat(openness, target).apply {
            duration = OPEN_MILLIS
            interpolator = DecelerateInterpolator()
            addUpdateListener { animator ->
                openness = animator.animatedValue as Float
                invalidate()
            }
            start()
        }
    }

    override fun onDraw(canvas: Canvas) {
        val centerX = width / 2f
        val centerY = height / 2f
        val radius = (DOT_RADIUS_DP + (CLOSE_RADIUS_DP - DOT_RADIUS_DP) * openness) * density
        fillPaint.color = blend(dotFill, closeFill, openness)
        fillPaint.setShadowLayer(SHADOW_RADIUS_DP * density * openness, 0f, SHADOW_OFFSET_DP * density * openness, shadow)
        canvas.drawCircle(centerX, centerY, radius, fillPaint)
        borderPaint.color = dotBorder
        borderPaint.alpha = (Color.alpha(dotBorder) * (1f - openness)).toInt()
        canvas.drawCircle(centerX, centerY, radius, borderPaint)
        centerPaint.alpha = (CENTER_ALPHA * (1f - openness)).toInt()
        canvas.drawCircle(centerX, centerY, CENTER_RADIUS_DP * density, centerPaint)
        closeIcon?.let { icon ->
            val half = icon.intrinsicWidth / 2
            icon.setBounds((centerX - half).toInt(), (centerY - half).toInt(), (centerX + half).toInt(), (centerY + half).toInt())
            icon.alpha = (OPAQUE * openness).toInt()
            icon.draw(canvas)
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downX = event.rawX
                downY = event.rawY
                lastX = downX
                lastY = downY
                tracking = true
                dragging = false
                isPressed = true
                postDelayed(startDrag, longPressMillis)
            }
            MotionEvent.ACTION_MOVE -> if (tracking) move(event.rawX, event.rawY)
            MotionEvent.ACTION_UP -> if (tracking) finish(tap = !dragging)
            MotionEvent.ACTION_CANCEL -> if (tracking) finish(tap = false)
        }
        return true
    }

    override fun onDetachedFromWindow() {
        removeCallbacks(startDrag)
        openAnimation?.cancel()
        super.onDetachedFromWindow()
    }

    private fun move(x: Float, y: Float) {
        if (dragging) {
            listener.onDrag(x - lastX, y - lastY)
        } else if (hypot(x - downX, y - downY) > touchSlop) {
            removeCallbacks(startDrag)
            isPressed = false
        }
        lastX = x
        lastY = y
    }

    private fun finish(tap: Boolean) {
        removeCallbacks(startDrag)
        val wasPressed = isPressed
        isPressed = false
        tracking = false
        if (dragging) {
            dragging = false
            listener.onDragEnd()
        } else if (tap && wasPressed) {
            performClick()
        }
    }

    private fun blend(from: Int, to: Int, fraction: Float): Int = Color.argb(
        mix(Color.alpha(from), Color.alpha(to), fraction),
        mix(Color.red(from), Color.red(to), fraction),
        mix(Color.green(from), Color.green(to), fraction),
        mix(Color.blue(from), Color.blue(to), fraction),
    )

    private fun mix(from: Int, to: Int, fraction: Float): Int = (from + (to - from) * fraction).toInt()

    private companion object {
        const val DOT_RADIUS_DP = 11f
        const val CLOSE_RADIUS_DP = 23f
        const val CENTER_RADIUS_DP = 3f
        const val CENTER_ALPHA = 179
        const val OPAQUE = 255
        const val SHADOW_RADIUS_DP = 9f
        const val SHADOW_OFFSET_DP = 3f
        const val OPEN_MILLIS = 180L
    }
}
