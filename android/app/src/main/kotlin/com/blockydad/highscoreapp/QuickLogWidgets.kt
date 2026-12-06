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

/** Quick Log, 4x1: the logo and a "+ADD TO JOURNAL" field. Opens Add game. */
class QuickLogBarWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        quickLogUpdate(context, manager, ids, R.layout.widget_quick_log_bar)
}

private fun quickLogUpdate(context: Context, manager: AppWidgetManager, ids: IntArray, layout: Int) {
    for (id in ids) {
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(R.id.widget_root, Widgets.addGameIntent(context))
        manager.updateAppWidget(id, views)
    }
}
