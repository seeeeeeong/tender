package dev.seeeeeeong.tender

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import dev.seeeeeeong.tender.domain.Pairing

class StatusPanel(
    private val context: Context,
    phoneName: String,
    private val onPair: () -> Unit,
    private val onForget: (Pairing) -> Unit,
) {
    private val accent = context.getColor(R.color.tender_accent)
    private val primaryText = context.getColor(R.color.tender_text_primary)
    private val secondaryText = context.getColor(R.color.tender_text_secondary)
    private val mutedText = context.getColor(R.color.tender_text_muted)

    private val stateDot = View(context)
    private val headline = text(HEADLINE_SIZE_SP, primaryText, MEDIUM)
    private val body = text(BODY_SIZE_SP, secondaryText)
    private val pairedSection = section(R.string.section_paired_macs)
    private val addressSection = section(R.string.section_addresses)
    private val usbSection = section(R.string.section_usb)
    private val pairButton = primaryButton()

    private val column = ColumnLayout(context, dp(MAX_COLUMN_WIDTH_DP)).apply {
        orientation = LinearLayout.VERTICAL
        addView(brandRow(), fullWidth())
        addView(headline, fullWidth().apply { topMargin = dp(BRAND_GAP_DP) })
        addView(body, fullWidth().apply { topMargin = dp(TEXT_GAP_DP) })
        addView(
            section(R.string.section_this_phone).also { it.add(value(phoneName)) }.view,
            fullWidth().apply { topMargin = dp(SECTION_GAP_DP) },
        )
        addView(pairedSection.view, fullWidth().apply { topMargin = dp(SECTION_GAP_DP) })
        addView(addressSection.view, fullWidth().apply { topMargin = dp(SECTION_GAP_DP) })
        addView(usbSection.view, fullWidth().apply { topMargin = dp(SECTION_GAP_DP) })
        addView(
            pairButton,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, dp(BUTTON_HEIGHT_DP)).apply {
                topMargin = dp(BUTTON_GAP_DP)
            },
        )
    }

    val view: View = ScrollView(context).apply {
        setBackgroundColor(context.getColor(R.color.tender_background))
        isFillViewport = true
        addView(
            FrameLayout(context).apply {
                val padding = dp(PADDING_DP)
                setPadding(padding, padding, padding, padding)
                addView(
                    column,
                    FrameLayout.LayoutParams(
                        FrameLayout.LayoutParams.MATCH_PARENT,
                        FrameLayout.LayoutParams.WRAP_CONTENT,
                        Gravity.CENTER,
                    ),
                )
            },
        )
    }

    fun render(content: StatusContent) {
        view.visibility = if (content == StatusContent.Hidden) View.GONE else View.VISIBLE
        when (content) {
            StatusContent.NotPaired -> renderNotPaired()
            is StatusContent.Waiting -> renderWaiting(content)
            StatusContent.Connected -> renderConnected()
            StatusContent.Hidden -> Unit
        }
    }

    private fun renderNotPaired() {
        show(R.string.status_not_paired_title, R.string.status_not_paired_body, R.color.tender_state_idle)
        pairedSection.hide()
        addressSection.hide()
        usbSection.hide()
        pairButton.text = context.getString(R.string.pair_with_mac)
        pairButton.visibility = View.VISIBLE
    }

    private fun renderWaiting(content: StatusContent.Waiting) {
        show(R.string.status_waiting_title, R.string.status_waiting_body, R.color.tender_accent)
        pairedSection.replace(content.pairings.map(::pairedRow))
        addressSection.replace(
            content.endpoints.map { endpoint -> value(endpoint, monospace = true) }
                .ifEmpty { listOf(value(context.getString(R.string.status_no_network), color = secondaryText)) },
        )
        usbSection.replace(listOf(value(context.getString(R.string.usb_forward_command, ViewerComposition.PORT), monospace = true)))
        pairButton.text = context.getString(R.string.pair_another_mac)
        pairButton.visibility = View.VISIBLE
    }

    private fun renderConnected() {
        show(R.string.status_connected_title, R.string.status_connected_body, R.color.tender_state_connected)
        pairedSection.hide()
        addressSection.hide()
        usbSection.hide()
        pairButton.visibility = View.GONE
    }

    private fun show(headlineRes: Int, bodyRes: Int, dotColorRes: Int) {
        headline.text = context.getString(headlineRes)
        body.text = context.getString(bodyRes)
        (stateDot.background as GradientDrawable).setColor(context.getColor(dotColorRes))
    }

    private fun brandRow() = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        stateDot.background = GradientDrawable().apply { shape = GradientDrawable.OVAL }
        addView(stateDot, LinearLayout.LayoutParams(dp(DOT_SIZE_DP), dp(DOT_SIZE_DP)))
        addView(
            label(context.getString(R.string.app_name)),
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
                marginStart = dp(DOT_GAP_DP)
            },
        )
    }

    private fun pairedRow(pairing: Pairing) = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        addView(value(pairing.macName), LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        addView(
            text(LABEL_SIZE_SP, accent, MEDIUM).apply {
                text = context.getString(R.string.forget)
                contentDescription = context.getString(R.string.forget_description, pairing.macName)
                gravity = Gravity.CENTER
                minWidth = dp(TOUCH_TARGET_DP)
                minHeight = dp(TOUCH_TARGET_DP)
                setPadding(dp(TEXT_GAP_DP), 0, dp(TEXT_GAP_DP), 0)
                background = selectableBackground()
                isClickable = true
                isFocusable = true
                setOnClickListener { onForget(pairing) }
            },
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT),
        )
    }

    private fun section(titleRes: Int) = Section(label(context.getString(titleRes)))

    private inner class Section(title: TextView) {
        private val rows = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }

        val view: View = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            addView(title, fullWidth())
            addView(rows, fullWidth().apply { topMargin = dp(LABEL_GAP_DP) })
        }

        fun add(row: View) {
            rows.addView(row, fullWidth())
        }

        fun replace(newRows: List<View>) {
            rows.removeAllViews()
            newRows.forEach(::add)
            view.visibility = if (newRows.isEmpty()) View.GONE else View.VISIBLE
        }

        fun hide() {
            view.visibility = View.GONE
        }
    }

    private fun label(value: String) = text(LABEL_SIZE_SP, mutedText, MEDIUM).apply {
        text = value.uppercase()
        letterSpacing = LABEL_LETTER_SPACING
    }

    private fun value(value: String, monospace: Boolean = false, color: Int = primaryText) =
        text(VALUE_SIZE_SP, color, if (monospace) Typeface.MONOSPACE else Typeface.DEFAULT).apply {
            text = value
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            minHeight = dp(ROW_MIN_HEIGHT_DP)
            gravity = Gravity.CENTER_VERTICAL
        }

    private fun primaryButton() = text(BUTTON_SIZE_SP, context.getColor(R.color.tender_on_accent), MEDIUM).apply {
        gravity = Gravity.CENTER
        setPadding(dp(BUTTON_PADDING_DP), 0, dp(BUTTON_PADDING_DP), 0)
        background = RippleDrawable(
            ColorStateList.valueOf(context.getColor(R.color.tender_ripple)),
            GradientDrawable().apply {
                cornerRadius = dp(BUTTON_HEIGHT_DP) / 2f
                setColor(accent)
            },
            null,
        )
        isClickable = true
        isFocusable = true
        setOnClickListener { onPair() }
    }

    private fun selectableBackground() = TypedValue().let { value ->
        context.theme.resolveAttribute(android.R.attr.selectableItemBackgroundBorderless, value, true)
        context.getDrawable(value.resourceId)
    }

    private fun text(sizeSp: Float, color: Int, typeface: Typeface = Typeface.DEFAULT) = TextView(context).apply {
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        this.typeface = typeface
        setLineSpacing(0f, LINE_SPACING)
    }

    private fun fullWidth() = LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.MATCH_PARENT,
        LinearLayout.LayoutParams.WRAP_CONTENT,
    )

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), context.resources.displayMetrics).toInt()

    private class ColumnLayout(context: Context, private val maxWidthPixels: Int) : LinearLayout(context) {
        override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
            val available = MeasureSpec.getSize(widthMeasureSpec)
            val width = if (available > 0) minOf(available, maxWidthPixels) else maxWidthPixels
            super.onMeasure(MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY), heightMeasureSpec)
        }
    }

    private companion object {
        val MEDIUM: Typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        const val HEADLINE_SIZE_SP = 30f
        const val BODY_SIZE_SP = 16f
        const val VALUE_SIZE_SP = 17f
        const val LABEL_SIZE_SP = 13f
        const val BUTTON_SIZE_SP = 16f
        const val LABEL_LETTER_SPACING = 0.08f
        const val LINE_SPACING = 1.25f
        const val MAX_COLUMN_WIDTH_DP = 440
        const val PADDING_DP = 32
        const val BRAND_GAP_DP = 20
        const val TEXT_GAP_DP = 8
        const val LABEL_GAP_DP = 4
        const val SECTION_GAP_DP = 28
        const val BUTTON_GAP_DP = 36
        const val BUTTON_HEIGHT_DP = 52
        const val BUTTON_PADDING_DP = 28
        const val ROW_MIN_HEIGHT_DP = 40
        const val TOUCH_TARGET_DP = 48
        const val DOT_SIZE_DP = 10
        const val DOT_GAP_DP = 10
    }
}
