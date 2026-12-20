package dev.seeeeeeong.tender

import android.content.Context
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import kotlin.math.hypot

class StatusPanel(
    private val context: Context,
    phoneName: String,
    private val onPair: () -> Unit,
    private val onDetails: () -> Unit,
) {
    private val views = TenderViews(context)
    private val glow = GradientDrawable().apply {
        gradientType = GradientDrawable.RADIAL_GRADIENT
        colors = intArrayOf(context.getColor(R.color.tender_glow), context.getColor(R.color.tender_background))
        setGradientCenter(GLOW_CENTER_X, GLOW_CENTER_Y)
    }
    private val rings = PulseRings(context)
    private val title = views.text(TITLE_SIZE_SP, R.color.tender_text_primary, TenderViews.MEDIUM).apply {
        gravity = Gravity.CENTER
    }
    private val line = views.text(LINE_SIZE_SP, R.color.tender_text_secondary).apply {
        gravity = Gravity.CENTER
        setLineSpacing(0f, LINE_SPACING)
        maxWidth = views.dp(LINE_MAX_WIDTH_DP)
    }
    private val buttons = LinearLayout(context).apply { gravity = Gravity.CENTER }
    private val phone = views.text(PHONE_SIZE_SP, R.color.tender_text_muted).apply {
        text = phoneName
        gravity = Gravity.CENTER
        maxLines = 1
        ellipsize = TextUtils.TruncateAt.END
    }
    private var layout = StatusLayout(compact = false, stackedButtons = false)
    private var buttonLabels: List<Pair<Int, () -> Unit>> = emptyList()

    private val column = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_HORIZONTAL
        val padding = views.dp(PADDING_DP)
        setPadding(padding, padding, padding, views.dp(PHONE_BOTTOM_DP))
        addView(View(context), weighted())
        addView(rings, wrap())
        addView(title, wrap().apply { topMargin = views.dp(RINGS_GAP_DP) })
        addView(line, wrap().apply { topMargin = views.dp(TEXT_GAP_DP) })
        addView(buttons, wrap().apply { topMargin = views.dp(BUTTONS_GAP_DP) })
        addView(View(context), weighted())
        addView(phone, wrap().apply { topMargin = views.dp(PHONE_GAP_DP) })
    }

    val view: View = FrameLayout(context).apply {
        background = glow
        addView(
            ScrollView(context).apply {
                isFillViewport = true
                isVerticalScrollBarEnabled = false
                addView(column, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT))
            },
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT),
        )
        addOnLayoutChangeListener { _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
            if (right - left != oldRight - oldLeft || bottom - top != oldBottom - oldTop) resize(right - left, bottom - top)
        }
    }

    fun render(content: StatusContent) {
        view.visibility = if (content == StatusContent.Hidden) View.GONE else View.VISIBLE
        when (content) {
            StatusContent.NotPaired -> show(
                icon = R.drawable.ic_status_scan,
                pulsing = false,
                title = context.getString(R.string.status_not_paired_title),
                line = context.getString(R.string.status_not_paired_body),
                buttons = listOf(R.string.pair_with_mac to onPair),
            )
            is StatusContent.Waiting -> show(
                icon = R.drawable.ic_status_display,
                pulsing = true,
                title = context.getString(R.string.status_waiting_title),
                line = context.getString(R.string.status_waiting_body, content.macName),
                buttons = listOf(R.string.pair_another_mac to onPair, R.string.details to onDetails),
            )
            is StatusContent.Connecting -> show(
                icon = R.drawable.ic_status_display,
                pulsing = true,
                title = content.macName?.let { context.getString(R.string.status_connecting_title, it) }
                    ?: context.getString(R.string.status_connecting_unknown_title),
                line = null,
                buttons = emptyList(),
            )
            StatusContent.Hidden -> rings.pulsing = false
        }
    }

    private fun show(icon: Int, pulsing: Boolean, title: String, line: String?, buttons: List<Pair<Int, () -> Unit>>) {
        rings.icon = context.getDrawable(icon)
        rings.pulsing = pulsing
        this.title.text = title
        this.line.text = line
        this.line.visibility = if (line == null) View.GONE else View.VISIBLE
        if (buttons != buttonLabels) {
            buttonLabels = buttons
            fillButtons()
        }
    }

    private fun resize(width: Int, height: Int) {
        glow.gradientRadius = hypot(width / 2f, height * maxOf(GLOW_CENTER_Y, 1f - GLOW_CENTER_Y)) * GLOW_REACH
        val density = context.resources.displayMetrics.density
        val next = StatusLayout.forWindow(width / density, height / density)
        if (next == layout) return
        layout = next
        val scale = if (next.compact) COMPACT_SCALE else 1f
        rings.ringScale = scale
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, TITLE_SIZE_SP * scale)
        line.setTextSize(TypedValue.COMPLEX_UNIT_SP, if (next.compact) COMPACT_LINE_SIZE_SP else LINE_SIZE_SP)
        fillButtons()
    }

    private fun fillButtons() {
        buttons.removeAllViews()
        buttons.orientation = if (layout.stackedButtons) LinearLayout.VERTICAL else LinearLayout.HORIZONTAL
        buttons.visibility = if (buttonLabels.isEmpty()) View.GONE else View.VISIBLE
        val height = views.dp(BUTTON_HEIGHT_DP)
        buttonLabels.forEachIndexed { index, (label, action) ->
            buttons.addView(views.pillButton(context.getString(label), height, action), buttonParams(index, height))
        }
    }

    private fun buttonParams(index: Int, height: Int): LinearLayout.LayoutParams {
        val gap = if (index == 0) 0 else views.dp(BUTTON_SPACING_DP)
        return if (layout.stackedButtons) {
            LinearLayout.LayoutParams(views.dp(STACKED_BUTTON_WIDTH_DP), height).apply { topMargin = gap }
        } else {
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, height).apply { marginStart = gap }
        }
    }

    private fun wrap() = LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT)

    private fun weighted() = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f)

    private companion object {
        const val GLOW_CENTER_X = 0.5f
        const val GLOW_CENTER_Y = 0.38f
        const val GLOW_REACH = 0.62f
        const val TITLE_SIZE_SP = 28f
        const val LINE_SIZE_SP = 15f
        const val COMPACT_LINE_SIZE_SP = 14f
        const val PHONE_SIZE_SP = 12f
        const val LINE_SPACING = 1.45f
        const val LINE_MAX_WIDTH_DP = 400
        const val PADDING_DP = 24
        const val PHONE_BOTTOM_DP = 20
        const val RINGS_GAP_DP = 12
        const val TEXT_GAP_DP = 10
        const val BUTTONS_GAP_DP = 24
        const val PHONE_GAP_DP = 24
        const val BUTTON_HEIGHT_DP = 40
        const val BUTTON_SPACING_DP = 10
        const val STACKED_BUTTON_WIDTH_DP = 220
        const val COMPACT_SCALE = 0.82f
    }
}
