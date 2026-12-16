package com.encoresheets.encore_sheets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The home screen widget, Today's setlist: the setlist opened last, with as
 * many of its first pieces as fit. The app sends what it shows
 * ("encore/setlist_widget", setlist_widget.dart); taps open the app with an
 * encore:// link.
 */
class SetlistWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val summary = SetlistSummary.load(context)
        for (id in ids) show(context, manager, id, summary)
    }

    /** Resized, or the device was turned. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = show(context, manager, id, SetlistSummary.load(context))

    companion object {
        fun register(context: Context, messenger: BinaryMessenger) {
            val app = context.applicationContext
            MethodChannel(messenger, "encore/setlist_widget").setMethodCallHandler { call, result ->
                val json = call.arguments as? String
                if (call.method != "show" || json == null) {
                    return@setMethodCallHandler result.notImplemented()
                }
                try {
                    SetlistSummary.save(app, json)
                    // Null on a device without widgets.
                    val manager: AppWidgetManager? = AppWidgetManager.getInstance(app)
                    if (manager != null) {
                        val summary = SetlistSummary.load(app)
                        val ids = manager.getAppWidgetIds(ComponentName(app, SetlistWidget::class.java))
                        for (id in ids) show(app, manager, id, summary)
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("widget", e.message, null)
                }
            }
        }

        private fun show(
            context: Context,
            manager: AppWidgetManager,
            id: Int,
            summary: SetlistSummary?,
        ) = manager.updateAppWidget(id, views(context, manager.getAppWidgetOptions(id), summary))

        /** The widget drawn for each size it can have (upright, sideways). */
        private fun views(context: Context, options: Bundle, summary: SetlistSummary?): RemoteViews {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                val sizes = options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                if (!sizes.isNullOrEmpty()) {
                    // RemoteViews takes at most 16 sizes.
                    return RemoteViews(
                        sizes.distinct().take(16).associateWith { draw(context, summary, it.height) },
                    )
                }
            }
            val low = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
            val high = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            // Not placed yet: its size from setlist_widget.xml.
            if (low <= 0 || high <= 0) return draw(context, summary, 180f)
            return RemoteViews(
                draw(context, summary, low.toFloat()),
                draw(context, summary, high.toFloat()),
            )
        }

        private fun draw(context: Context, summary: SetlistSummary?, height: Float): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.setlist_widget)
            // Before the app has run: the layout's own text, and the list.
            val open = link(context, summary?.open ?: "encore://setlists")
            views.setOnClickPendingIntent(android.R.id.background, open)
            if (summary == null) return views
            views.setTextViewText(R.id.widget_title, summary.title)
            views.setTextViewText(R.id.widget_message, summary.message)
            views.setViewVisibility(
                R.id.widget_message,
                if (summary.message == null) View.GONE else View.VISIBLE,
            )
            val (shown, roomForMore) = fitting(context, summary, height)
            views.removeAllViews(R.id.widget_pieces)
            for (piece in summary.pieces.take(shown)) {
                views.addView(R.id.widget_pieces, row(context, piece))
            }
            val more = if (roomForMore) summary.more.getOrElse(shown) { "" } else ""
            views.setTextViewText(R.id.widget_more, more)
            views.setViewVisibility(
                R.id.widget_more,
                if (more.isEmpty()) View.GONE else View.VISIBLE,
            )
            return views
        }

        private fun row(context: Context, piece: SetlistSummary.Piece): RemoteViews {
            val layout =
                if (piece.length == null) R.layout.setlist_widget_slot
                else R.layout.setlist_widget_piece
            val row = RemoteViews(context.packageName, layout)
            row.setTextViewText(R.id.widget_piece_title, piece.title)
            if (piece.length != null) {
                row.setTextViewText(R.id.widget_piece_length, piece.length)
            }
            row.setOnClickPendingIntent(R.id.widget_piece, link(context, piece.link))
            return row
        }

        /**
         * How many pieces fit in [height] dp, and whether the line saying how
         * many more there are fits under them. The heights are those in
         * widget_styles.xml, taller when the device's text is larger.
         */
        private fun fitting(
            context: Context,
            summary: SetlistSummary,
            height: Float,
        ): Pair<Int, Boolean> {
            val count = summary.pieces.size
            if (count == 0) return 0 to false
            val room = height - 24 - maxOf(36f, line(context, 20f))
            val row = 4 + maxOf(40f, line(context, 15f))
            val all = (room / row).toInt()
            if (all >= count && summary.more.lastOrNull().isNullOrEmpty()) return count to false
            val withMore = ((room - 6 - line(context, 14f)) / row).toInt()
            // Very low: one piece says more than a count of them.
            return if (withMore < 1) 1 to false else minOf(withMore, count) to true
        }

        /** The height in dp of a line of [sp] text at the device's text size. */
        private fun line(context: Context, sp: Float): Float {
            val metrics = context.resources.displayMetrics
            val px = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sp, metrics)
            // Roomy enough for scripts with taller lines than Latin.
            return px / metrics.density * 1.4f
        }

        /**
         * Opens [link] in this app by name: another build of it on the
         * device takes encore:// links too. The flags bring the running app
         * forward, as IncomingFilesActivity does.
         */
        private fun link(context: Context, link: String): PendingIntent {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(link), context, MainActivity::class.java)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
            return PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}
