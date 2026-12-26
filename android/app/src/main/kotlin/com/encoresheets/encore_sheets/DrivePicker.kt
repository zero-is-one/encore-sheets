package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Import › Google Drive on Android: whether the Google Drive app is
 * installed and enabled, and picking files in Android's file picker,
 * opened in Drive. (The Drive app's own picker takes one file at a time,
 * whatever it's asked.) The picked files are copied to the cache and
 * their paths sent back, with how many couldn't be read.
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

    /** Android's file picker, in Drive; "unavailable" when there is none. */
    private fun pick(result: MethodChannel.Result) {
        if (pending != null) return result.error("busy", null, null)
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, MIME_TYPES)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            putExtra(DocumentsContract.EXTRA_INITIAL_URI, driveRoot())
            addCategory(Intent.CATEGORY_OPENABLE)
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

    /**
     * Where the picker opens: the top of Drive, in the account last picked
     * from. Drive numbers its accounts from 1, which isn't documented: if
     * that ever changes, the picker opens where it was last used instead.
     */
    private fun driveRoot(): Uri = DocumentsContract.buildRootUri(
        DRIVE_FILES,
        prefs().getString(ACCOUNT, null) ?: "1",
    )

    /** Keeps the Drive account [uris] came from, for [driveRoot]. */
    private fun rememberAccount(uris: List<Uri>) {
        val uri = uris.firstOrNull { it.authority == DRIVE_FILES } ?: return
        if (!DocumentsContract.isDocumentUri(activity, uri)) return
        // A Drive file's id starts with its account: "acc=1;…".
        val account = ACCOUNT_IN_ID.find(DocumentsContract.getDocumentId(uri)) ?: return
        prefs().edit().putString(ACCOUNT, account.groupValues[1]).apply()
    }

    private fun prefs() = activity.getSharedPreferences("drive_picker", Context.MODE_PRIVATE)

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
        rememberAccount(uris)
        // Drive downloads a file when it's read: off the main thread.
        io.execute {
            val paths = try {
                copy(uris)
            } catch (e: Exception) {
                main.post { result.error("read", e.message, null) }
                return@execute
            }
            main.post {
                result.success(mapOf("files" to paths, "failed" to uris.size - paths.size))
            }
        }
        return true
    }

    private fun copy(uris: List<Uri>): List<String> {
        val dir = File(activity.cacheDir, "drive_pick").apply {
            deleteRecursively()
            mkdirs()
        }
        var failure: Exception? = null
        val paths = uris.mapIndexedNotNull { i, uri ->
            try {
                copy(uri, File(dir, "$i").apply { mkdirs() })
            } catch (e: Exception) {
                // One that can't be read doesn't lose the others.
                Log.w("DrivePicker", "could not read a file", e)
                failure = e
                null
            }
        }
        if (paths.isEmpty()) failure?.let { throw it }
        return paths
    }

    /** Copies [uri] into [dir], a folder of its own: two files of one name both keep it. */
    private fun copy(uri: Uri, dir: File): String {
        val resolver = activity.contentResolver
        // Drive's names often lack an extension; the type gives it.
        val file = File(dir, IncomingFiles.fileName(displayName(uri), resolver.getType(uri)))
        resolver.openInputStream(uri).use { input ->
            requireNotNull(input) { "no stream" }
            file.outputStream().use { input.copyTo(it) }
        }
        return file.path
    }

    private fun displayName(uri: Uri): String? =
        activity.contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null,
        )?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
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

        /** Drive's files, as Android's picker lists them. */
        private const val DRIVE_FILES = "com.google.android.apps.docs.storage"
        private const val ACCOUNT = "account"
        private val ACCOUNT_IN_ID = Regex("^acc=(\\d+);")

        /**
         * What the importer reads (the Dart side filters by name too). The
         * picker grays out everything else.
         */
        private val MIME_TYPES = arrayOf(
            "application/pdf",
            "image/*",
            "text/*",
            "application/xml",
            "application/vnd.recordare.musicxml",
            "application/vnd.recordare.musicxml+xml",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "application/zip",
            "application/octet-stream",
        )
    }
}
