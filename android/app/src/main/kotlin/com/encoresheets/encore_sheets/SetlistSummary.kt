package com.encoresheets.encore_sheets

import android.content.Context
import android.util.Log
import java.io.File
import org.json.JSONException
import org.json.JSONObject

/**
 * What the home screen widget shows, as the app last sent it: see
 * setlist_summary.dart, which writes it. Kept on this device only.
 */
class SetlistSummary private constructor(json: JSONObject) {
    class Piece(val title: String, val length: String?, val link: String)

    val title: String = json.getString("title")
    val open: String = json.getString("open")
    val message: String? = json.text("message")
    val pieces: List<Piece> = json.getJSONArray("pieces").let { list ->
        List(list.length()) {
            val p = list.getJSONObject(it)
            Piece(p.getString("title"), p.text("length"), p.getString("link"))
        }
    }

    /** The line under the pieces when the first n show, at n. */
    val more: List<String> = json.getJSONArray("more").let { list ->
        List(list.length()) { list.getString(it) }
    }

    companion object {
        private fun file(context: Context) = File(context.noBackupFilesDir, "setlist_widget.json")

        fun save(context: Context, json: String) {
            val file = file(context)
            val partial = File(file.path + ".partial")
            partial.writeText(json)
            if (!partial.renameTo(file)) file.writeText(json)
        }

        /** Null before the app has sent one. */
        fun load(context: Context): SetlistSummary? {
            val file = file(context)
            if (!file.exists()) return null
            return try {
                SetlistSummary(JSONObject(file.readText()))
            } catch (e: JSONException) {
                Log.w("Encore", "Could not read the widget's setlist", e)
                null
            } catch (e: java.io.IOException) {
                Log.w("Encore", "Could not read the widget's setlist", e)
                null
            }
        }

        private fun JSONObject.text(key: String): String? =
            if (isNull(key)) null else getString(key)
    }
}
