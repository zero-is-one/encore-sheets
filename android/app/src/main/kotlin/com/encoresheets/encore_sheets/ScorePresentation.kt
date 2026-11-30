package com.encoresheets.encore_sheets

import android.app.Presentation
import android.content.Context
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Bundle
import android.view.Display
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine

/**
 * The external display's full-screen window: a [FlutterView] showing the
 * presentation engine (lib/features/present/present_main.dart).
 */
class ScorePresentation(
    outer: Context,
    display: Display,
    private val engine: FlutterEngine,
) : Presentation(outer, display) {
    private var view: FlutterView? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window?.setBackgroundDrawable(ColorDrawable(Color.BLACK))
        val v = FlutterView(context)
        v.attachToFlutterEngine(engine)
        setContentView(v)
        view = v
        engine.lifecycleChannel.appIsResumed()
    }

    /** Lets go of the engine (kept for the next presentation). */
    fun detach() {
        view?.detachFromFlutterEngine()
        view = null
    }
}
