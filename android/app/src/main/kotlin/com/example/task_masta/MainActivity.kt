package com.example.task_masta

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    // Set when the widget's + button started the app, until Flutter asks for it.
    private var pendingAddTask = false

    override fun onCreate(savedInstanceState: Bundle?) {
        pendingAddTask = intent?.action == ACTION_ADD_TASK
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
                    else -> result.notImplemented()
                }
            }
        }
    }

    // The app was already running when the + button was tapped.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == ACTION_ADD_TASK) {
            channel?.invokeMethod("widgetAddTask", null)
        }
    }

    companion object {
        const val CHANNEL = "task_masta/widget"
        const val ACTION_ADD_TASK = "task_masta.ADD_TASK"
    }
}
