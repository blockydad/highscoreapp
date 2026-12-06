package com.blockydad.highscoreapp

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

/** Quick Log, 1x1: the flaming joystick and "+ LOG". Opens Add game. */
class QuickLogWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        quickLogUpdate(context, manager, ids, R.layout.widget_quick_log)
}

/** Quick Log, 4x1: the logo (opens the app) and a "+ADD TO JOURNAL" field (opens Add game). */
class QuickLogBarWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_log_bar)
            // The logo opens the app as usual; the field opens Add game.
            views.setOnClickPendingIntent(R.id.quick_log_logo, Widgets.openAppIntent(context))
            views.setOnClickPendingIntent(R.id.quick_log_field, Widgets.addGameIntent(context))
            manager.updateAppWidget(id, views)
        }
    }
}

private fun quickLogUpdate(context: Context, manager: AppWidgetManager, ids: IntArray, layout: Int) {
    for (id in ids) {
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(R.id.widget_root, Widgets.addGameIntent(context))
        manager.updateAppWidget(id, views)
    }
}
