package dev.seeeeeeong.tender

import android.app.Activity
import android.app.AlertDialog
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Rect
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.widget.FrameLayout
import android.widget.Toast
import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.Pairing
import dev.seeeeeeong.tender.domain.ScreenSize
import dev.seeeeeeong.tender.domain.StreamZoom

class ViewerActivity : Activity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var composition: ViewerComposition
    private lateinit var surfaceView: SurfaceView
    private lateinit var streamFrame: StreamFrame
    private lateinit var statusPanel: StatusPanel
    private lateinit var scanner: PairingScanner
    private lateinit var keyboardView: MacKeyboardView
    private lateinit var controls: StreamControls
    private lateinit var details: DetailsSheet
    private var viewerState: ViewerState = ViewerState.Listening
    private var pendingScreen: ScreenSize? = null
    private val reportPendingScreen = Runnable { pendingScreen?.let(composition.session::updateScreen) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        surfaceView = SurfaceView(this)
        streamFrame = StreamFrame(this, surfaceView, onAreaChanged = ::scheduleScreenReport)
        scanner = PairingScanner(this)
        composition = ViewerComposition(
            context = this,
            stateListener = { state -> mainHandler.post { onViewerStateChanged(state) } },
            zoomListener = ::onZoomChanged,
            onAddressesChanged = { render(viewerState) },
        )
        statusPanel = StatusPanel(this, composition.deviceName, onPair = ::scanPairingCode, onDetails = ::showDetails)
        details = DetailsSheet(this, composition.deviceName, onForget = ::confirmForget)
        keyboardView = MacKeyboardView(this, composition.keyboard, composition.keys)
        controls = StreamControls(this, ControlCornerStore(this), onAction = ::onControlAction)
        setContentView(
            FrameLayout(this).apply {
                setBackgroundColor(Color.BLACK)
                addView(keyboardView, FrameLayout.LayoutParams(1, 1))
                addView(streamFrame, matchParent())
                addView(statusPanel.view, matchParent())
                addView(controls, matchParent())
                setOnApplyWindowInsetsListener { _, insets ->
                    controls.setBottomInset(insets.getInsets(WindowInsets.Type.ime()).bottom)
                    insets
                }
            },
        )

        surfaceView.holder.addCallback(surfaceCallback)
        streamFrame.setOnTouchListener { _, event ->
            TouchSamples.from(event)?.let(composition.gestures::onTouch)
            true
        }
        streamFrame.addOnLayoutChangeListener { view, _, _, _, _, _, _, _, _ ->
            excludeSystemGestures(view)
            updateViewport()
        }
        composition.start()
        render(viewerState)
        if (composition.pairings().isEmpty()) scanner.prepare()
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

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        composition.gestures.updateDensity(resources.displayMetrics.density)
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

    private fun onViewerStateChanged(state: ViewerState) {
        if (state is ViewerState.Streaming) composition.gestures.resetZoom()
        render(state)
    }

    private fun onZoomChanged(zoom: StreamZoom) {
        streamFrame.showZoom(zoom)
        controls.showZoom(zoom)
    }

    private fun render(state: ViewerState) {
        viewerState = state
        val streaming = state is ViewerState.Streaming
        streamFrame.format = (state as? ViewerState.Streaming)?.format
        streamFrame.keepScreenOn = streaming
        if (streaming) controls.show() else controls.hide()
        if (!streaming) keyboardView.hide()
        updateViewport()
        val pairings = composition.pairings()
        val content = StatusContent.of(state, pairings, composition.connectedMacName())
        statusPanel.render(content)
        if (content !is StatusContent.Waiting) details.dismiss() else if (details.isShowing) details.update(currentDetails(pairings))
    }

    private fun showDetails() {
        details.show(currentDetails(composition.pairings()))
    }

    private fun currentDetails(pairings: List<Pairing>) =
        StatusDetails.of(pairings, composition.addresses, ViewerComposition.PORT)

    private fun onControlAction(action: ControlAction) {
        when (action) {
            ControlAction.KEYBOARD -> toggleKeyboard()
            ControlAction.ZOOM -> composition.gestures.resetZoom()
            ControlAction.DISCONNECT -> confirmDisconnect()
        }
    }

    private fun confirmDisconnect() {
        val macName = composition.connectedMacName()
        AlertDialog.Builder(this)
            .setTitle(macName?.let { getString(R.string.disconnect_title, it) } ?: getString(R.string.disconnect_unknown_title))
            .setMessage(R.string.disconnect_message)
            .setPositiveButton(R.string.control_disconnect) { _, _ -> composition.disconnect() }
            .setNegativeButton(R.string.cancel, null)
            .show()
    }

    private fun scanPairingCode() {
        scanner.scan(onScanned = ::pair, onProblem = { problem -> toast(textOf(problem)) })
    }

    private fun textOf(problem: ScannerProblem): String = when (problem) {
        ScannerProblem.StillDownloading -> getString(R.string.scanner_downloading)
        is ScannerProblem.Failed -> getString(R.string.scanner_failed, problem.reason)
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
        composition.gestures.updateViewport(streamFrame.viewport)
    }

    private fun excludeSystemGestures(view: View) {
        view.systemGestureExclusionRects = listOf(Rect(0, 0, view.width, view.height))
    }

    private fun toggleKeyboard() {
        val keyboardVisible = window.decorView.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true
        if (keyboardVisible) keyboardView.hide() else keyboardView.show()
    }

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

        override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) = Unit

        override fun surfaceDestroyed(holder: SurfaceHolder) {
            composition.decoder.detachSurface()
        }
    }

    private companion object {
        const val SCREEN_REPORT_DEBOUNCE_MILLIS = 500L
    }
}
