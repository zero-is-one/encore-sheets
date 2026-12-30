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
 * The home screen widget, Recently played: the scores and setlists opened
 * last, as many as fit. The app sends what it shows ("encore/recent_widget",
 * recent_widget.dart); a tap on a row opens the app with an encore:// link.
 *
 * It keeps the name of what it once showed: home screens know it by that.
 */
class SetlistWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val summary = RecentSummary.load(context)
        for (id in ids) show(context, manager, id, summary)
    }

    /** Resized, or the device was turned. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = show(context, manager, id, RecentSummary.load(context))

    /** How many scores and setlists show, and whether they're side by side. */
    private class Fit(val scores: Int, val setlists: Int, val beside: Boolean = false)

    companion object {
        fun register(context: Context, messenger: BinaryMessenger) {
            val app = context.applicationContext
            MethodChannel(messenger, "encore/recent_widget").setMethodCallHandler { call, result ->
                val json = call.arguments as? String
                if (call.method != "show" || json == null) {
                    return@setMethodCallHandler result.notImplemented()
                }
                try {
                    RecentSummary.save(app, json)
                    // Null on a device without widgets.
                    val manager: AppWidgetManager? = AppWidgetManager.getInstance(app)
                    if (manager != null) {
                        val summary = RecentSummary.load(app)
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
            summary: RecentSummary?,
        ) = manager.updateAppWidget(id, views(context, manager.getAppWidgetOptions(id), summary))

        /** The widget drawn for each size it can have (upright, sideways). */
        private fun views(context: Context, options: Bundle, summary: RecentSummary?): RemoteViews {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                val sizes = options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                if (!sizes.isNullOrEmpty()) {
                    // RemoteViews takes at most 16 sizes.
                    return RemoteViews(
                        sizes.distinct().take(16).associateWith {
                            draw(context, summary, it.width, it.height)
                        },
                    )
                }
            }
            val narrow = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            val wide = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH)
            val low = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
            val high = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            // Not placed yet: its size from recent_widget.xml.
            if (low <= 0 || high <= 0 || narrow <= 0 || wide <= 0) {
                return draw(context, summary, 250f, 180f)
            }
            // Sideways it's wide and low, upright narrow and high.
            return RemoteViews(
                draw(context, summary, wide.toFloat(), low.toFloat()),
                draw(context, summary, narrow.toFloat(), high.toFloat()),
            )
        }

        private fun draw(
            context: Context,
            summary: RecentSummary?,
            width: Float,
            height: Float,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.recent_widget)
            views.setOnClickPendingIntent(android.R.id.background, open(context, null))
            // Before the app has run: the layout's own text.
            if (summary == null) return views
            views.setTextViewText(R.id.widget_message, summary.message)
            val empty = summary.scores.isEmpty() && summary.setlists.isEmpty()
            views.setViewVisibility(R.id.widget_message, if (empty) View.VISIBLE else View.GONE)
            views.removeAllViews(R.id.widget_first)
            views.removeAllViews(R.id.widget_second)
            val fit = fitting(context, summary, width, height)
            val second = if (fit.beside) View.VISIBLE else View.GONE
            views.setViewVisibility(R.id.widget_divider, second)
            views.setViewVisibility(R.id.widget_second, second)
            // Padding, the divider and its margins, over two columns.
            val column = if (fit.beside) (width - 49) / 2 else width - 24
            if (fit.scores > 0) {
                views.addView(R.id.widget_first, heading(context, summary.scoresHeading))
                for (row in summary.scores.take(fit.scores)) {
                    views.addView(R.id.widget_first, score(context, row, column))
                }
            }
            if (fit.setlists > 0) {
                val list = if (fit.beside) R.id.widget_second else R.id.widget_first
                val under = fit.scores > 0 && !fit.beside
                views.addView(list, heading(context, summary.setlistsHeading, under))
                for (row in summary.setlists.take(fit.setlists)) {
                    views.addView(list, setlist(context, row))
                }
            }
            return views
        }

        /** [under] leaves a gap above it, after the rows of the other list. */
        private fun heading(context: Context, text: String, under: Boolean = false): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.recent_widget_heading)
            views.setTextViewText(R.id.widget_heading, text)
            views.setViewVisibility(R.id.widget_gap, if (under) View.VISIBLE else View.GONE)
            return views
        }

        private fun score(context: Context, row: RecentSummary.Row, width: Float): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.recent_widget_score)
            val narrow = width < 220
            fill(context, views, row, if (narrow) row.short else row.sub)
            if (row.progress != null && !narrow) {
                views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
                views.setProgressBar(R.id.widget_progress, 100, row.progress, false)
            }
            return views
        }

        private fun setlist(context: Context, row: RecentSummary.Row): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.recent_widget_setlist)
            fill(context, views, row, row.sub)
            return views
        }

        private fun fill(context: Context, views: RemoteViews, row: RecentSummary.Row, sub: String) {
            views.setTextViewText(R.id.widget_row_title, row.title)
            views.setTextViewText(R.id.widget_row_sub, sub)
            views.setViewVisibility(R.id.widget_row_sub, if (sub.isEmpty()) View.GONE else View.VISIBLE)
            views.setOnClickPendingIntent(R.id.widget_row, open(context, row.link))
        }

        /**
         * What fits in [width] by [height] dp: scores over setlists when it's
         * tall, else side by side, else scores alone. A list on its own gets
         * all of it. The heights are those in widget_styles.xml, taller when
         * the device's text is larger.
         */
        private fun fitting(
            context: Context,
            summary: RecentSummary,
            width: Float,
            height: Float,
        ): Fit {
            val scores = summary.scores.size
            val setlists = summary.setlists.size
            val heading = maxOf(24f, line(context, 11f))
            val row = maxOf(42f, line(context, 14f) + line(context, 12f) + 4)
            // At least one row, however low.
            val column = maxOf(1, ((height - 24 - heading) / row).toInt())
            if (scores == 0 || setlists == 0) {
                return Fit(minOf(scores, column), minOf(setlists, column))
            }
            val rows = ((height - 24 - 2 * heading - 8) / row).toInt()
            val beside = width >= 250
            if (width < 480 && rows >= (if (beside) 4 else 2)) {
                val some = minOf(setlists, maxOf(1, rows / 3))
                val first = minOf(scores, rows - some)
                return Fit(first, minOf(setlists, rows - first))
            }
            if (!beside) return Fit(minOf(scores, column), 0)
            return Fit(minOf(scores, column), minOf(setlists, column), beside = true)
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
         * device takes encore:// links too. Null opens the app as it was.
         * The flags bring the running app forward, as IncomingFilesActivity
         * does.
         */
        private fun open(context: Context, link: String?): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(if (link == null) Intent.ACTION_MAIN else Intent.ACTION_VIEW)
                .setData(link?.let(Uri::parse))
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
