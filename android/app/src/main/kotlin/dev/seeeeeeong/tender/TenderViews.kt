package dev.seeeeeeong.tender

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.util.TypedValue
import android.view.Gravity
import android.widget.TextView

class TenderViews(private val context: Context) {
    fun text(sizeSp: Float, colorRes: Int, typeface: Typeface = Typeface.DEFAULT) = TextView(context).apply {
        setTextColor(context.getColor(colorRes))
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        this.typeface = typeface
    }

    fun pillButton(label: String, heightPixels: Int, onClick: () -> Unit) =
        text(PILL_TEXT_SP, R.color.tender_text_primary, MEDIUM).apply {
            text = label
            gravity = Gravity.CENTER
            maxLines = 1
            setPadding(dp(PILL_PADDING_DP), 0, dp(PILL_PADDING_DP), 0)
            val outline = pill(heightPixels).apply {
                setColor(Color.TRANSPARENT)
                setStroke(dp(1), context.getColor(R.color.tender_outline))
            }
            background = ripple(outline, pill(heightPixels))
            isClickable = true
            isFocusable = true
            setOnClickListener { onClick() }
        }

    fun textButton(label: String, colorRes: Int, onClick: () -> Unit) = text(PILL_TEXT_SP, colorRes, MEDIUM).apply {
        text = label
        gravity = Gravity.CENTER
        minWidth = dp(TOUCH_TARGET_DP)
        minHeight = dp(TOUCH_TARGET_DP)
        setPadding(dp(TEXT_BUTTON_PADDING_DP), 0, dp(TEXT_BUTTON_PADDING_DP), 0)
        background = ripple(null, pill(dp(TOUCH_TARGET_DP)))
        isClickable = true
        isFocusable = true
        setOnClickListener { onClick() }
    }

    fun dp(value: Int): Int = dp(value.toFloat())

    fun dp(value: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value, context.resources.displayMetrics).toInt()

    private fun pill(heightPixels: Int) = GradientDrawable().apply { cornerRadius = heightPixels / 2f }

    private fun ripple(content: GradientDrawable?, mask: GradientDrawable) =
        RippleDrawable(ColorStateList.valueOf(context.getColor(R.color.tender_ripple)), content, mask.apply { setColor(Color.WHITE) })

    companion object {
        val MEDIUM: Typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        private const val PILL_TEXT_SP = 14f
        private const val PILL_PADDING_DP = 18
        private const val TEXT_BUTTON_PADDING_DP = 12
        const val TOUCH_TARGET_DP = 48
    }
}
