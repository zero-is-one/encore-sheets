package com.encoresheets.encore_sheets

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    /** Tools › Present on a second screen (HDMI, USB-C, Cast). */
    private var present: PresentHost? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        present?.dispose()
        present = PresentHost(this, flutterEngine.dartExecutor.binaryMessenger)
        DocumentProviders.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onDestroy() {
        present?.dispose()
        present = null
        super.onDestroy()
    }
}
