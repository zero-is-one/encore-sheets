package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.util.Log
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Android's file picker for lib/core/library/pick_files.dart. The picked
 * files are copied to the cache piece by piece, however large they are,
 * under their own names (the importer goes by the extension), and their
 * paths sent back; null when cancelled. It opens in the folder files were
 * last picked from.
 */
class FilePicker(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "encore/file_picker")
    private var pending: MethodChannel.Result? = null
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pick(
                    mimeTypes(
                        call.argument<List<String>>("mimeTypes").orEmpty(),
                        call.argument<List<String>>("extensions").orEmpty(),
                    ),
                    multiple = call.argument<Boolean>("multiple") == true,
                    toImport = call.argument<Boolean>("toImport") == true,
                    result,
                )
                else -> result.notImplemented()
            }
        }
    }

    /** [types] and those of [extensions], as far as Android knows them. */
    private fun mimeTypes(types: List<String>, extensions: List<String>): List<String> {
        val map = MimeTypeMap.getSingleton()
        return (types + extensions.mapNotNull { map.getMimeTypeFromExtension(it) }).distinct()
    }

    private fun pick(
        types: List<String>,
        multiple: Boolean,
        toImport: Boolean,
        result: MethodChannel.Result,
    ) {
        // Tapped twice: the picker is opening for the first tap.
        if (pending != null) return result.success(null)
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            type = types.singleOrNull() ?: "*/*"
            if (types.size > 1) putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
            lastPicked()?.let { putExtra(DocumentsContract.EXTRA_INITIAL_URI, it) }
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        pending = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, if (toImport) REQUEST_IMPORT else REQUEST)
        } catch (e: Exception) {
            pending = null
            result.error("unavailable", e.message, null)
        }
    }

    /**
     * The file last picked: Android's picker opens in its folder, or where
     * it was last used if that's gone.
     */
    private fun lastPicked(): Uri? = prefs().getString(LAST, null)?.let(Uri::parse)

    private fun remember(uris: List<Uri>) {
        val uri = uris.firstOrNull { DocumentsContract.isDocumentUri(activity, it) } ?: return
        prefs().edit().putString(LAST, uri.toString()).apply()
    }

    private fun prefs() = activity.getSharedPreferences("file_picker", Context.MODE_PRIVATE)

    /** True if [requestCode] was this picker's. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST && requestCode != REQUEST_IMPORT) return false
        val result = pending
        pending = null
        val uris = if (resultCode == Activity.RESULT_OK) picked(data) else emptyList()
        remember(uris)
        if (result == null) {
            // The system closed the app behind the picker and made it again:
            // whoever asked is gone, but files to import can still come in as
            // those shared to the app do.
            if (requestCode == REQUEST_IMPORT && uris.isNotEmpty()) {
                IncomingFiles.receive(activity, uris) {}
            }
            return true
        }
        if (uris.isEmpty()) {
            result.success(null)
            return true
        }
        // A cloud app downloads a file when it's read: off the main thread.
        io.execute {
            val copies = mutableListOf<String>()
            try {
                for (uri in uris) copies += copy(uri)
                main.post { result.success(copies) }
            } catch (e: Exception) {
                Log.w("FilePicker", "could not read a file", e)
                for (path in copies) File(path).delete()
                main.post { result.error("read", e.message, null) }
            }
        }
        return true
    }

    private fun picked(data: Intent?): List<Uri> {
        val clip = data?.clipData ?: return listOfNotNull(data?.data)
        return (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }.distinct()
    }

    /**
     * Copies [uri] into a folder of its own in the cache, so two files of one
     * name both keep it; the same file picked again takes the same folder.
     */
    private fun copy(uri: Uri): String {
        val resolver = activity.contentResolver
        val dir = File(activity.cacheDir, UUID.nameUUIDFromBytes(uri.toString().toByteArray()).toString())
        dir.mkdirs()
        val file = File(dir, fileName(displayName(uri), resolver.getType(uri)))
        try {
            resolver.openInputStream(uri).use { input ->
                requireNotNull(input) { "no stream" }
                file.outputStream().use { input.copyTo(it) }
            }
        } catch (e: Exception) {
            // Not left behind half written.
            file.delete()
            throw e
        }
        return file.path
    }

    /** [name] made safe, with [mime]'s extension if it has none at all. */
    private fun fileName(name: String?, mime: String?): String {
        val given = name?.trim().orEmpty()
        // ("Op. 27" has none.)
        val named = EXTENSION.containsMatchIn(given)
        val ext = if (named) null else MimeTypeMap.getSingleton().getExtensionFromMimeType(mime)
        val full = if (ext == null) given else "${given.ifEmpty { "file" }}.$ext"
        // Whole, unless a file here can't be called that.
        val fits = full.toByteArray().size <= MAX_BYTES
        return IncomingFiles.fileName(full, mime, if (fits) MAX_BYTES else IncomingFiles.MAX_NAME)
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
        private const val LAST = "last"

        private const val REQUEST = 7331

        /** Files to import: these aren't lost when the app is made again. */
        private const val REQUEST_IMPORT = 7332

        /** A file name may have 255; an extension may still be added. */
        private const val MAX_BYTES = 240

        /** An extension at the end: letters and digits, not digits alone. */
        private val EXTENSION = Regex("\\.(?=\\d*[A-Za-z])[A-Za-z0-9]{1,16}$")
    }
}
