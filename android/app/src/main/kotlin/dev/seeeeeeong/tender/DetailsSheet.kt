package dev.seeeeeeong.tender

import android.app.Dialog
import android.content.Context
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import dev.seeeeeeong.tender.domain.Pairing

class DetailsSheet(
    private val context: Context,
    private val phoneName: String,
    private val onForget: (Pairing) -> Unit,
) {
    private val views = TenderViews(context)
    private val sections = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
    private var dialog: Dialog? = null

    val isShowing: Boolean get() = dialog?.isShowing == true

    fun show(details: StatusDetails) {
        update(details)
        if (isShowing) return
        val sheet = Dialog(context, android.R.style.Theme_DeviceDefault_Dialog_NoActionBar)
        sheet.setContentView(content())
        sheet.setCanceledOnTouchOutside(true)
        sheet.setOnDismissListener { if (dialog === sheet) dialog = null }
        sheet.window?.apply {
            setGravity(Gravity.BOTTOM)
            setBackgroundDrawable(sheetBackground())
            setLayout(minOf(context.resources.displayMetrics.widthPixels, views.dp(MAX_WIDTH_DP)), ViewGroup.LayoutParams.WRAP_CONTENT)
        }
        dialog = sheet
        sheet.show()
    }

    fun update(details: StatusDetails) {
        sections.removeAllViews()
        addSection(R.string.section_paired_macs, details.pairings.map(::pairedRow))
        addSection(
            R.string.section_addresses,
            listOf(value(phoneName)) + details.endpoints.map { value(it, monospace = true) }
                .ifEmpty { listOf(value(context.getString(R.string.status_no_network), colorRes = R.color.tender_text_secondary)) },
        )
        addSection(
            R.string.section_usb,
            listOf(
                value(context.getString(R.string.usb_forward_command, details.port), monospace = true),
                value(context.getString(R.string.usb_forward_hint, details.port), colorRes = R.color.tender_text_secondary),
            ),
        )
    }

    fun dismiss() {
        dialog?.dismiss()
    }

    private fun content(): View {
        (sections.parent as? ViewGroup)?.removeView(sections)
        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            val padding = views.dp(PADDING_DP)
            setPadding(padding, views.dp(HANDLE_TOP_DP), padding, views.dp(PADDING_DP))
            addView(
                View(context).apply {
                    background = GradientDrawable().apply {
                        cornerRadius = views.dp(HANDLE_HEIGHT_DP).toFloat()
                        setColor(context.getColor(R.color.tender_outline))
                    }
                },
                LinearLayout.LayoutParams(views.dp(HANDLE_WIDTH_DP), views.dp(HANDLE_HEIGHT_DP)).apply {
                    gravity = Gravity.CENTER_HORIZONTAL
                },
            )
            addView(
                LinearLayout(context).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    addView(
                        views.text(TITLE_SIZE_SP, R.color.tender_text_primary, TenderViews.MEDIUM).apply {
                            text = context.getString(R.string.details)
                        },
                        LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
                    )
                    addView(views.textButton(context.getString(R.string.details_close), R.color.tender_accent) { dismiss() })
                },
                fullWidth().apply { topMargin = views.dp(HANDLE_GAP_DP) },
            )
            addView(sections, fullWidth())
        }
        return ScrollView(context).apply {
            isVerticalScrollBarEnabled = false
            addView(column)
        }
    }

    private fun addSection(titleRes: Int, rows: List<View>) {
        if (rows.isEmpty()) return
        sections.addView(
            views.text(LABEL_SIZE_SP, R.color.tender_text_muted, TenderViews.MEDIUM).apply {
                text = context.getString(titleRes).uppercase()
                letterSpacing = LABEL_LETTER_SPACING
            },
            fullWidth().apply { topMargin = views.dp(SECTION_GAP_DP) },
        )
        rows.forEach { row -> sections.addView(row, fullWidth()) }
    }

    private fun pairedRow(pairing: Pairing) = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        addView(value(pairing.macName), LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        addView(
            views.textButton(context.getString(R.string.forget), R.color.tender_accent) { onForget(pairing) }.apply {
                contentDescription = context.getString(R.string.forget_description, pairing.macName)
            },
        )
    }

    private fun value(text: String, monospace: Boolean = false, colorRes: Int = R.color.tender_text_primary): TextView =
        views.text(VALUE_SIZE_SP, colorRes, if (monospace) Typeface.MONOSPACE else Typeface.DEFAULT).apply {
            this.text = text
            maxLines = if (monospace) 1 else MAX_LINES
            ellipsize = TextUtils.TruncateAt.END
            minHeight = views.dp(ROW_MIN_HEIGHT_DP)
            gravity = Gravity.CENTER_VERTICAL
            setTextIsSelectable(monospace)
        }

    private fun sheetBackground() = GradientDrawable().apply {
        val radius = views.dp(CORNER_DP).toFloat()
        cornerRadii = floatArrayOf(radius, radius, radius, radius, 0f, 0f, 0f, 0f)
        setColor(context.getColor(R.color.tender_sheet))
    }

    private fun fullWidth() = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT)

    private companion object {
        const val MAX_WIDTH_DP = 560
        const val PADDING_DP = 24
        const val HANDLE_TOP_DP = 10
        const val HANDLE_WIDTH_DP = 36
        const val HANDLE_HEIGHT_DP = 4
        const val HANDLE_GAP_DP = 8
        const val CORNER_DP = 24
        const val TITLE_SIZE_SP = 20f
        const val LABEL_SIZE_SP = 12f
        const val VALUE_SIZE_SP = 16f
        const val LABEL_LETTER_SPACING = 0.08f
        const val SECTION_GAP_DP = 20
        const val ROW_MIN_HEIGHT_DP = 40
        const val MAX_LINES = 2
    }
}
