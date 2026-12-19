package dev.seeeeeeong.tender

import android.content.Context
import android.graphics.Color
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.NetworkAddress
import dev.seeeeeeong.tender.domain.Pairing

class StatusPanel(
    private val context: Context,
    private val onPair: () -> Unit,
    private val onForget: (Pairing) -> Unit,
) {
    private val message = text(MESSAGE_SIZE_SP, Color.LTGRAY)
    private val pairedHeader = text(HEADER_SIZE_SP, Color.GRAY).apply {
        text = context.getString(R.string.paired_macs)
    }
    private val pairedList = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
    private val pairButton = Button(context).apply { setOnClickListener { onPair() } }
    private val content = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_HORIZONTAL
        val padding = dp(PADDING_DP)
        setPadding(padding, padding, padding, padding)
        addView(message, wrapContent())
        addView(pairedHeader, wrapContent().apply { topMargin = dp(SECTION_GAP_DP) })
        addView(pairedList, wrapContent())
        addView(pairButton, wrapContent().apply { topMargin = dp(SECTION_GAP_DP) })
    }

    val view: View = ScrollView(context).apply {
        setBackgroundColor(Color.BLACK)
        isFillViewport = true
        addView(
            LinearLayout(context).apply {
                gravity = Gravity.CENTER
                addView(content, wrapContent())
            },
        )
    }

    fun render(state: ViewerState, pairings: List<Pairing>, addresses: List<NetworkAddress>) {
        val paired = pairings.isNotEmpty()
        message.text = when {
            !paired -> context.getString(R.string.status_not_paired)
            state is ViewerState.Connected -> context.getString(R.string.status_connected)
            else -> listeningText(addresses)
        }
        pairedHeader.visibility = if (paired) View.VISIBLE else View.GONE
        pairedList.removeAllViews()
        pairings.forEach { pairing -> pairedList.addView(pairedRow(pairing), wrapContent()) }
        pairButton.text = context.getString(if (paired) R.string.pair_another_mac else R.string.pair_with_mac)
    }

    private fun listeningText(addresses: List<NetworkAddress>): String {
        val endpoints = addresses.filter(NetworkAddress::isIpv4)
        val networkLine = if (endpoints.isEmpty()) {
            context.getString(R.string.status_no_network)
        } else {
            context.getString(R.string.status_listening, endpoints.joinToString("\n") { "$it:${ViewerComposition.PORT}" })
        }
        return networkLine + "\n\n" + context.getString(R.string.status_usb_hint, ViewerComposition.PORT)
    }

    private fun pairedRow(pairing: Pairing) = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        addView(
            text(MESSAGE_SIZE_SP, Color.WHITE).apply { text = pairing.macName },
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f),
        )
        addView(
            Button(context).apply {
                text = context.getString(R.string.forget)
                contentDescription = context.getString(R.string.forget_description, pairing.macName)
                setOnClickListener { onForget(pairing) }
            },
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
                marginStart = dp(SECTION_GAP_DP)
            },
        )
    }

    private fun text(sizeSp: Float, color: Int) = TextView(context).apply {
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        gravity = Gravity.CENTER
        setLineSpacing(0f, LINE_SPACING)
    }

    private fun wrapContent() = LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.MATCH_PARENT,
        LinearLayout.LayoutParams.WRAP_CONTENT,
    )

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), context.resources.displayMetrics).toInt()

    private companion object {
        const val MESSAGE_SIZE_SP = 18f
        const val HEADER_SIZE_SP = 14f
        const val LINE_SPACING = 1.4f
        const val PADDING_DP = 24
        const val SECTION_GAP_DP = 16
    }
}
