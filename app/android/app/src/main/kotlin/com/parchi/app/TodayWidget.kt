package com.parchi.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.TimeZone

/**
 * Home screen "Today" widget (V2-F). Dart builds the content (translated,
 * money formatted, theme colours) and sends it on `parchi/widget`; this
 * class only stores and draws it. No customer names, phones or addresses
 * are ever stored here. Numbers from an earlier day are never shown: the
 * widget asks to open the app instead.
 */
class TodayWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, render(context))
    }

    companion object {
        private const val PREFS = "pally_widget"
        private val TEXT_KEYS =
            listOf("day", "title", "count", "countLabel", "next", "collect", "newOrder", "stale")

        /** Saves [data] from Dart (null clears it, e.g. after sign-out) and redraws. */
        fun save(context: Context, data: Map<*, *>?) {
            val edit = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear()
            if (data != null) {
                for (key in TEXT_KEYS) (data[key] as? String)?.let { edit.putString(key, it) }
                edit.putBoolean("rtl", data["rtl"] == true)
                for (mode in listOf("light", "dark")) {
                    val colours = data[mode] as? Map<*, *> ?: continue
                    for ((name, value) in colours) {
                        (value as? Number)?.let { edit.putInt("$mode.$name", it.toInt()) }
                    }
                }
            }
            edit.apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TodayWidget::class.java))
            for (id in ids) manager.updateAppWidget(id, render(context))
        }

        /** Karachi date as Dart writes it: `y-m-d`, no zero padding. */
        private fun karachiToday(): String {
            val c = Calendar.getInstance(TimeZone.getTimeZone("Asia/Karachi"))
            return "${c.get(Calendar.YEAR)}-${c.get(Calendar.MONTH) + 1}-${c.get(Calendar.DAY_OF_MONTH)}"
        }

        private fun render(context: Context): RemoteViews {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.today_widget)
            val night = (context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
            val mode = if (night) "dark" else "light"
            fun colour(name: String, fallback: Int) = p.getInt("$mode.$name", fallback)

            val bg = colour("bg", if (night) 0xFF211814.toInt() else 0xFFFFFDF9.toInt())
            val ink = colour("ink", if (night) 0xFFF3E9DF.toInt() else 0xFF2B1D16.toInt())
            val muted = colour("muted", if (night) 0xFFB9A89A.toInt() else 0xFF6F5A4D.toInt())
            val brand = colour("brand", 0xFFC2410C.toInt())
            val onBrand = colour("onBrand", 0xFFFFFFFF.toInt())

            views.setInt(R.id.widget_bg, "setColorFilter", bg)
            views.setInt(R.id.widget_button_bg, "setColorFilter", brand)
            views.setInt(
                R.id.widget_root, "setLayoutDirection",
                if (p.getBoolean("rtl", false)) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR,
            )
            for (id in listOf(R.id.widget_title, R.id.widget_count)) views.setTextColor(id, ink)
            for (id in listOf(R.id.widget_count_label, R.id.widget_next, R.id.widget_collect, R.id.widget_stale)) {
                views.setTextColor(id, muted)
            }
            views.setTextColor(R.id.widget_button, onBrand)

            views.setTextViewText(R.id.widget_title, p.getString("title", null) ?: "Pally")
            views.setTextViewText(R.id.widget_button, p.getString("newOrder", null) ?: "+")

            val fresh = p.getString("day", null) == karachiToday()
            val shown = if (fresh) View.VISIBLE else View.GONE
            for (id in listOf(R.id.widget_count_row, R.id.widget_next)) views.setViewVisibility(id, shown)
            views.setViewVisibility(R.id.widget_stale, if (fresh) View.GONE else View.VISIBLE)
            if (fresh) {
                views.setTextViewText(R.id.widget_count, p.getString("count", "0"))
                views.setTextViewText(R.id.widget_count_label, p.getString("countLabel", ""))
                views.setTextViewText(R.id.widget_next, p.getString("next", ""))
                val collect = p.getString("collect", null)
                views.setViewVisibility(R.id.widget_collect, if (collect == null) View.GONE else View.VISIBLE)
                views.setTextViewText(R.id.widget_collect, collect ?: "")
            } else {
                views.setViewVisibility(R.id.widget_collect, View.GONE)
                views.setTextViewText(R.id.widget_stale, p.getString("stale", null) ?: "Open Pally")
            }

            // Tap anywhere → Today; the button → the new order form (deep link).
            val open = Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(context, 0, open, FLAGS),
            )
            val newOrder = Intent(Intent.ACTION_VIEW, Uri.parse("parchi://app/orders/new"))
                .setClass(context, MainActivity::class.java)
            views.setOnClickPendingIntent(
                R.id.widget_button_area,
                PendingIntent.getActivity(context, 1, newOrder, FLAGS),
            )
            return views
        }

        private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    }
}
