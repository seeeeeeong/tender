package dev.seeeeeeong.tender

import android.content.Context
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.util.TypedValue
import android.view.Gravity
import android.widget.FrameLayout
import android.widget.TextView

class TrackpadPane(context: Context) : FrameLayout(context) {
    private val hint = TextView(context).apply {
        text = context.getString(R.string.trackpad_hint)
        setTextColor(context.getColor(R.color.tender_text_muted))
        setTextSize(TypedValue.COMPLEX_UNIT_SP, HINT_SIZE_SP)
        letterSpacing = HINT_LETTER_SPACING
        alpha = 0f
    }

    init {
        background = InsetDrawable(
            GradientDrawable().apply {
                cornerRadius = dp(CORNER_RADIUS_DP).toFloat()
                setColor(context.getColor(R.color.tender_trackpad_surface))
                setStroke(dp(1), context.getColor(R.color.tender_trackpad_edge))
            },
            dp(INSET_DP),
        )
        addView(hint, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, Gravity.CENTER))
    }

    fun showHint() {
        hint.animate().cancel()
        hint.alpha = 1f
        hint.animate().alpha(0f).setStartDelay(HINT_VISIBLE_MILLIS).setDuration(HINT_FADE_MILLIS).start()
    }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), resources.displayMetrics).toInt()

    private companion object {
        const val HINT_SIZE_SP = 15f
        const val HINT_LETTER_SPACING = 0.04f
        const val HINT_VISIBLE_MILLIS = 1500L
        const val HINT_FADE_MILLIS = 600L
        const val CORNER_RADIUS_DP = 20
        const val INSET_DP = 12
    }
}
