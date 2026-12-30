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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class WidgetChatSnapshot(
    val id: String,
    val name: String,
    val colorHex: String,
    val presets: List<Int>,
    val todayMinutes: Int,
    val dateKey: String?,
    val defaultBottleneckTitle: String?,
    val isRunning: Boolean,
    val runningTitle: String?,
    val activeBlockEndAtMs: Long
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
                        val dateKey = obj.optString("dateKey", "").ifBlank { null }
                        val activeEndMs = obj.optLong("activeBlockEndAtMs", 0L)
                        parsed.add(
                            WidgetChatSnapshot(
                                id = obj.optString("id", "deep_work"),
                                name = obj.optString("name", "Deep Work"),
                                colorHex = obj.optString("colorHex", "#6B6EB5"),
                                presets = if (presets.isEmpty()) listOf(10, 20, 30, 40, -1) else presets,
                                todayMinutes = obj.optInt("todayMinutes", 0),
                                dateKey = dateKey,
                                defaultBottleneckTitle = defaultBn,
                                isRunning = obj.optBoolean("isRunning", false),
                                runningTitle = runningTitle,
                                activeBlockEndAtMs = activeEndMs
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
                    id = "deep_work",
                    name = "Deep Work",
                    colorHex = "#6B6EB5",
                    presets = listOf(10, 20, 30, 40, -1),
                    todayMinutes = 0,
                    dateKey = null,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null,
                    activeBlockEndAtMs = 0L
                ),
                WidgetChatSnapshot(
                    id = "workout",
                    name = "Workout",
                    colorHex = "#2D9861",
                    presets = listOf(15, 30, 45, 60, -1),
                    todayMinutes = 0,
                    dateKey = null,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null,
                    activeBlockEndAtMs = 0L
                ),
                WidgetChatSnapshot(
                    id = "build",
                    name = "Build",
                    colorHex = "#9D59AF",
                    presets = listOf(10, 20, 30, 40, -1),
                    todayMinutes = 0,
                    dateKey = null,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null,
                    activeBlockEndAtMs = 0L
                ),
                WidgetChatSnapshot(
                    id = "reading",
                    name = "Reading",
                    colorHex = "#EFCF5C",
                    presets = listOf(10, 20, 30, 40, -1),
                    todayMinutes = 0,
                    dateKey = null,
                    defaultBottleneckTitle = null,
                    isRunning = false,
                    runningTitle = null,
                    activeBlockEndAtMs = 0L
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

            val currentDateKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val effectiveTodayMinutes =
                if (chat.dateKey != null && chat.dateKey != currentDateKey) 0 else chat.todayMinutes
            val effectiveRunning = chat.isRunning &&
                (chat.activeBlockEndAtMs <= 0L || System.currentTimeMillis() < chat.activeBlockEndAtMs)

            val subtitleText = when {
                effectiveRunning -> {
                    val activeTitle = chat.runningTitle ?: chat.defaultBottleneckTitle ?: chat.name
                    "Running · $activeTitle"
                }
                !chat.defaultBottleneckTitle.isNullOrBlank() -> chat.defaultBottleneckTitle
                else -> "Tap a block to start"
            }
            views.setTextViewText(R.id.zen_widget_subtitle, subtitleText)
            views.setTextColor(
                R.id.zen_widget_subtitle,
                if (effectiveRunning) greenInk else secondaryInk
            )

            views.setTextViewText(R.id.zen_widget_today, formatCompactMinutes(effectiveTodayMinutes))
            views.setTextColor(
                R.id.zen_widget_today,
                when {
                    effectiveRunning -> greenInk
                    effectiveTodayMinutes > 0 -> primaryInk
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

            // Preset buttons bound dynamically to chat.presets (single fixed button vs up to 5 slots)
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

                val slotViewIds = listOf(
                    R.id.btn_zen_10,
                    R.id.btn_zen_20,
                    R.id.btn_zen_30,
                    R.id.btn_zen_40,
                    R.id.btn_zen_stopwatch
                )
                val effectivePresets = if (chat.presets.isNotEmpty()) {
                    chat.presets.take(slotViewIds.size)
                } else {
                    listOf(10, 20, 30, 40, -1)
                }
                for (index in slotViewIds.indices) {
                    val viewId = slotViewIds[index]
                    if (index < effectivePresets.size) {
                        val mins = effectivePresets[index]
                        views.setViewVisibility(viewId, View.VISIBLE)
                        views.setInt(viewId, "setBackgroundResource", pillRes)
                        views.setTextColor(viewId, primaryInk)
                        views.setTextViewText(
                            viewId,
                            if (mins < 0) "⏱" else "${mins}m"
                        )
                        bindStartButton(context, views, viewId, widgetId, chat.id, mins, 11 + index)
                    } else {
                        views.setViewVisibility(viewId, View.GONE)
                    }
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
