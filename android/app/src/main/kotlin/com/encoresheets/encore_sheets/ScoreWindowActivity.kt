package com.encoresheets.encore_sheets

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * A score window (score details › New window): its own task, so the system
 * shows it beside the app in split screen or as a freeform window, run by
 * its own Flutter engine from `scoreWindowMain` with the score's uid and
 * page. The engine reads the library itself and saves nothing.
 *
 * It tells us the score and page it shows ("encore/score_window": `state`),
 * for its title and to come back to the same page when the system
 * recreates it. The engine, and the PDFs it holds open, go with the
 * activity.
 */
class ScoreWindowActivity : FlutterActivity() {
    private var uid = ""
    private var page = ""
    private var channel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Recreated by the system: the score and page it showed last.
        uid = validUid(savedInstanceState?.getString(KEY_UID) ?: intent.getStringExtra(KEY_UID))
        page = validPage(savedInstanceState?.getString(KEY_PAGE) ?: intent.getStringExtra(KEY_PAGE))
        super.onCreate(savedInstanceState)
        showTitle(savedInstanceState?.getString(KEY_TITLE) ?: intent.getStringExtra(KEY_TITLE))
    }

    /**
     * The window's own engine, kept by us rather than the activity: when
     * the activity goes, the engine first lets go of its PDFs ([onDestroy]).
     */
    private var engine: FlutterEngine? = null

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val e = FlutterEngine(context.applicationContext)
        val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
        e.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(bundle, "scoreWindowMain"),
            listOf(uid, page),
        )
        engine = e
        return e
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val c = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WINDOW_CHANNEL)
        c.setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> {
                    uid = validUid(call.argument<String>("uid"))
                    page = validPage(call.argument<String>("page"))
                    showTitle(call.argument<String>("title"))
                    result.success(null)
                }
                "close" -> {
                    finish()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        channel = c
        // Bookmarks > Import reads contents pages here too.
        TextReader.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString(KEY_UID, uid)
        outState.putString(KEY_PAGE, page)
        outState.putString(KEY_TITLE, title?.toString())
    }

    /**
     * The window closed: the engine lets go of its PDFs (`release`), then
     * is destroyed; after a few seconds it is destroyed whatever happens.
     */
    override fun onDestroy() {
        val c = channel
        val e = engine
        channel = null
        engine = null
        c?.setMethodCallHandler(null)
        super.onDestroy()
        if (e == null) return
        var done = false
        val destroy = {
            if (!done) {
                done = true
                e.destroy()
            }
        }
        if (c == null) return destroy()
        c.invokeMethod(
            "release",
            null,
            object : MethodChannel.Result {
                override fun success(result: Any?) = destroy()
                override fun error(code: String, message: String?, details: Any?) = destroy()
                override fun notImplemented() = destroy()
            },
        )
        Handler(Looper.getMainLooper()).postDelayed({ destroy() }, RELEASE_TIMEOUT_MS)
    }

    /** [t] (the score's title) on the window and in recents; the app's name without one. */
    private fun showTitle(t: String?) {
        val label = t?.takeIf { it.isNotBlank() }?.take(200) ?: applicationInfo.loadLabel(packageManager).toString()
        title = label
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                setTaskDescription(ActivityManager.TaskDescription.Builder().setLabel(label).build())
            } else {
                @Suppress("DEPRECATION")
                setTaskDescription(ActivityManager.TaskDescription(label))
            }
        } catch (e: Exception) {
            Log.w(TAG, "score window: couldn't set the title", e)
        }
    }

    companion object {
        private const val TAG = "EncoreScoreWindow"
        private const val WINDOWS_CHANNEL = "encore/score_windows"
        private const val WINDOW_CHANNEL = "encore/score_window"
        private const val KEY_UID = "uid"
        private const val KEY_PAGE = "page"
        private const val KEY_TITLE = "title"
        private const val RELEASE_TIMEOUT_MS = 3000L

        /** A score uid as the library writes them; anything else is dropped. */
        private val uidPattern = Regex("^[A-Za-z0-9._:-]{1,128}$")

        fun validUid(s: String?): String = s?.takeIf { uidPattern.matches(it) } ?: ""

        fun validPage(s: String?): String =
            s?.takeIf { it.length <= 6 && it.all(Char::isDigit) } ?: ""

        /**
         * "encore/score_windows" for the main app: `supported` (multi-window
         * needs Android 7), and `open` a score in a new window.
         */
        fun register(activity: Activity, messenger: BinaryMessenger) {
            MethodChannel(messenger, WINDOWS_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "supported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
                    "open" -> result.success(
                        open(
                            activity,
                            call.argument<String>("uid"),
                            call.argument<String>("title"),
                            call.argument<String>("page"),
                        ),
                    )
                    else -> result.notImplemented()
                }
            }
        }

        private fun open(activity: Activity, uid: String?, title: String?, page: String?): Boolean {
            val score = validUid(uid)
            if (score.isEmpty() || Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false
            val intent = Intent(activity, ScoreWindowActivity::class.java)
                .putExtra(KEY_UID, score)
                .putExtra(KEY_PAGE, validPage(page))
                .putExtra(KEY_TITLE, title?.take(200))
                // A task of its own each time, beside this one in split screen.
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_DOCUMENT or
                        Intent.FLAG_ACTIVITY_MULTIPLE_TASK or
                        Intent.FLAG_ACTIVITY_LAUNCH_ADJACENT,
                )
            return try {
                activity.startActivity(intent)
                true
            } catch (e: Exception) {
                Log.w(TAG, "score window: couldn't open", e)
                false
            }
        }
    }
}
