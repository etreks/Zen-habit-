package com.zen.generalized

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

data class WidgetChatSnapshot(
    val id: String,
    val name: String,
    val colorHex: String,
    val presets: List<Int>,
    val todayMinutes: Int,
    val defaultBottleneckTitle: String?,
    val isRunning: Boolean,
    val runningTitle: String?
)

class ZenWidgetProvider : AppWidgetProvider() {

    companion object {
        const val PREFS_NAME = "zen_home_widget"
        const val KEY_CHATS_JSON = "chats_json"
        const val KEY_IS_DARK = "is_dark"
        const val KEY_WIDGET_HABIT_PREFIX = "widget_habit_"

        const val ACTION_START_WIDGET_TIMER = ".ACTION_START_WIDGET_TIMER"
        const val ACTION_OPEN_WIDGET_CHAT = ".ACTION_OPEN_WIDGET_CHAT"
        fun actionStartWidgetTimer(context: Context): String = "${context.packageName}$ACTION_START_WIDGET_TIMER"
        fun actionOpenWidgetChat(context: Context): String = "${context.packageName}$ACTION_OPEN_WIDGET_CHAT"
        const val EXTRA_HABIT_ID = "habit_id"
        const val EXTRA_PRESET_MINUTES = "preset_minutes"

        fun isDarkTheme(context: Context): Boolean {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getBoolean(KEY_IS_DARK, true)
        }

        fun getSelectedHabitId(context: Context, widgetId: Int): String? {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getString("$KEY_WIDGET_HABIT_PREFIX$widgetId", null)
        }

        fun setSelectedHabitId(context: Context, widgetId: Int, habitId: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString("$KEY_WIDGET_HABIT_PREFIX$widgetId", habitId).apply()
        }

        fun loadChats(context: Context): List<WidgetChatSnapshot> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_CHATS_JSON, null)
            if (!raw.isNullOrBlank()) {
                try {
                    val arr = JSONArray(raw)
                    val parsed = mutableListOf<WidgetChatSnapshot>()
                    for (i in 0 until arr.length()) {
                        val obj = arr.getJSONObject(i)
                        val presetsArr = obj.optJSONArray("presets")
                        val presets = mutableListOf<Int>()
                        if (presetsArr != null) {
                            for (j in 0 until presetsArr.length()) {
                                presets.add(presetsArr.optInt(j))
                            }
                        }
                        val defaultBn = obj.optString("defaultBottleneckTitle", "").ifBlank { null }
                        val runningTitle = obj.optString("runningTitle", "").ifBlank { null }
                        parsed.add(
                            WidgetChatSnapshot(
                                id = obj.optString("id", "study"),
                                name = obj.optString("name", "Study"),
                                colorHex = obj.optString("colorHex", "#3F51B5"),
                                presets = if (presets.isEmpty()) listOf(10, 20, 30, 40, -1) else presets,
                                todayMinutes = obj.optInt("todayMinutes", 0),
                                defaultBottleneckTitle = defaultBn,
                                isRunning = obj.optBoolean("isRunning", false),
                                runningTitle = runningTitle
                            )
                        )
                    }
                    if (parsed.isNotEmpty()) return parsed
                } catch (_: Exception) {
                    // Fall back to defaults below
                }
            }

            return listOf(
                WidgetChatSnapshot(
                    id = "study",
                    name = "Study",
                    colorHex = "#3F51B5",
                    presets = listOf(10, 20, 30, 40, -1),
                    todayMinutes = 0,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null
                ),
                WidgetChatSnapshot(
                    id = "gym",
                    name = "Gym",
                    colorHex = "#0B8043",
                    presets = listOf(90),
                    todayMinutes = 0,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null
                ),
                WidgetChatSnapshot(
                    id = "make_beautiful_things",
                    name = "Make Beautiful things",
                    colorHex = "#8E24AA",
                    presets = listOf(10, 20, 30, 40, -1),
                    todayMinutes = 0,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null
                ),
                WidgetChatSnapshot(
                    id = "reading",
                    name = "Reading",
                    colorHex = "#F6BF26",
                    presets = listOf(10, 20, 30, 40, -1),
                    todayMinutes = 0,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null
                )
            )
        }

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, ZenWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            for (widgetId in ids) {
                updateSingleWidget(context, manager, widgetId)
            }
        }

        fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int
        ) {
            val chats = loadChats(context)
            val selectedId = getSelectedHabitId(context, widgetId)
            val chat = chats.firstOrNull { it.id == selectedId } ?: chats.first()
            val isDark = isDarkTheme(context)

            val views = RemoteViews(context.packageName, R.layout.zen_widget)

            val bgRes = if (isDark) R.drawable.zen_widget_bg_dark else R.drawable.zen_widget_bg_light
            val pillRes = if (isDark) R.drawable.zen_widget_pill_dark else R.drawable.zen_widget_pill_light
            val primaryInk = Color.parseColor(if (isDark) "#FFF4F4F6" else "#FF111114")
            val secondaryInk = Color.parseColor(if (isDark) "#FF94949E" else "#FF63636B")
            val tertiaryInk = Color.parseColor(if (isDark) "#FF63636E" else "#FF94949E")
            val greenInk = Color.parseColor(if (isDark) "#FF34D399" else "#FF16A34A")

            views.setInt(R.id.zen_widget_root, "setBackgroundResource", bgRes)

            val dotColor = try {
                Color.parseColor(chat.colorHex)
            } catch (_: Exception) {
                Color.parseColor("#FF3F51B5")
            }
            views.setInt(R.id.zen_widget_color_dot, "setColorFilter", dotColor)

            views.setTextViewText(R.id.zen_widget_title, chat.name)
            views.setTextColor(R.id.zen_widget_title, primaryInk)

            val subtitleText = when {
                chat.isRunning -> {
                    val activeTitle = chat.runningTitle ?: chat.defaultBottleneckTitle ?: chat.name
                    "Running · $activeTitle"
                }
                !chat.defaultBottleneckTitle.isNullOrBlank() -> chat.defaultBottleneckTitle
                else -> "Tap a block to start"
            }
            views.setTextViewText(R.id.zen_widget_subtitle, subtitleText)
            views.setTextColor(
                R.id.zen_widget_subtitle,
                if (chat.isRunning) greenInk else secondaryInk
            )

            views.setTextViewText(R.id.zen_widget_today, formatCompactMinutes(chat.todayMinutes))
            views.setTextColor(
                R.id.zen_widget_today,
                when {
                    chat.isRunning -> greenInk
                    chat.todayMinutes > 0 -> primaryInk
                    else -> tertiaryInk
                }
            )

            views.setInt(R.id.zen_widget_switch, "setBackgroundResource", pillRes)
            views.setTextColor(R.id.zen_widget_switch, secondaryInk)

            // Header tap opens this exact chat in Zen
            val openIntent = Intent(context, MainActivity::class.java).apply {
                action = actionOpenWidgetChat(context)
                data = Uri.parse("zen://widget/$widgetId/open/${chat.id}")
                putExtra(EXTRA_HABIT_ID, chat.id)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                widgetId * 31 + 1,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.zen_widget_header, openPending)

            // Switch icon opens the native chat picker to reassign this widget anytime
            val switchIntent = Intent(context, ZenWidgetConfigureActivity::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_CONFIGURE
                data = Uri.parse("zen://widget/$widgetId/configure")
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val switchPending = PendingIntent.getActivity(
                context,
                widgetId * 31 + 2,
                switchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.zen_widget_switch, switchPending)

            // Preset buttons (Gym 1h 30m single button vs 10m/20m/30m/40m/Stopwatch)
            if (chat.presets.size == 1 && chat.presets[0] > 0) {
                val mins = chat.presets[0]
                views.setViewVisibility(R.id.zen_widget_presets_row, View.GONE)
                views.setViewVisibility(R.id.zen_widget_single_row, View.VISIBLE)
                views.setInt(R.id.btn_zen_single, "setBackgroundResource", pillRes)
                views.setTextColor(R.id.btn_zen_single, primaryInk)
                views.setTextViewText(R.id.btn_zen_single, "Start ${formatCompactMinutes(mins)}")
                bindStartButton(context, views, R.id.btn_zen_single, widgetId, chat.id, mins, 10)
            } else {
                views.setViewVisibility(R.id.zen_widget_presets_row, View.VISIBLE)
                views.setViewVisibility(R.id.zen_widget_single_row, View.GONE)

                val buttonSpecs = listOf(
                    Triple(R.id.btn_zen_10, 10, 11),
                    Triple(R.id.btn_zen_20, 20, 12),
                    Triple(R.id.btn_zen_30, 30, 13),
                    Triple(R.id.btn_zen_40, 40, 14),
                    Triple(R.id.btn_zen_stopwatch, -1, 15)
                )
                for ((viewId, mins, slot) in buttonSpecs) {
                    views.setInt(viewId, "setBackgroundResource", pillRes)
                    views.setTextColor(viewId, primaryInk)
                    bindStartButton(context, views, viewId, widgetId, chat.id, mins, slot)
                }
            }

            manager.updateAppWidget(widgetId, views)
        }

        private fun bindStartButton(
            context: Context,
            views: RemoteViews,
            viewId: Int,
            widgetId: Int,
            habitId: String,
            presetMinutes: Int,
            slot: Int
        ) {
            val intent = Intent(context, MainActivity::class.java).apply {
                action = actionStartWidgetTimer(context)
                data = Uri.parse("zen://widget/$widgetId/start/$habitId/$presetMinutes")
                putExtra(EXTRA_HABIT_ID, habitId)
                putExtra(EXTRA_PRESET_MINUTES, presetMinutes)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                widgetId * 31 + slot,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(viewId, pending)
        }

        private fun formatCompactMinutes(minutes: Int): String {
            if (minutes <= 0) return "0m"
            if (minutes >= 60) {
                val h = minutes / 60
                val m = minutes % 60
                return if (m == 0) "${h}h" else "${h}h ${m}m"
            }
            return "${minutes}m"
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (widgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, widgetId)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        for (widgetId in appWidgetIds) {
            editor.remove("$KEY_WIDGET_HABIT_PREFIX$widgetId")
        }
        editor.apply()
    }
}
