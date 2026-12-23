package com.hautek.easeout

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    // Set when the widget's + button started the app, until Flutter asks for it.
    private var pendingAddTask = false

    // Set when the widget's AI icon started the app, until Flutter asks for it.
    private var pendingOpenAssistant = false

    override fun onCreate(savedInstanceState: Bundle?) {
        pendingAddTask = intent?.action == ACTION_ADD_TASK
        pendingOpenAssistant = intent?.action == ACTION_OPEN_ASSISTANT
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    // Flutter asks once it is ready to show the editor.
                    "consumeAddTask" -> {
                        result.success(pendingAddTask)
                        pendingAddTask = false
                    }
                    // Flutter asks once it is ready to show the assistant.
                    "consumeOpenAssistant" -> {
                        result.success(pendingOpenAssistant)
                        pendingOpenAssistant = false
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // The app was already running when a widget button was tapped.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        when (intent.action) {
            ACTION_ADD_TASK -> channel?.invokeMethod("widgetAddTask", null)
            ACTION_OPEN_ASSISTANT -> channel?.invokeMethod("widgetOpenAssistant", null)
        }
    }

    companion object {
        const val CHANNEL = "task_masta/widget"
        const val ACTION_ADD_TASK = "task_masta.ADD_TASK"
        const val ACTION_OPEN_ASSISTANT = "task_masta.OPEN_ASSISTANT"
    }
}
