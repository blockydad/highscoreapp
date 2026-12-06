package com.blockydad.highscoreapp

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Path
import java.io.File

/** Shared bits for the home-screen widgets. */
object Widgets {
    const val CHANNEL = "attractmode/widgets"
    const val ACTION_ADD_GAME = "com.blockydad.highscoreapp.ADD_GAME"
    const val PREFS = "attract_mode_widgets"

    /** Opens the app straight to the Add game sheet. */
    fun addGameIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_ADD_GAME
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            context, 1, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** Opens the app normally. */
    fun openAppIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        return PendingIntent.getActivity(
            context, 2, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** The feed the app writes (path_provider's documents directory). */
    fun feedFile(context: Context): File =
        File(context.getDir("flutter", Context.MODE_PRIVATE), "widgets/feed.json")

    /** Redraws every High Score Marquee. */
    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, MarqueeWidget::class.java))
        if (ids.isNotEmpty()) Thread { MarqueeWidget.update(context, manager, ids) }.start()
    }

    /** The flaming joystick (same geometry as the app's logo), in its own units. */
    fun joystickPath(): Path = Path().apply {
            moveTo(50f, 150f)
            lineTo(190f, 150f)
            quadTo(204f, 150f, 204f, 164f)
            lineTo(204f, 176f)
            quadTo(204f, 190f, 190f, 190f)
            lineTo(50f, 190f)
            quadTo(36f, 190f, 36f, 176f)
            lineTo(36f, 164f)
            quadTo(36f, 150f, 50f, 150f)
            close()
            moveTo(54f, 150f)
            quadTo(54f, 138f, 66f, 138f)
            lineTo(78f, 138f)
            quadTo(90f, 138f, 90f, 150f)
            moveTo(100f, 150f)
            quadTo(102f, 132f, 120f, 132f)
            quadTo(138f, 132f, 140f, 150f)
            moveTo(113f, 133f)
            lineTo(113f, 77f)
            moveTo(127f, 133f)
            lineTo(127f, 77f)
            moveTo(120f, 78f)
            quadTo(98f, 78f, 98f, 56f)
            quadTo(98f, 34f, 120f, 34f)
            quadTo(142f, 34f, 142f, 56f)
            quadTo(142f, 78f, 120f, 78f)
            close()
            moveTo(132f, 37f)
            quadTo(176f, 22f, 214f, 30f)
            quadTo(240f, 34f, 258f, 8f)
            quadTo(266f, 48f, 234f, 60f)
            quadTo(288f, 62f, 322f, 42f)
            quadTo(328f, 100f, 258f, 116f)
            quadTo(296f, 132f, 326f, 120f)
            quadTo(316f, 162f, 272f, 168f)
            quadTo(240f, 172f, 204f, 170f)
            moveTo(162f, 88f)
            quadTo(197f, 80f, 222f, 87f)
            quadTo(242f, 92f, 259f, 82f)
            quadTo(250f, 109f, 223f, 116f)
            quadTo(202f, 119f, 189f, 126f)
    }
}
