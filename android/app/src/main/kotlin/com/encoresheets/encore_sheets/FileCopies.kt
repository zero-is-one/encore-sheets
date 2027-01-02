package com.encoresheets.encore_sheets

import android.content.Context
import android.net.Uri
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Copies [uris], files another app gives, to this device, a few at once. A
 * cloud app downloads a file when it's read, so many take a while: their
 * names come first ([onNamed]), then how many are in ([onProgress]), then
 * [onEnd] with the paths, in order (null for one that couldn't be read), or
 * null when [cancel]led.
 *
 * [name] and [folder] say what a copy is called and where it goes; [name]
 * is asked off the main thread and may throw for a file not to be read.
 * Everything else is on the main thread. See coming_files.dart.
 */
class FileCopies(
    context: Context,
    private val uris: List<Uri>,
    private val name: (Uri) -> String,
    private val folder: (Uri) -> File,
    private val onNamed: (FileCopies) -> Unit,
    private val onProgress: (FileCopies, Int) -> Unit,
    private val onEnd: (FileCopies, List<String?>?) -> Unit = { _, _ -> },
) {
    private val resolver = context.applicationContext.contentResolver

    /** Its own: an app that never gives a file holds up nobody else's. */
    private val io = Executors.newFixedThreadPool(AT_ONCE)
    private val stop = CancellationSignal()
    private val named = MutableList(uris.size) { "" }
    private val copied = MutableList<String?>(uris.size) { null }
    private var left = uris.size
    private var asked: MethodChannel.Result? = null

    /** The files' names, "" for one that can't be read. */
    val names: List<String> get() = named.toList()

    /** What's copied so far. */
    val paths: List<String> get() = copied.filterNotNull()

    var ended = false
        private set

    fun start() {
        uris.forEachIndexed { i, uri ->
            read({ name(uri) }) {
                named[i] = it ?: ""
                if (--left == 0) copyAll()
            }
        }
    }

    private fun copyAll() {
        left = uris.size
        uris.forEachIndexed { i, uri ->
            val name = named[i]
            read({ if (name.isEmpty()) null else copy(uri, folder(uri), name) }) {
                copied[i] = it
                left--
                onProgress(this, uris.size - left)
                if (left == 0) end(copied.toList())
            }
        }
        onNamed(this)
    }

    /** Runs [work] off the main thread, then [then] with what it gave; null if it failed. */
    private fun read(work: () -> String?, then: (String?) -> Unit) = io.execute {
        val got = try {
            stop.throwIfCanceled()
            work()
        } catch (e: Exception) {
            // One that can't be read doesn't lose the others.
            if (!stop.isCanceled) Log.w("FileCopies", "could not read a file", e)
            null
        }
        main.post { if (!ended) then(got) }
    }

    /** Copies [uri] piece by piece, however large; under its name once whole. */
    private fun copy(uri: Uri, dir: File, name: String): String {
        dir.mkdirs()
        val part = File(dir, "${UUID.randomUUID()}.part")
        try {
            val source = requireNotNull(resolver.openAssetFileDescriptor(uri, "r", stop)) { "no file" }
            source.createInputStream().use { input ->
                part.outputStream().use { output ->
                    val piece = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(piece)
                        if (n < 0) break
                        stop.throwIfCanceled()
                        output.write(piece, 0, n)
                    }
                }
            }
            val file = File(dir, name)
            check(part.renameTo(file)) { "could not name the copy" }
            return file.path
        } finally {
            part.delete()
        }
    }

    /** Answers [result] with the paths once all are in; null when cancelled. */
    fun files(result: MethodChannel.Result) {
        asked?.success(null)
        asked = null
        if (!ended) {
            asked = result
        } else {
            result.success(if (stop.isCanceled) null else copied.toList())
        }
    }

    /** Stops, without waiting for the app that gives the files. */
    fun cancel() {
        if (ended) return
        stop.cancel()
        end(null)
    }

    private fun end(paths: List<String?>?) {
        ended = true
        io.shutdown()
        asked?.success(paths)
        asked = null
        onEnd(this, paths)
    }

    private companion object {
        /** How many files are read at once. */
        const val AT_ONCE = 4
        val main = Handler(Looper.getMainLooper())
    }
}
