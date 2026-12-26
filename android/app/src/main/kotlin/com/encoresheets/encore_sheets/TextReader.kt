package com.encoresheets.encore_sheets

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.googlecode.tesseract.android.TessBaseAPI
import com.googlecode.tesseract.android.TessBaseAPI.PageIteratorLevel
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Reads the words printed in a picture ("encore/text_reader", see
 * lib/core/text_reader/) with Tesseract, on the device. One picture at a
 * time, off the UI thread. English data comes with the app.
 */
object TextReader {
    private const val TAG = "EncoreTextReader"
    private const val LANGUAGE = "eng"

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun register(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        MethodChannel(messenger, "encore/text_reader").setMethodCallHandler { call, result ->
            if (call.method != "read") return@setMethodCallHandler result.notImplemented()
            val gray = call.argument<ByteArray>("gray")
            val width = call.argument<Int>("width") ?: 0
            val height = call.argument<Int>("height") ?: 0
            val list = call.argument<Boolean>("list") ?: false
            if (gray == null || width <= 0 || height <= 0 || gray.size < width * height) {
                return@setMethodCallHandler result.success(null)
            }
            worker.execute {
                val words = try {
                    read(app, gray, width, height, list)
                } catch (e: Exception) {
                    Log.w(TAG, "couldn't read text", e)
                    null
                } catch (e: LinkageError) {
                    Log.w(TAG, "no text recognition on this device", e)
                    null
                }
                main.post { result.success(words) }
            }
        }
    }

    /**
     * One word a line, as text_reader.h has them; null when it can't read.
     * [list]: a contents page. Looking for columns and pictures in one loses
     * the short page numbers at its edge.
     */
    private fun read(
        context: Context,
        gray: ByteArray,
        width: Int,
        height: Int,
        list: Boolean,
    ): String? {
        val tess = TessBaseAPI()
        try {
            if (!tess.init(dataFolder(context).path, LANGUAGE)) return null
            tess.pageSegMode = if (list) {
                TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK
            } else {
                TessBaseAPI.PageSegMode.PSM_AUTO
            }
            tess.setImage(gray, width, height, 1, width)
            tess.getUTF8Text()
            val words = tess.resultIterator ?: return ""
            val out = StringBuilder()
            try {
                val level = PageIteratorLevel.RIL_WORD
                words.begin()
                do {
                    val word = words.getUTF8Text(level)?.trim()
                    if (word.isNullOrEmpty()) continue
                    val box = words.getBoundingRect(level)
                    out.append(box.left).append('\t').append(box.top).append('\t')
                        .append(box.right).append('\t').append(box.bottom).append('\t')
                        .append(words.confidence(level).toInt()).append('\t')
                        .append(word).append('\n')
                } while (words.next(level))
            } finally {
                words.delete()
            }
            return out.toString()
        } finally {
            tess.recycle()
        }
    }

    /** Tesseract reads its data from a file: copied out of the app once per version of it. */
    private fun dataFolder(context: Context): File {
        val root = File(context.noBackupFilesDir, "tesseract")
        val data = File(root, "tessdata/$LANGUAGE.traineddata")
        val asset = "tessdata/$LANGUAGE.traineddata"
        val installed = context.packageManager.getPackageInfo(context.packageName, 0).lastUpdateTime
        if (!data.exists() || data.lastModified() < installed) {
            data.parentFile?.mkdirs()
            // Whole or not at all, should the app be closed meanwhile.
            val part = File(data.path + ".part")
            context.assets.open(asset).use { from -> part.outputStream().use { from.copyTo(it) } }
            if (!part.renameTo(data)) throw java.io.IOException("couldn't keep the text data")
        }
        return root
    }
}
