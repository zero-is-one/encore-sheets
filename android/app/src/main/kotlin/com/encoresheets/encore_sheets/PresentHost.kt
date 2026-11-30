package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Context
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Display
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Present on a second screen. Finds presentation displays (HDMI, USB-C,
 * Chromecast / Miracast casting) and tells the app ("encore/present":
 * `displays`, `ended`); on `start` it shows a [ScorePresentation] on the
 * chosen display, run by a second Flutter engine (entrypoint `presentMain`),
 * and relays each `show` (score file and page) to it over
 * "encore/present_view". With no display, or on any failure, nothing is
 * shown and the app carries on.
 */
class PresentHost(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : DisplayManager.DisplayListener {
    private val channel = MethodChannel(messenger, "encore/present")
    private val manager =
        activity.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    private var group: FlutterEngineGroup? = null
    private var engine: FlutterEngine? = null
    private var viewChannel: MethodChannel? = null
    private var presentation: ScorePresentation? = null

    /** The page last sent by the app, for the presentation engine's start. */
    private var page: Any? = null

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "displays" -> result.success(displays())
                    "start" -> {
                        val id = call.argument<Int>("display")
                        val p = call.argument<Any?>("page")
                        if (p != null) page = p
                        result.success(id != null && start(id))
                    }
                    "show" -> {
                        page = call.arguments
                        viewChannel?.invokeMethod("show", page)
                        result.success(null)
                    }
                    "stop" -> {
                        stop()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.w(TAG, "present: ${call.method} failed", e)
                result.error("present", e.message, null)
            }
        }
        manager.registerDisplayListener(this, Handler(Looper.getMainLooper()))
    }

    private fun displays(): List<Map<String, Any>> =
        manager.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION)
            .filter { it.displayId != Display.DEFAULT_DISPLAY && it.isValid }
            .map { mapOf("id" to it.displayId, "name" to it.name) }

    private fun start(id: Int): Boolean {
        val display = manager.getDisplay(id) ?: return false
        presentation?.let {
            if (it.display.displayId == id && it.isShowing) {
                viewChannel?.invokeMethod("show", page)
                return true
            }
        }
        stop()
        val e = engine ?: createEngine()
        val p = ScorePresentation(activity, display, e)
        p.setOnDismissListener { dismissed(p) }
        presentation = p
        return try {
            p.show()
            viewChannel?.invokeMethod("show", page)
            true
        } catch (ex: Exception) {
            // The display went away, or the window couldn't be added.
            Log.w(TAG, "present: couldn't show on display $id", ex)
            presentation = null
            p.detach()
            false
        }
    }

    private fun createEngine(): FlutterEngine {
        val g = group ?: FlutterEngineGroup(activity.applicationContext)
            .also { group = it }
        val entry = DartExecutor.DartEntrypoint(
            FlutterInjector.instance().flutterLoader().findAppBundlePath(),
            "package:encore_sheets/features/present/present_main.dart",
            "presentMain",
        )
        val e = g.createAndRunEngine(
            FlutterEngineGroup.Options(activity.applicationContext)
                .setDartEntrypoint(entry),
        )
        val vc = MethodChannel(e.dartExecutor.binaryMessenger, "encore/present_view")
        vc.setMethodCallHandler { call, result ->
            if (call.method == "ready") result.success(page) else result.notImplemented()
        }
        engine = e
        viewChannel = vc
        return e
    }

    /** Stopped from the app: closes the presentation (the engine stays). */
    private fun stop() {
        val p = presentation ?: return
        presentation = null
        p.detach()
        if (p.isShowing) p.dismiss()
    }

    /** Closed by the system (display unplugged, casting ended) or by [stop]. */
    private fun dismissed(p: ScorePresentation) {
        p.detach()
        if (presentation !== p) return
        presentation = null
        channel.invokeMethod("ended", null)
    }

    override fun onDisplayAdded(displayId: Int) = report()

    override fun onDisplayRemoved(displayId: Int) {
        presentation?.let {
            if (it.display.displayId == displayId) {
                presentation = null
                it.detach()
                if (it.isShowing) it.dismiss()
                channel.invokeMethod("ended", null)
            }
        }
        report()
    }

    override fun onDisplayChanged(displayId: Int) = report()

    private fun report() {
        try {
            channel.invokeMethod("displays", displays())
        } catch (e: Exception) {
            Log.w(TAG, "present: couldn't list displays", e)
        }
    }

    fun dispose() {
        manager.unregisterDisplayListener(this)
        channel.setMethodCallHandler(null)
        stop()
        viewChannel?.setMethodCallHandler(null)
        viewChannel = null
        engine?.destroy()
        engine = null
    }

    private companion object {
        const val TAG = "EncorePresent"
    }
}
