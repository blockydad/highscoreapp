package com.blockydad.highscoreapp

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * High Score Marquee, 4x2: personal bests on CRT glass, one game per page,
 * rotating (ViewFlipper) through the newest bests for the chosen system, or
 * for every system.
 */
class MarqueeWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val pending = goAsync()
        Thread {
            try {
                update(context, manager, ids)
            } finally {
                pending.finish()
            }
        }.start()
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val prefs = context.getSharedPreferences(Widgets.PREFS, Context.MODE_PRIVATE).edit()
        for (id in ids) prefs.remove(systemPref(id))
        prefs.apply()
    }

    companion object {
        /** Most pages per widget: each is a bitmap, and widget memory is capped. */
        private const val MAX_PAGES = 10

        fun systemPref(id: Int) = "marquee_system_$id"

        fun systemFor(context: Context, id: Int): String? =
            context.getSharedPreferences(Widgets.PREFS, Context.MODE_PRIVATE)
                .getString(systemPref(id), null)

        fun setSystem(context: Context, id: Int, system: String?) {
            val prefs = context.getSharedPreferences(Widgets.PREFS, Context.MODE_PRIVATE).edit()
            if (system == null) prefs.remove(systemPref(id)) else prefs.putString(systemPref(id), system)
            prefs.apply()
        }

        private fun readGames(context: Context): List<MarqueeRenderer.Entry> {
            val file = Widgets.feedFile(context)
            if (!file.exists()) return emptyList()
            return try {
                val games = JSONObject(file.readText()).getJSONArray("games")
                (0 until games.length()).map { i ->
                    val g = games.getJSONObject(i)
                    MarqueeRenderer.Entry(
                        system = g.optString("system"),
                        systemName = g.optString("systemName"),
                        name = g.optString("name"),
                        score = g.optString("score"),
                        date = g.optString("date"),
                        art = if (g.isNull("art")) null else g.optString("art"),
                    )
                }
            } catch (e: Exception) {
                emptyList()
            }
        }

        fun update(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val all = readGames(context)
            val renderer = MarqueeRenderer(context)
            for (id in ids) {
                val system = systemFor(context, id)
                val games = all.filter { system == null || it.system == system }.take(MAX_PAGES)
                val views = RemoteViews(context.packageName, R.layout.widget_marquee)
                views.removeAllViews(R.id.marquee_flipper)
                val pages = if (games.isEmpty()) {
                    listOf(renderer.renderEmpty())
                } else {
                    games.mapIndexed { i, g -> renderer.render(g, i, games.size) }
                }
                for (bitmap in pages) {
                    val page = RemoteViews(context.packageName, R.layout.widget_marquee_page)
                    page.setImageViewBitmap(R.id.marquee_page, bitmap)
                    views.addView(R.id.marquee_flipper, page)
                }
                views.setOnClickPendingIntent(R.id.widget_root, Widgets.openAppIntent(context))
                manager.updateAppWidget(id, views)
            }
        }
    }
}
