package com.encoresheets.encore_sheets

import android.content.Intent
import android.os.Bundle
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    /** Tools › Present on a second screen (HDMI, USB-C, Cast). */
    private var present: PresentHost? = null

    /** Library sync over Bluetooth. */
    private var bluetooth: BluetoothSync? = null

    /** Import › Google Drive: Android's file picker, opened in Drive. */
    private var drive: DrivePicker? = null

    /** Android's file picker, for everything else that asks for files. */
    private var files: FilePicker? = null

    /** Marking up: a hovering pen moving away from the glass. */
    private var penHover: PenHover? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Made again after the system closed the app in the background: the
        // link it was first opened with (a widget tap) was followed then, and
        // mustn't take the reader back there now.
        if (savedInstanceState != null && intent?.action == Intent.ACTION_VIEW) {
            intent = Intent(this, MainActivity::class.java)
        }
        super.onCreate(savedInstanceState)
        // Files dragged from an app beside this one.
        IncomingDrop.attach(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        present?.dispose()
        present = PresentHost(this, flutterEngine.dartExecutor.binaryMessenger)
        // Score details › New window.
        ScoreWindowActivity.register(this, flutterEngine.dartExecutor.binaryMessenger)
        // Face gestures: a refused camera is allowed in the app's settings.
        AppSettings.register(this, flutterEngine.dartExecutor.binaryMessenger)
        bluetooth?.dispose()
        bluetooth = BluetoothSync(this, flutterEngine.dartExecutor.binaryMessenger)
        drive?.dispose()
        drive = DrivePicker(this, flutterEngine.dartExecutor.binaryMessenger)
        files?.dispose()
        files = FilePicker(this, flutterEngine.dartExecutor.binaryMessenger)
        // The home screen widget, Today's setlist.
        SetlistWidget.register(this, flutterEngine.dartExecutor.binaryMessenger)
        penHover = PenHover(flutterEngine.dartExecutor.binaryMessenger)
        // Files opened with, shared to or dropped on the app.
        IncomingFiles.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // Titles and contents pages read from a scan.
        TextReader.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        penHover?.watch(event)
        return super.dispatchGenericMotionEvent(event)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (bluetooth?.onRequestPermissionsResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    @Deprecated("Still how a FlutterActivity hears results.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (bluetooth?.onActivityResult(requestCode, resultCode) == true) return
        if (drive?.onActivityResult(requestCode, resultCode, data) == true) return
        if (files?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        present?.dispose()
        present = null
        bluetooth?.dispose()
        bluetooth = null
        drive?.dispose()
        drive = null
        files?.dispose()
        files = null
        penHover = null
        IncomingFiles.detach(flutterEngine?.dartExecutor?.binaryMessenger)
        super.onDestroy()
    }
}
