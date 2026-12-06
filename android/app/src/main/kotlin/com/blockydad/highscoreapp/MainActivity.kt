package com.blockydad.highscoreapp

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    /** Set when a Quick Log widget launched the app; read once by Dart. */
    private var pendingAddGame = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingAddGame = intent?.action == Widgets.ACTION_ADD_GAME
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, Widgets.CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeLaunchAction" -> {
                        result.success(pendingAddGame)
                        pendingAddGame = false
                    }
                    "refresh" -> {
                        Widgets.refreshAll(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Widgets.ACTION_ADD_GAME) {
            channel?.invokeMethod("openAddGame", null)
        }
    }
}
