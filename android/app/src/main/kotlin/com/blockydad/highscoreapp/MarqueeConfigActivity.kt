package com.blockydad.highscoreapp

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** "Select system" setup for a High Score Marquee, drawn by Flutter. */
class MarqueeConfigActivity : FlutterActivity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        widgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        setResult(RESULT_CANCELED, resultIntent())
        super.onCreate(savedInstanceState)
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) finish()
    }

    override fun getDartEntrypointFunctionName(): String = "widgetConfigMain"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "attractmode/widget_config")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "current" -> result.success(MarqueeWidget.systemFor(this, widgetId))
                    "done" -> {
                        MarqueeWidget.setSystem(this, widgetId, call.argument<String>("system"))
                        val app = applicationContext
                        val id = widgetId
                        Thread {
                            MarqueeWidget.update(app, AppWidgetManager.getInstance(app), intArrayOf(id))
                        }.start()
                        setResult(RESULT_OK, resultIntent())
                        result.success(null)
                        finish()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun resultIntent() =
        Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
}
