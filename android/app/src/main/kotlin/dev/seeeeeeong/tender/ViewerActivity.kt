package dev.seeeeeeong.tender

import android.app.Activity
import android.app.AlertDialog
import android.graphics.Color
import android.graphics.Rect
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import android.widget.Toast
import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamViewport

class ViewerActivity : Activity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var composition: ViewerComposition
    private lateinit var surfaceView: SurfaceView
    private lateinit var statusPanel: StatusPanel
    private lateinit var scanner: PairingScanner
    private lateinit var keyboardView: MacKeyboardView
    private lateinit var keyboardToggle: TextView
    private var viewerState: ViewerState = ViewerState.Listening
    private var pendingScreen: ScreenSize? = null
    private val reportPendingScreen = Runnable { pendingScreen?.let(composition.session::updateScreen) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        surfaceView = SurfaceView(this)
        scanner = PairingScanner(this)
        statusPanel = StatusPanel(this, onPair = ::scanPairingCode, onForget = ::confirmForget)
        composition = ViewerComposition(
            context = this,
            stateListener = { state -> mainHandler.post { render(state) } },
            onAddressesChanged = { render(viewerState) },
        )
        keyboardView = MacKeyboardView(this, composition.keyboard, composition.keys)
        keyboardToggle = createKeyboardToggle()
        setContentView(
            FrameLayout(this).apply {
                setBackgroundColor(Color.BLACK)
                addView(keyboardView, FrameLayout.LayoutParams(1, 1))
                addView(surfaceView, matchParent())
                addView(statusPanel.view, matchParent())
                addView(keyboardToggle, toggleLayoutParams())
                setOnApplyWindowInsetsListener { _, insets ->
                    keyboardToggle.translationY = -insets.getInsets(WindowInsets.Type.ime()).bottom.toFloat()
                    insets
                }
            },
        )

        surfaceView.holder.addCallback(surfaceCallback)
        surfaceView.setOnTouchListener { _, event ->
            TouchSamples.from(event)?.let(composition.gestures::onTouch)
            true
        }
        surfaceView.addOnLayoutChangeListener { view, _, _, _, _, _, _, _, _ ->
            view.systemGestureExclusionRects = listOf(Rect(0, 0, view.width, view.height))
            updateViewport()
        }
        composition.start()
        render(viewerState)
    }

    override fun onStart() {
        super.onStart()
        composition.enterForeground()
    }

    override fun onStop() {
        composition.leaveForeground()
        super.onStop()
    }

    override fun onResume() {
        super.onResume()
        hideSystemBars()
        render(viewerState)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    override fun onDestroy() {
        mainHandler.removeCallbacksAndMessages(null)
        surfaceView.holder.removeCallback(surfaceCallback)
        composition.shutdown()
        super.onDestroy()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (viewerState is ViewerState.Streaming && composition.keys.forward(event)) return true
        return super.dispatchKeyEvent(event)
    }

    private fun render(state: ViewerState) {
        viewerState = state
        val streaming = state is ViewerState.Streaming
        statusPanel.view.visibility = if (streaming) View.GONE else View.VISIBLE
        keyboardToggle.visibility = if (streaming) View.VISIBLE else View.GONE
        if (!streaming) keyboardView.hide()
        updateViewport()
        if (!streaming) statusPanel.render(state, composition.pairings(), composition.addresses)
    }

    private fun scanPairingCode() {
        scanner.scan(
            onScanned = ::pair,
            onFailure = { error -> toast(getString(R.string.scanner_failed, error.localizedMessage ?: error.javaClass.simpleName)) },
        )
    }

    private fun pair(uri: String) {
        val result = runCatching { composition.pair(uri) }
        val pairing = result.getOrNull()
        toast(
            when {
                result.isFailure -> getString(R.string.pairing_save_failed)
                pairing == null -> getString(R.string.pairing_invalid)
                else -> getString(R.string.paired_with, pairing.macName)
            },
        )
        render(viewerState)
    }

    private fun confirmForget(pairing: Pairing) {
        AlertDialog.Builder(this)
            .setTitle(getString(R.string.forget_title, pairing.macName))
            .setMessage(R.string.forget_message)
            .setPositiveButton(R.string.forget) { _, _ ->
                runCatching { composition.forget(pairing) }
                    .onFailure { toast(getString(R.string.pairing_save_failed)) }
                render(viewerState)
            }
            .setNegativeButton(R.string.cancel, null)
            .show()
    }

    private fun toast(text: String) {
        Toast.makeText(this, text, Toast.LENGTH_LONG).show()
    }

    private fun updateViewport() {
        val format = (viewerState as? ViewerState.Streaming)?.format
        val viewport = if (format != null && surfaceView.width > 0 && surfaceView.height > 0) {
            StreamViewport.filling(surfaceView.width, surfaceView.height, format)
        } else {
            null
        }
        composition.gestures.updateViewport(viewport)
    }

    private fun toggleKeyboard() {
        val keyboardVisible = window.decorView.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true
        if (keyboardVisible) keyboardView.hide() else keyboardView.show()
    }

    private fun createKeyboardToggle() = TextView(this).apply {
        text = getString(R.string.keyboard_toggle)
        contentDescription = getString(R.string.keyboard_toggle_description)
        setTextColor(Color.argb(220, 255, 255, 255))
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
        gravity = Gravity.CENTER
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.argb(90, 0, 0, 0))
            setStroke(dp(1), Color.argb(90, 255, 255, 255))
        }
        visibility = View.GONE
        setOnClickListener { toggleKeyboard() }
    }

    private fun toggleLayoutParams() = FrameLayout.LayoutParams(dp(TOGGLE_SIZE_DP), dp(TOGGLE_SIZE_DP)).apply {
        gravity = Gravity.BOTTOM or Gravity.END
        setMargins(dp(TOGGLE_MARGIN_DP), dp(TOGGLE_MARGIN_DP), dp(TOGGLE_MARGIN_DP), dp(TOGGLE_MARGIN_DP))
    }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), resources.displayMetrics).toInt()

    private fun hideSystemBars() {
        window.insetsController?.apply {
            hide(WindowInsets.Type.systemBars())
            systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }

    private fun scheduleScreenReport(widthPixels: Int, heightPixels: Int) {
        if (widthPixels <= 0 || heightPixels <= 0) return
        pendingScreen = ScreenSize(widthPixels, heightPixels, resources.configuration.densityDpi)
        mainHandler.removeCallbacks(reportPendingScreen)
        mainHandler.postDelayed(reportPendingScreen, SCREEN_REPORT_DEBOUNCE_MILLIS)
    }

    private fun matchParent() = FrameLayout.LayoutParams(
        FrameLayout.LayoutParams.MATCH_PARENT,
        FrameLayout.LayoutParams.MATCH_PARENT,
    )

    private val surfaceCallback = object : SurfaceHolder.Callback {
        override fun surfaceCreated(holder: SurfaceHolder) {
            composition.decoder.attachSurface(holder.surface)
        }

        override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            scheduleScreenReport(width, height)
        }

        override fun surfaceDestroyed(holder: SurfaceHolder) {
            composition.decoder.detachSurface()
        }
    }

    private companion object {
        const val SCREEN_REPORT_DEBOUNCE_MILLIS = 500L
        const val TOGGLE_SIZE_DP = 44
        const val TOGGLE_MARGIN_DP = 12
    }
}
