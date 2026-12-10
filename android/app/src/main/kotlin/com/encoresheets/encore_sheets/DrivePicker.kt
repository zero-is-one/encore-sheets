package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Import › Google Drive on Android: whether the Google Drive app is
 * installed and enabled, and picking files in the Drive app's own picker
 * (so the picker opens in Drive, not in recent files). The picked files
 * are copied to the cache and their paths sent back.
 */
class DrivePicker(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "encore/google_drive_app")
    private var pending: MethodChannel.Result? = null
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "installed" -> result.success(installed())
                "pick" -> pick(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun installed(): Boolean = try {
        activity.packageManager.getApplicationInfo(DRIVE, 0).enabled
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }

    /** Drive's own picker; "unavailable" when this Drive has none. */
    private fun pick(result: MethodChannel.Result) {
        if (pending != null) return result.error("busy", null, null)
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            setPackage(DRIVE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, MIME_TYPES)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        if (intent.resolveActivity(activity.packageManager) == null) {
            return result.error("unavailable", null, null)
        }
        pending = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST)
        } catch (e: Exception) {
            pending = null
            result.error("unavailable", e.message, null)
        }
    }

    /** True if [requestCode] was this picker's. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val result = pending ?: return true
        pending = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return true
        }
        val uris = buildList {
            val clip = data.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) add(clip.getItemAt(i).uri)
            } else {
                data.data?.let { add(it) }
            }
        }
        // Drive downloads a file when it's read: off the main thread.
        io.execute {
            val paths = try {
                copy(uris)
            } catch (e: Exception) {
                main.post { result.error("read", e.message, null) }
                return@execute
            }
            main.post { result.success(paths) }
        }
        return true
    }

    private fun copy(uris: List<Uri>): List<String> {
        val dir = File(activity.cacheDir, "drive_pick").apply {
            deleteRecursively()
            mkdirs()
        }
        return uris.mapIndexed { i, uri ->
            val name = displayName(uri) ?: "file-$i"
            // Its own folder each, so two files of one name both keep it.
            val file = File(File(dir, "$i").apply { mkdirs() }, name)
            activity.contentResolver.openInputStream(uri).use { input ->
                requireNotNull(input) { "no stream for $uri" }
                file.outputStream().use { input.copyTo(it) }
            }
            file.path
        }
    }

    private fun displayName(uri: Uri): String? =
        activity.contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null,
        )?.use { c ->
            if (c.moveToFirst()) c.getString(0)?.replace('/', '_') else null
        }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pending?.success(null)
        pending = null
        io.shutdown()
    }

    companion object {
        private const val DRIVE = "com.google.android.apps.docs"
        private const val REQUEST = 7321

        /** What the importer reads (the Dart side filters by name too). */
        private val MIME_TYPES = arrayOf(
            "application/pdf",
            "image/*",
            "text/plain",
            "application/zip",
            "application/octet-stream",
        )
    }
}
