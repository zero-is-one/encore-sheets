package com.encoresheets.encore_sheets

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Files other apps open with, share to or drop on this one
 * ("encore/incoming_files", see incoming_files.dart).
 * [IncomingFilesActivity] and [IncomingDrop] receive them; they are copied
 * to the cache, as the right to read them doesn't last, and kept here until
 * the app takes them, which may be before it runs. Those still being copied
 * can be taken by name ("takeComing"), so the app can show how far they are.
 * All state is touched on the main thread only.
 */
object IncomingFiles {
    private val io = Executors.newSingleThreadExecutor()
    private var channel: MethodChannel? = null
    private var messenger: BinaryMessenger? = null
    private val waiting = mutableListOf<String>()
    private var failed = 0

    /** Still being copied, their names known. */
    private val coming = mutableListOf<FileCopies>()

    /** The ones the app took by name last. */
    private var taken: FileCopies? = null
    private var cleared = false

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        clearOld(app)
        this.messenger = messenger
        channel = MethodChannel(messenger, "encore/incoming_files").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        result.success(mapOf("files" to waiting.toList(), "failed" to failed))
                        waiting.clear()
                        failed = 0
                    }
                    "takeComing" -> {
                        val next = coming.firstOrNull()
                        if (next != null) {
                            coming.remove(next)
                            taken = next
                        }
                        result.success(next?.names)
                    }
                    "files" -> taken?.files(result) ?: result.success(null)
                    "cancel" -> {
                        taken?.cancel()
                        result.success(null)
                    }
                    "done" -> {
                        val paths = (call.arguments as? List<*>).orEmpty().filterIsInstance<String>()
                        io.execute { remove(app, paths) }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /** [messenger]'s engine goes; a newer one may be attached already. */
    fun detach(messenger: BinaryMessenger?) {
        if (messenger == null || messenger !== this.messenger) return
        this.messenger = null
        channel?.setMethodCallHandler(null)
        channel = null
        // For the next one.
        taken?.let { if (!it.ended) coming.add(0, it) }
        taken = null
    }

    /** Copies [uris], then calls [copied] on the main thread. */
    fun receive(context: Context, uris: List<Uri>, copied: () -> Unit) {
        val app = context.applicationContext
        clearOld(app)
        FileCopies(
            app,
            uris,
            name = { uri ->
                check(readable(app, uri)) { "not a file to read: ${uri.scheme}" }
                fileName(displayName(app.contentResolver, uri), app.contentResolver.getType(uri))
            },
            // Each copy has a folder of its own, so it keeps its name.
            folder = { File(inbox(app), UUID.randomUUID().toString()) },
            onNamed = {
                coming += it
                channel?.invokeMethod("arrived", null)
            },
            onProgress = { copies, done ->
                if (copies === taken) channel?.invokeMethod("progress", done)
            },
            onEnd = { copies, paths ->
                if (paths == null) {
                    val some = copies.paths
                    io.execute { remove(app, some) }
                } else if (coming.remove(copies)) {
                    waiting += paths.filterNotNull()
                    failed += paths.count { it == null }
                    channel?.invokeMethod("arrived", null)
                }
                copied()
            },
        ).start()
    }

    /** Files are dragged over the window, or no longer. */
    fun setDragging(dragging: Boolean) {
        channel?.invokeMethod("dragging", dragging)
    }

    private fun inbox(context: Context) = File(context.cacheDir, "incoming")

    /** Once per process: copies an earlier run left behind. */
    private fun clearOld(context: Context) {
        if (cleared) return
        cleared = true
        // Only those: new ones may come in meanwhile.
        val old = inbox(context).listFiles() ?: return
        io.execute { old.forEach { it.deleteRecursively() } }
    }

    /** Any app can send these: never one that points back at our own data. */
    private fun readable(context: Context, uri: Uri): Boolean = when (uri.scheme) {
        ContentResolver.SCHEME_CONTENT ->
            uri.authority?.substringAfterLast('@')?.startsWith(context.packageName) == false
        ContentResolver.SCHEME_FILE -> uri.path?.let { path ->
            val real = File(path).canonicalPath
            listOf(context.dataDir, File("/proc")).none {
                real.startsWith(it.canonicalPath + File.separator)
            }
        } == true
        else -> false
    }

    private fun displayName(resolver: ContentResolver, uri: Uri): String? {
        val name = try {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        } catch (e: Exception) {
            null
        }
        return name ?: uri.lastPathSegment?.substringAfterLast('/')
    }

    /**
     * A safe file name for [name]. The importer goes by the extension, so
     * one that's missing is added from the file's [mime] type. One longer than
     * [max] is cut short.
     */
    internal fun fileName(name: String?, mime: String?, max: Int = MAX_NAME): String {
        val clean = name.orEmpty().replace(Regex("[/\\\\\\p{Cntrl}]"), "_").trim().trimStart('.')
        val base = clean.ifEmpty { "file" }
        val known = EXTENSIONS[mime?.lowercase()]
        val ext = base.substringAfterLast('.', "").lowercase()
        // ("Op.27" has no extension of a PDF.)
        val full = if (known == null || ext in known) base else "$base.${known.first()}"
        if (full.length <= max) return full
        // (The longest one the app opens is "encoresetlist".)
        val end = full.substringAfterLast('.', "").take(16)
        return full.take(max - end.length - 1) + "." + end
    }

    private fun remove(context: Context, paths: List<String>) {
        val inbox = inbox(context).canonicalFile
        for (path in paths) {
            val dir = File(path).canonicalFile.parentFile ?: continue
            if (dir.parentFile == inbox) dir.deleteRecursively()
        }
    }

    /** Short enough for 255 bytes in any script. */
    internal const val MAX_NAME = 80

    /** The extensions that go with a type; the first is added when missing. */
    private val EXTENSIONS = mapOf(
        "application/pdf" to listOf("pdf"),
        "image/jpeg" to listOf("jpg", "jpeg"),
        "image/png" to listOf("png"),
        "image/tiff" to listOf("tif", "tiff"),
        "image/gif" to listOf("gif"),
        "image/bmp" to listOf("bmp"),
        "image/x-ms-bmp" to listOf("bmp"),
        "image/webp" to listOf("webp"),
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document" to
            listOf("docx", "docm", "dotx"),
        "application/vnd.recordare.musicxml+xml" to listOf("musicxml", "xml"),
        "application/vnd.recordare.musicxml" to listOf("mxl"),
        "text/vnd.abc" to listOf("abc"),
    )
}
