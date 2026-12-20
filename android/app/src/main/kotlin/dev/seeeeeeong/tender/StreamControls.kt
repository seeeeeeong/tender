package dev.seeeeeeong.tender

import android.content.Context
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.SystemClock
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import dev.seeeeeeong.tender.domain.StreamZoom

class StreamControls(
    context: Context,
    private val store: ControlCornerStore,
    private val onAction: (ControlAction) -> Unit,
) : FrameLayout(context), CornerButton.Listener {
    private val views = TenderViews(context)
    private val state = ControlsState(IDLE_FADE_MILLIS, LABEL_VISIBLE_MILLIS)
    private var corner = store.load()
    private var zoom = StreamZoom.NONE
    private val button = CornerButton(context, this)
    private val menu = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        visibility = View.GONE
    }
    private var labels: List<View> = emptyList()
    private val refresh = Runnable { applyAppearance() }

    init {
        clipChildren = false
        clipToPadding = false
        addView(menu)
        addView(button)
        placeForCorner()
        visibility = View.GONE
    }

    fun show() {
        if (visibility == View.VISIBLE) return
        visibility = View.VISIBLE
        button.alpha = 1f
        setExpanded(false)
    }

    fun hide() {
        if (visibility != View.VISIBLE) return
        removeCallbacks(refresh)
        state.collapse(now())
        menu.visibility = View.GONE
        button.showOpen(false)
        visibility = View.GONE
    }

    fun showZoom(newZoom: StreamZoom) {
        zoom = newZoom
        if (state.isExpanded) fillMenu()
    }

    fun setBottomInset(pixels: Int) {
        setPadding(0, 0, 0, pixels)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (!state.isExpanded) return false
        if (event.actionMasked == MotionEvent.ACTION_UP) setExpanded(false)
        return true
    }

    override fun onDetachedFromWindow() {
        removeCallbacks(refresh)
        super.onDetachedFromWindow()
    }

    override fun onTap() {
        setExpanded(!state.isExpanded)
    }

    override fun onDragStart() {
        if (state.isExpanded) setExpanded(false)
        state.interact(now())
        button.animate().cancel()
        button.alpha = 1f
    }

    override fun onDrag(deltaX: Float, deltaY: Float) {
        state.interact(now())
        button.translationX += deltaX
        button.translationY += deltaY
    }

    override fun onDragEnd() {
        val fromX = button.left + button.translationX
        val fromY = button.top + button.translationY
        val target = ControlCorner.nearest(fromX + button.width / 2f, fromY + button.height / 2f, width.toFloat(), height.toFloat())
        if (target == corner) {
            snapFrom(button.translationX, button.translationY)
        } else {
            corner = target
            store.save(target)
            button.addOnLayoutChangeListener(object : OnLayoutChangeListener {
                override fun onLayoutChange(view: View, left: Int, top: Int, right: Int, bottom: Int, oldLeft: Int, oldTop: Int, oldRight: Int, oldBottom: Int) {
                    view.removeOnLayoutChangeListener(this)
                    snapFrom(fromX - left, fromY - top)
                }
            })
            placeForCorner()
        }
        state.interact(now())
        applyAppearance()
    }

    private fun snapFrom(offsetX: Float, offsetY: Float) {
        button.translationX = offsetX
        button.translationY = offsetY
        button.animate()
            .translationX(0f)
            .translationY(0f)
            .setDuration(SNAP_MILLIS)
            .setInterpolator(DecelerateInterpolator())
            .start()
    }

    private fun setExpanded(expanded: Boolean) {
        if (expanded) state.expand(now()) else state.collapse(now())
        button.showOpen(expanded)
        if (expanded) {
            fillMenu()
            menu.alpha = 0f
            menu.translationY = views.dp(MENU_RISE_DP).toFloat() * if (corner.isTop) -1f else 1f
            menu.visibility = View.VISIBLE
            menu.animate().alpha(1f).translationY(0f).setDuration(MENU_MILLIS).setInterpolator(DecelerateInterpolator()).start()
        } else {
            menu.animate().cancel()
            menu.visibility = View.GONE
        }
        applyAppearance()
    }

    private fun applyAppearance() {
        val now = now()
        val appearance = state.appearance(now)
        button.animate().alpha(if (appearance.dimmed) DIMMED_ALPHA else 1f).setDuration(FADE_MILLIS).start()
        labels.forEach { label -> label.animate().alpha(if (appearance.labelsVisible) 1f else 0f).setDuration(FADE_MILLIS).start() }
        removeCallbacks(refresh)
        state.nextChangeAtMillis(now)?.let { at -> postDelayed(refresh, at - now) }
    }

    private fun fillMenu() {
        menu.removeAllViews()
        val labelsVisible = state.appearance(now()).labelsVisible
        val rows = ControlAction.visibleFor(zoom, corner).map(::row)
        labels = rows.map { it.label }
        labels.forEach { it.alpha = if (labelsVisible) 1f else 0f }
        rows.forEachIndexed { index, row ->
            menu.addView(
                row.view,
                LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
                    gravity = if (corner.isLeft) Gravity.START else Gravity.END
                    if (index > 0) topMargin = views.dp(ROW_GAP_DP)
                },
            )
        }
    }

    private class Row(val view: View, val label: View)

    private fun row(action: ControlAction): Row {
        val label = views.text(LABEL_SIZE_SP, R.color.tender_text_primary).apply {
            text = context.getString(labelOf(action))
            background = GradientDrawable().apply {
                cornerRadius = views.dp(LABEL_CORNER_DP).toFloat()
                setColor(context.getColor(R.color.glass_label))
            }
            setPadding(views.dp(LABEL_PADDING_X_DP), views.dp(LABEL_PADDING_Y_DP), views.dp(LABEL_PADDING_X_DP), views.dp(LABEL_PADDING_Y_DP))
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        val circle = circle(action).apply {
            elevation = views.dp(CIRCLE_ELEVATION_DP).toFloat()
            isClickable = true
            isFocusable = true
            setOnClickListener {
                setExpanded(false)
                onAction(action)
            }
        }
        val gap = views.dp(LABEL_GAP_DP)
        val view = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            clipChildren = false
            clipToPadding = false
            val size = views.dp(CIRCLE_DP)
            val labelParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT)
            if (corner.isLeft) {
                addView(circle, LinearLayout.LayoutParams(size, size))
                addView(label, labelParams.apply { marginStart = gap })
            } else {
                addView(label, labelParams.apply { marginEnd = gap })
                addView(circle, LinearLayout.LayoutParams(size, size))
            }
        }
        return Row(view, label)
    }

    private fun circle(action: ControlAction): View = when (action) {
        ControlAction.ZOOM -> TextView(context).apply {
            val scale = ControlAction.zoomScaleText(zoom)
            text = context.getString(R.string.control_zoom_scale, scale)
            contentDescription = context.getString(R.string.control_zoom_description, scale)
            setTextColor(context.getColor(R.color.tender_accent_light))
            textSize = ZOOM_TEXT_SP
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            background = glass(R.color.glass_accent_fill, R.color.glass_accent_border)
        }
        ControlAction.KEYBOARD -> icon(R.drawable.ic_control_keyboard, R.string.control_keyboard_description)
        ControlAction.DISCONNECT -> icon(R.drawable.ic_control_power, R.string.control_disconnect)
    }

    private fun icon(drawable: Int, description: Int) = ImageView(context).apply {
        setImageResource(drawable)
        scaleType = ImageView.ScaleType.CENTER
        contentDescription = context.getString(description)
        background = glass(R.color.glass_fill, R.color.glass_border)
    }

    private fun glass(fill: Int, border: Int) = GradientDrawable().apply {
        shape = GradientDrawable.OVAL
        setColor(context.getColor(fill))
        setStroke(views.dp(1), context.getColor(border))
    }

    private fun labelOf(action: ControlAction): Int = when (action) {
        ControlAction.KEYBOARD -> R.string.control_keyboard
        ControlAction.ZOOM -> R.string.control_zoom
        ControlAction.DISCONNECT -> R.string.control_disconnect
    }

    private fun placeForCorner() {
        val margin = views.dp(MARGIN_DP)
        val buttonSize = views.dp(BUTTON_DP)
        val gravity = (if (corner.isTop) Gravity.TOP else Gravity.BOTTOM) or (if (corner.isLeft) Gravity.LEFT else Gravity.RIGHT)
        button.layoutParams = LayoutParams(buttonSize, buttonSize, gravity).apply { setMargins(margin, margin, margin, margin) }
        val inset = margin + (buttonSize - views.dp(CIRCLE_DP)) / 2
        val clearance = margin + buttonSize + views.dp(ROW_GAP_DP)
        menu.layoutParams = LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, gravity).apply {
            setMargins(inset, clearance, inset, clearance)
        }
    }

    private fun now(): Long = SystemClock.uptimeMillis()

    private companion object {
        const val IDLE_FADE_MILLIS = 3_000L
        const val LABEL_VISIBLE_MILLIS = 2_000L
        const val FADE_MILLIS = 300L
        const val MENU_MILLIS = 160L
        const val SNAP_MILLIS = 220L
        const val DIMMED_ALPHA = 0.3f
        const val MARGIN_DP = 14
        const val BUTTON_DP = 48
        const val CIRCLE_DP = 42
        const val CIRCLE_ELEVATION_DP = 6
        const val ROW_GAP_DP = 8
        const val MENU_RISE_DP = 12
        const val LABEL_GAP_DP = 8
        const val LABEL_SIZE_SP = 12f
        const val LABEL_CORNER_DP = 8
        const val LABEL_PADDING_X_DP = 9
        const val LABEL_PADDING_Y_DP = 4
        const val ZOOM_TEXT_SP = 13f
    }
}
