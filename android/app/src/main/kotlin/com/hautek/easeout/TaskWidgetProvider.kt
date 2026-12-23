package com.hautek.easeout

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StrikethroughSpan
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Shows today's tasks. The app writes the next days' tasks as JSON under
 * "widget_tasks"; the widget picks today's, so it stays right after midnight
 * even if the app has not been opened.
 */
class TaskWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, render(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, TaskWidgetProvider::class.java))
                onUpdate(context, manager, ids)
            }
        }
    }

    private class Item(val title: String, val done: Boolean)

    private fun todaysItems(context: Context): List<Item> {
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val json = HomeWidgetPlugin.getData(context).getString("widget_tasks", null) ?: return emptyList()
        return try {
            val all = JSONArray(json)
            (0 until all.length())
                .map { all.getJSONObject(it) }
                .filter { it.getString("d") == today }
                .map { Item(it.getString("t"), it.optBoolean("x")) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun render(context: Context): RemoteViews {
        val items = todaysItems(context)
        val left = items.count { !it.done }
        val views = RemoteViews(context.packageName, R.layout.task_widget)

        views.setTextViewText(
            R.id.widget_count,
            when {
                items.isEmpty() -> ""
                left == 0 -> "All done"
                else -> "$left left"
            }
        )

        val rows = intArrayOf(R.id.widget_row_1, R.id.widget_row_2, R.id.widget_row_3, R.id.widget_row_4, R.id.widget_row_5)
        rows.forEachIndexed { i, rowId ->
            val item = items.getOrNull(i)
            if (item == null) {
                views.setViewVisibility(rowId, View.GONE)
            } else {
                val text = SpannableString((if (item.done) "✓  " else "○  ") + item.title)
                if (item.done) {
                    text.setSpan(StrikethroughSpan(), 0, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
                views.setViewVisibility(rowId, View.VISIBLE)
                views.setTextViewText(rowId, text)
                views.setTextColor(rowId, if (item.done) Color.parseColor("#8A8A8A") else Color.WHITE)
            }
        }

        val extra = items.size - rows.size
        views.setViewVisibility(R.id.widget_more, if (extra > 0) View.VISIBLE else View.GONE)
        if (extra > 0) views.setTextViewText(R.id.widget_more, "+$extra more")
        views.setViewVisibility(R.id.widget_empty, if (items.isEmpty()) View.VISIBLE else View.GONE)

        // + opens the app straight to the new task sheet.
        val add = Intent(context, MainActivity::class.java).apply {
            action = MainActivity.ACTION_ADD_TASK
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        views.setOnClickPendingIntent(R.id.widget_add_button, activity(context, 0, add))

        // AI icon opens the app straight to the assistant sheet.
        val assistant = Intent(context, MainActivity::class.java).apply {
            action = MainActivity.ACTION_OPEN_ASSISTANT
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        views.setOnClickPendingIntent(R.id.widget_ai_button, activity(context, 2, assistant))

        // Anywhere else just opens the app.
        val open = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        views.setOnClickPendingIntent(R.id.widget_body, activity(context, 1, open))
        return views
    }

    private fun activity(context: Context, code: Int, intent: Intent): PendingIntent =
        PendingIntent.getActivity(
            context, code, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
}
