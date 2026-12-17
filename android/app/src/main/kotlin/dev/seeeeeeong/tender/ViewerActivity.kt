package dev.seeeeeeong.tender

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import dev.seeeeeeong.tender.application.ViewerState
import dev.seeeeeeong.tender.domain.ScreenSize

class ViewerActivity : Activity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var composition: ViewerComposition
    private lateinit var surfaceView: SurfaceView
    private lateinit var statusView: TextView
    private var viewerState: ViewerState = ViewerState.Listening
    private var pendingScreen: ScreenSize? = null
    private val reportPendingScreen = Runnable { pendingScreen?.let(composition.session::updateScreen) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        surfaceView = SurfaceView(this)
        statusView = TextView(this).apply {
            setBackgroundColor(Color.BLACK)
            setTextColor(Color.LTGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            gravity = Gravity.CENTER
            setLineSpacing(0f, 1.4f)
        }
        setContentView(
            FrameLayout(this).apply {
                setBackgroundColor(Color.BLACK)
                addView(surfaceView, matchParent())
                addView(statusView, matchParent())
            },
        )

        composition = ViewerComposition(this) { state -> mainHandler.post { render(state) } }
        surfaceView.holder.addCallback(surfaceCallback)
        composition.session.start()
        render(viewerState)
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

    private fun render(state: ViewerState) {
        viewerState = state
        statusView.visibility = if (state is ViewerState.Streaming) View.GONE else View.VISIBLE
        statusView.text = when (state) {
            ViewerState.Listening -> listeningText()
            ViewerState.Connected -> getString(R.string.status_connected)
            is ViewerState.Streaming -> ""
        }
    }

    private fun listeningText(): String {
        val addresses = LocalAddresses.ipv4()
        val networkLine = if (addresses.isEmpty()) {
            getString(R.string.status_no_network)
        } else {
            getString(R.string.status_listening, addresses.joinToString("\n") { "$it:${ViewerComposition.PORT}" })
        }
        return networkLine + "\n\n" + getString(R.string.status_usb_hint, ViewerComposition.PORT)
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

        override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            scheduleScreenReport(width, height)
        }

        override fun surfaceDestroyed(holder: SurfaceHolder) {
            composition.decoder.detachSurface()
        }
    }

    private companion object {
        const val SCREEN_REPORT_DEBOUNCE_MILLIS = 500L
    }
}
