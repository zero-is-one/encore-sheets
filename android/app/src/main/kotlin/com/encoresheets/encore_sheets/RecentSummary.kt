package com.encoresheets.encore_sheets

import android.content.Context
import android.util.Log
import java.io.File
import org.json.JSONException
import org.json.JSONObject

/**
 * What the home screen widget shows, as the app last sent it: see
 * recent_summary.dart, which writes it. Kept on this device only.
 */
class RecentSummary private constructor(json: JSONObject) {
    /** [short] stands in for [sub] in a narrow column. */
    class Row(
        val title: String,
        val sub: String,
        val short: String,
        val progress: Int?,
        val link: String,
    )

    val scoresHeading: String = json.getString("scoresHeading")
    val setlistsHeading: String = json.getString("setlistsHeading")
    val scores: List<Row> = json.rows("scores")
    val setlists: List<Row> = json.rows("setlists")
    val message: String? = if (json.isNull("message")) null else json.getString("message")

    companion object {
        private fun file(context: Context) = File(context.noBackupFilesDir, "recent_widget.json")

        fun save(context: Context, json: String) {
            val file = file(context)
            val partial = File(file.path + ".partial")
            partial.writeText(json)
            if (!partial.renameTo(file)) file.writeText(json)
        }

        /** Null before the app has sent one. */
        fun load(context: Context): RecentSummary? {
            val file = file(context)
            if (!file.exists()) return null
            return try {
                RecentSummary(JSONObject(file.readText()))
            } catch (e: JSONException) {
                Log.w("Encore", "Could not read what the widget shows", e)
                null
            } catch (e: java.io.IOException) {
                Log.w("Encore", "Could not read what the widget shows", e)
                null
            }
        }

        private fun JSONObject.rows(key: String): List<Row> {
            val list = getJSONArray(key)
            return List(list.length()) {
                val row = list.getJSONObject(it)
                val sub = row.getString("sub")
                Row(
                    row.getString("title"),
                    sub,
                    row.optString("short", sub),
                    if (row.isNull("progress")) null else row.getInt("progress"),
                    row.getString("link"),
                )
            }
        }
    }
}
