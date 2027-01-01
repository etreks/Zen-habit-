package com.zen.generalized

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import androidx.core.graphics.ColorUtils
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class WidgetDeadlineSnapshot(
    val id: String,
    val label: String,
    val bottleneckTitle: String,
    val habitName: String,
    val colorHex: String,
    val dueDateKey: String,
    val daysUntilDue: Int
)

object ZenHomeWidgets {
    const val KEY_TODAY_TOTAL_MINUTES = "today_total_minutes"
    const val KEY_DAILY_TARGET_MINUTES = "daily_target_minutes"
    const val KEY_DEADLINES_JSON = "deadlines_json"
    const val KEY_DATE_KEY = "summary_date_key"

    const val ACTION_OPEN_DEADLINES = ".ACTION_OPEN_DEADLINES"
    fun actionOpenDeadlines(context: Context): String =
        "${context.packageName}$ACTION_OPEN_DEADLINES"

    fun updateAll(context: Context) {
        ZenWidgetProvider.updateAllWidgets(context)
        ZenTodayWidgetProvider.updateAll(context)
        ZenChatsGridWidgetProvider.updateAll(context)
        ZenDeadlinesWidgetProvider.updateAll(context)
        ZenObsessionWidgetProvider.updateAll(context)
    }

    fun loadDeadlines(context: Context): List<WidgetDeadlineSnapshot> {
        val prefs = context.getSharedPreferences(ZenWidgetProvider.PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_DEADLINES_JSON, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            val list = mutableListOf<WidgetDeadlineSnapshot>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                list.add(
                    WidgetDeadlineSnapshot(
                        id = obj.optString("id", ""),
                        label = obj.optString("label", "Deadline"),
                        bottleneckTitle = obj.optString("bottleneckTitle", ""),
                        habitName = obj.optString("habitName", ""),
                        colorHex = obj.optString("colorHex", "#EFCF5C"),
                        dueDateKey = obj.optString("dueDateKey", ""),
                        daysUntilDue = obj.optInt("daysUntilDue", 0)
                    )
                )
            }
            list
        } catch (_: Throwable) {
            emptyList()
        }
    }

    fun loadGoalByChatId(context: Context): Map<String, Int> {
        val prefs = context.getSharedPreferences(ZenWidgetProvider.PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(ZenWidgetProvider.KEY_CHATS_JSON, null) ?: return emptyMap()
        return try {
            val arr = JSONArray(raw)
            val map = mutableMapOf<String, Int>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optString("id", "")
                if (id.isNotEmpty()) map[id] = obj.optInt("goalMinutes", 60)
            }
            map
        } catch (_: Throwable) {
            emptyMap()
        }
    }

    fun formatHHMM(minutes: Int): String {
        val safe = minutes.coerceAtLeast(0)
        val h = safe / 60
        val m = safe % 60
        return String.format(Locale.US, "%02d:%02d", h, m)
    }

    fun formatCompact(minutes: Int): String {
        val safe = minutes.coerceAtLeast(0)
        if (safe == 0) return "0m"
        val h = safe / 60
        val m = safe % 60
        return when {
            h > 0 && m > 0 -> "${h}h ${m}m"
            h > 0 -> "${h}h"
            else -> "${m}m"
        }
    }

    fun formatDueBadge(daysUntilDue: Int, dueDateKey: String): String {
        return when {
            daysUntilDue < 0 -> "Overdue ${-daysUntilDue}d"
            daysUntilDue == 0 -> "Today"
            daysUntilDue == 1 -> "Tomorrow"
            else -> {
                try {
                    val d = SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(dueDateKey)
                    if (d != null) SimpleDateFormat("MMM d", Locale.US).format(d) else "${daysUntilDue}d"
                } catch (_: Throwable) {
                    "${daysUntilDue}d"
                }
            }
        }
    }

    fun parseColorSafe(hex: String, fallback: String = "#EFCF5C"): Int {
        return try {
            Color.parseColor(hex)
        } catch (_: Throwable) {
            Color.parseColor(fallback)
        }
    }

    fun useDarkInk(color: Int): Boolean = ColorUtils.calculateLuminance(color) > 0.44

    /**
     * Renders a velvety diagonal frosted-glass card bitmap matching ZenFrostedCardSurface
     * so solid-color chat tiles look identical to Zen's Home screen on any Android launcher.
     */
    fun renderFrostedCardBitmap(
        colorHex: String,
        width: Int = 360,
        height: Int = 180,
        cornerRadius: Float = 38f
    ): Bitmap {
        val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val base = parseColorSafe(colorHex)
        val darkInk = useDarkInk(base)
        val topFrost = ColorUtils.blendARGB(base, Color.WHITE, if (darkInk) 0.06f else 0.075f)
        val bottomDepth = ColorUtils.blendARGB(base, Color.BLACK, 0.14f)
        val rect = RectF(0f, 0f, width.toFloat(), height.toFloat())

        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, width.toFloat(), height.toFloat(),
                intArrayOf(topFrost, base, bottomDepth),
                floatArrayOf(0f, 0.44f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(rect, cornerRadius, cornerRadius, fillPaint)

        // Subtle razor-thin directional frosted bevel stroke
        val bevelRect = RectF(1f, 1f, width - 1f, height - 1f)
        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2f
            shader = LinearGradient(
                0f, 0f, width.toFloat(), height.toFloat(),
                intArrayOf(
                    Color.argb(if (darkInk) 72 else 58, 255, 255, 255),
                    Color.argb(22, 255, 255, 255),
                    Color.argb(8, 255, 255, 255)
                ),
                floatArrayOf(0f, 0.45f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(bevelRect, cornerRadius - 1f, cornerRadius - 1f, strokePaint)
        return bmp
    }

    fun openHomePendingIntent(context: Context, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun openChatPendingIntent(context: Context, habitId: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ZenWidgetProvider.actionOpenWidgetChat(context)
            data = Uri.parse("zen://premade/open/$habitId/$requestCode")
            putExtra(ZenWidgetProvider.EXTRA_HABIT_ID, habitId)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun startFocusPendingIntent(
        context: Context,
        habitId: String,
        presetMinutes: Int,
        requestCode: Int
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ZenWidgetProvider.actionStartWidgetTimer(context)
            data = Uri.parse("zen://premade/start/$habitId/$presetMinutes/$requestCode")
            putExtra(ZenWidgetProvider.EXTRA_HABIT_ID, habitId)
            putExtra(ZenWidgetProvider.EXTRA_PRESET_MINUTES, presetMinutes)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}

/** 1. Premade 2x2 OLED widget: Today's date, total focus hours, target bar, and top active chat. */
class ZenTodayWidgetProvider : AppWidgetProvider() {
    companion object {
        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, ZenTodayWidgetProvider::class.java))
            for (id in ids) updateSingle(context, mgr, id)
        }

        private fun updateSingle(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val prefs = context.getSharedPreferences(ZenWidgetProvider.PREFS_NAME, Context.MODE_PRIVATE)
            val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val storedKey = prefs.getString(ZenHomeWidgets.KEY_DATE_KEY, null)
            val todayTotal = if (storedKey != null && storedKey != todayKey) {
                0
            } else {
                prefs.getInt(ZenHomeWidgets.KEY_TODAY_TOTAL_MINUTES, 0)
            }
            val targetMins = prefs.getInt(ZenHomeWidgets.KEY_DAILY_TARGET_MINUTES, 240).coerceAtLeast(15)
            val pct = ((todayTotal.toFloat() / targetMins.toFloat()) * 100f).toInt().coerceIn(0, 100)
            val dateLabel = SimpleDateFormat("d MMMM", Locale.US).format(Date())

            val chats = ZenWidgetProvider.loadChats(context)
            val topChat = chats.maxByOrNull {
                if (it.dateKey != null && it.dateKey != todayKey) 0 else it.todayMinutes
            } ?: chats.firstOrNull()

            val views = RemoteViews(context.packageName, R.layout.zen_today_widget)
            views.setTextViewText(R.id.today_widget_date, dateLabel)
            views.setTextViewText(R.id.today_widget_hours, ZenHomeWidgets.formatHHMM(todayTotal))
            views.setTextViewText(R.id.today_widget_target, "of ${ZenHomeWidgets.formatCompact(targetMins)} target")
            views.setProgressBar(R.id.today_widget_progress, 100, pct, false)

            if (topChat != null) {
                val topMins = if (topChat.dateKey != null && topChat.dateKey != todayKey) 0 else topChat.todayMinutes
                views.setViewVisibility(R.id.today_widget_top_row, View.VISIBLE)
                views.setInt(
                    R.id.today_widget_top_dot,
                    "setColorFilter",
                    ZenHomeWidgets.parseColorSafe(topChat.colorHex)
                )
                val suffix = if (topMins > 0) " · ${ZenHomeWidgets.formatCompact(topMins)}" else ""
                views.setTextViewText(R.id.today_widget_top_chat, "${topChat.name}$suffix")
            } else {
                views.setViewVisibility(R.id.today_widget_top_row, View.GONE)
            }

            views.setOnClickPendingIntent(
                R.id.today_widget_root,
                ZenHomeWidgets.openHomePendingIntent(context, 7100 + widgetId)
            )
            mgr.updateAppWidget(widgetId, views)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }
}

/** 2. Premade 4x2 frosted solid-color 2x2 grid of your top 4 chats — tap any tile to focus. */
class ZenChatsGridWidgetProvider : AppWidgetProvider() {
    companion object {
        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, ZenChatsGridWidgetProvider::class.java))
            for (id in ids) updateSingle(context, mgr, id)
        }

        private fun updateSingle(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val chats = ZenWidgetProvider.loadChats(context)
            val goals = ZenHomeWidgets.loadGoalByChatId(context)
            val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

            val views = RemoteViews(context.packageName, R.layout.zen_chats_grid_widget)
            val tileIds = intArrayOf(R.id.grid_tile_0, R.id.grid_tile_1, R.id.grid_tile_2, R.id.grid_tile_3)
            val bgIds = intArrayOf(R.id.grid_bg_0, R.id.grid_bg_1, R.id.grid_bg_2, R.id.grid_bg_3)
            val titleIds = intArrayOf(R.id.grid_title_0, R.id.grid_title_1, R.id.grid_title_2, R.id.grid_title_3)
            val subIds = intArrayOf(R.id.grid_sub_0, R.id.grid_sub_1, R.id.grid_sub_2, R.id.grid_sub_3)

            views.setViewVisibility(R.id.grid_row_2, if (chats.size > 2) View.VISIBLE else View.GONE)

            for (i in 0 until 4) {
                if (i >= chats.size) {
                    views.setViewVisibility(tileIds[i], View.INVISIBLE)
                    continue
                }
                val chat = chats[i]
                views.setViewVisibility(tileIds[i], View.VISIBLE)
                val baseColor = ZenHomeWidgets.parseColorSafe(chat.colorHex)
                val darkInk = ZenHomeWidgets.useDarkInk(baseColor)
                val ink = if (darkInk) Color.parseColor("#FF111111") else Color.WHITE
                val subInk = if (darkInk) Color.parseColor("#B8111111") else Color.parseColor("#D9FFFFFF")

                views.setImageViewBitmap(
                    bgIds[i],
                    ZenHomeWidgets.renderFrostedCardBitmap(chat.colorHex, 340, 156, 36f)
                )
                views.setTextViewText(titleIds[i], chat.name)
                views.setTextColor(titleIds[i], ink)

                val mins = if (chat.dateKey != null && chat.dateKey != todayKey) 0 else chat.todayMinutes
                val goal = goals[chat.id] ?: 60
                val met = mins >= goal && goal > 0
                val running = chat.isRunning &&
                    (chat.activeBlockEndAtMs <= 0L || System.currentTimeMillis() < chat.activeBlockEndAtMs)
                val subText = when {
                    running -> "Focusing…"
                    met -> "${ZenHomeWidgets.formatCompact(mins)} ✓"
                    else -> ZenHomeWidgets.formatCompact(mins)
                }
                views.setTextViewText(subIds[i], subText)
                views.setTextColor(subIds[i], subInk)

                views.setOnClickPendingIntent(
                    tileIds[i],
                    ZenHomeWidgets.openChatPendingIntent(context, chat.id, 7200 + widgetId * 10 + i)
                )
            }

            mgr.updateAppWidget(widgetId, views)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }
}

/** 3. Premade 4x2 OLED widget: Next 3 approaching dated deadlines across all chats. */
class ZenDeadlinesWidgetProvider : AppWidgetProvider() {
    companion object {
        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, ZenDeadlinesWidgetProvider::class.java))
            for (id in ids) updateSingle(context, mgr, id)
        }

        private fun updateSingle(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val deadlines = ZenHomeWidgets.loadDeadlines(context)
            val views = RemoteViews(context.packageName, R.layout.zen_deadlines_widget)
            views.setTextViewText(
                R.id.deadlines_widget_count,
                if (deadlines.isEmpty()) "0" else deadlines.size.toString()
            )
            views.setViewVisibility(
                R.id.deadlines_widget_empty,
                if (deadlines.isEmpty()) View.VISIBLE else View.GONE
            )

            val rowIds = intArrayOf(R.id.dl_row_0, R.id.dl_row_1, R.id.dl_row_2)
            val sepIds = intArrayOf(0, R.id.dl_sep_1, R.id.dl_sep_2)
            val dotIds = intArrayOf(R.id.dl_dot_0, R.id.dl_dot_1, R.id.dl_dot_2)
            val titleIds = intArrayOf(R.id.dl_title_0, R.id.dl_title_1, R.id.dl_title_2)
            val dueIds = intArrayOf(R.id.dl_due_0, R.id.dl_due_1, R.id.dl_due_2)

            for (i in 0 until 3) {
                if (i >= deadlines.size) {
                    views.setViewVisibility(rowIds[i], View.GONE)
                    if (sepIds[i] != 0) views.setViewVisibility(sepIds[i], View.GONE)
                    continue
                }
                val item = deadlines[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                if (sepIds[i] != 0) views.setViewVisibility(sepIds[i], View.VISIBLE)

                views.setInt(dotIds[i], "setColorFilter", ZenHomeWidgets.parseColorSafe(item.colorHex))
                views.setTextViewText(titleIds[i], item.label.ifBlank { item.bottleneckTitle })
                views.setTextViewText(
                    dueIds[i],
                    ZenHomeWidgets.formatDueBadge(item.daysUntilDue, item.dueDateKey)
                )
                val dueColor = when {
                    item.daysUntilDue < 0 -> Color.parseColor("#FFEF5350")
                    item.daysUntilDue == 0 -> Color.WHITE
                    else -> Color.parseColor("#FF8A8A8A")
                }
                views.setTextColor(dueIds[i], dueColor)
            }

            val openIntent = Intent(context, MainActivity::class.java).apply {
                action = ZenHomeWidgets.actionOpenDeadlines(context)
                data = Uri.parse("zen://premade/deadlines/$widgetId")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                7300 + widgetId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.deadlines_widget_root, pending)
            mgr.updateAppWidget(widgetId, views)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }
}

/** 4. Premade 4x2 Frosted Solid-Color Obsession Card with 1-tap quick focus pills. */
class ZenObsessionWidgetProvider : AppWidgetProvider() {
    companion object {
        fun updateAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, ZenObsessionWidgetProvider::class.java))
            for (id in ids) updateSingle(context, mgr, id)
        }

        private fun updateSingle(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val chats = ZenWidgetProvider.loadChats(context)
            val chat = chats.firstOrNull() ?: return
            val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

            val baseColor = ZenHomeWidgets.parseColorSafe(chat.colorHex)
            val darkInk = ZenHomeWidgets.useDarkInk(baseColor)
            val ink = if (darkInk) Color.parseColor("#FF111111") else Color.WHITE
            val subInk = if (darkInk) Color.parseColor("#A6111111") else Color.parseColor("#CCFFFFFF")
            val pillBg = if (darkInk) {
                R.drawable.zen_widget_pill_frosted_dark
            } else {
                R.drawable.zen_widget_pill_frosted_light
            }

            val views = RemoteViews(context.packageName, R.layout.zen_obsession_widget)
            views.setImageViewBitmap(
                R.id.obs_widget_bg,
                ZenHomeWidgets.renderFrostedCardBitmap(chat.colorHex, 680, 320, 48f)
            )
            views.setTextViewText(R.id.obs_widget_title, chat.name)
            views.setTextColor(R.id.obs_widget_title, ink)

            val mins = if (chat.dateKey != null && chat.dateKey != todayKey) 0 else chat.todayMinutes
            val running = chat.isRunning &&
                (chat.activeBlockEndAtMs <= 0L || System.currentTimeMillis() < chat.activeBlockEndAtMs)
            views.setTextViewText(
                R.id.obs_widget_today,
                if (running) "Live" else ZenHomeWidgets.formatCompact(mins)
            )
            views.setTextColor(R.id.obs_widget_today, ink)

            val subtitle = when {
                running -> "Running · ${chat.runningTitle ?: chat.defaultBottleneckTitle ?: chat.name}"
                !chat.defaultBottleneckTitle.isNullOrBlank() -> chat.defaultBottleneckTitle
                else -> "Tap to focus"
            }
            views.setTextViewText(R.id.obs_widget_subtitle, subtitle)
            views.setTextColor(R.id.obs_widget_subtitle, subInk)

            views.setOnClickPendingIntent(
                R.id.obs_widget_header,
                ZenHomeWidgets.openChatPendingIntent(context, chat.id, 7400 + widgetId * 10)
            )

            // Bind 3 clean 1-tap start presets (pick 2 timed + Stopwatch when available)
            val chosenPresets = mutableListOf<Int>()
            val timed = chat.presets.filter { it > 0 }
            if (timed.size >= 2) {
                chosenPresets.add(timed[if (timed.size > 2) 1 else 0])
                chosenPresets.add(timed[if (timed.size > 2) 2 else 1])
            } else if (timed.isNotEmpty()) {
                chosenPresets.add(timed[0])
                chosenPresets.add(30)
            } else {
                chosenPresets.add(20)
                chosenPresets.add(30)
            }
            chosenPresets.add(-1) // Stopwatch

            val pillIds = intArrayOf(R.id.obs_pill_0, R.id.obs_pill_1, R.id.obs_pill_2)
            for (i in 0 until 3) {
                val preset = chosenPresets[i]
                views.setInt(pillIds[i], "setBackgroundResource", pillBg)
                views.setTextColor(pillIds[i], ink)
                views.setTextViewText(
                    pillIds[i],
                    if (preset == -1) "Stopwatch" else ZenHomeWidgets.formatCompact(preset)
                )
                views.setOnClickPendingIntent(
                    pillIds[i],
                    ZenHomeWidgets.startFocusPendingIntent(
                        context,
                        chat.id,
                        preset,
                        7400 + widgetId * 10 + 1 + i
                    )
                )
            }

            mgr.updateAppWidget(widgetId, views)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }
}
