package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import kotlin.concurrent.thread

/**
 * Import › Google Drive on Android: whether the Google Drive app is
 * installed and enabled, and picking files in Android's file picker,
 * opened in Drive. (The Drive app's own picker takes one file at a time,
 * whatever it's asked.) "pick" answers with the files' names, "files" with
 * their paths in the cache once Drive has given them all (see [FileCopies]).
 */
class DrivePicker(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "encore/google_drive_app")
    private var pending: MethodChannel.Result? = null
    private var copies: FileCopies? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "installed" -> result.success(installed())
                "pick" -> pick(result)
                "files" -> copies?.files(result) ?: result.success(null)
                "cancel" -> {
                    copies?.cancel()
                    result.success(null)
                }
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
        if (uris.isEmpty()) {
            result.success(null)
            return true
        }
        copies?.cancel()
        // Its own folder: a cancelled one may still be letting go of its files.
        val root = File(activity.cacheDir, "drive_pick")
        root.listFiles()?.let { old -> thread { old.forEach { it.deleteRecursively() } } }
        val dir = File(root, UUID.randomUUID().toString())
        copies = FileCopies(
            activity,
            uris,
            name = ::nameOf,
            // Two files of one name both keep it.
            folder = { File(dir, UUID.randomUUID().toString()) },
            onNamed = { result.success(it.names) },
            onProgress = { _, done -> channel.invokeMethod("progress", done) },
        ).also { it.start() }
        return true
    }

    /** [uri]'s name. Drive's often lack an extension; the type gives it. */
    private fun nameOf(uri: Uri): String =
        IncomingFiles.fileName(displayName(uri), activity.contentResolver.getType(uri))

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
        copies?.cancel()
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
