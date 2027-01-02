package com.zen.generalized

import android.Manifest
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.zen.generalized/zen_widget"
        private const val TIMER_NOTIF_CHANNEL = "com.zen.generalized/timer_notifications"
        private const val NATIVE_CALENDAR_CHANNEL = "com.zen.generalized/native_calendar"
        private const val APP_UPDATER_CHANNEL = "com.zen.generalized/app_updater"
        private const val APP_EVENTS_CHANNEL = "com.zen.generalized/app_events"
        private const val VOICE_NOTES_CHANNEL = "com.zen.generalized/voice_notes"
        private const val CALENDAR_PERMISSION_REQUEST_CODE = 4401
        private const val VOICE_PERMISSION_REQUEST_CODE = 4402
    }

    private var widgetChannel: MethodChannel? = null
    private var timerNotifChannel: MethodChannel? = null
    private var appEventsChannel: MethodChannel? = null
    private var voiceNotesChannel: MethodChannel? = null
    private var pendingWidgetAction: Map<String, Any?>? = null
    private var pendingTimerNotifAction: Map<String, Any?>? = null
    private var pendingAppEvent: Map<String, Any?>? = null
    private var pendingCalendarPermissionResult: MethodChannel.Result? = null
    private var pendingVoicePermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
        // Clear any leftover notifications from the removed legacy sleep tracker
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(9401)
        nm.cancel(9402)

        // Schedule lightweight background checks for new Zen releases
        UpdateCheckReceiver.schedulePeriodicCheck(this)

        // Never replay stale widget/notification actions when reopened from Android Recents.
        val fromHistory = (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (savedInstanceState == null && !fromHistory) {
            var consumed = false
            extractWidgetAction(intent)?.let { payload ->
                pendingWidgetAction = payload
                consumed = true
            }
            extractTimerNotifAction(intent)?.let { payload ->
                pendingTimerNotifAction = payload
                consumed = true
            }
            extractAppEvent(intent)?.let { payload ->
                pendingAppEvent = payload
                consumed = true
            }
            if (consumed) {
                setIntent(Intent(Intent.ACTION_MAIN))
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val wChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
        widgetChannel = wChannel
        wChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPendingWidgetAction" -> {
                    val payload = pendingWidgetAction
                    pendingWidgetAction = null
                    result.success(payload)
                }
                "updateZenWidgets" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    val chatsJson = args?.get("chatsJson") as? String ?: "[]"
                    val isDark = args?.get("isDark") as? Boolean ?: true
                    val todayTotalMinutes = (args?.get("todayTotalMinutes") as? Number)?.toInt() ?: 0
                    val dailyTargetMinutes = (args?.get("dailyTargetMinutes") as? Number)?.toInt() ?: 240
                    val deadlinesJson = args?.get("deadlinesJson") as? String ?: "[]"
                    val dateKey = args?.get("dateKey") as? String ?: ""

                    val prefs = getSharedPreferences(
                        ZenWidgetProvider.PREFS_NAME,
                        Context.MODE_PRIVATE
                    )
                    prefs.edit()
                        .putString(ZenWidgetProvider.KEY_CHATS_JSON, chatsJson)
                        .putBoolean(ZenWidgetProvider.KEY_IS_DARK, isDark)
                        .putInt(ZenHomeWidgets.KEY_TODAY_TOTAL_MINUTES, todayTotalMinutes)
                        .putInt(ZenHomeWidgets.KEY_DAILY_TARGET_MINUTES, dailyTargetMinutes)
                        .putString(ZenHomeWidgets.KEY_DEADLINES_JSON, deadlinesJson)
                        .putString(ZenHomeWidgets.KEY_DATE_KEY, dateKey)
                        .apply()

                    ZenHomeWidgets.updateAll(this)
                    ZenShareShortcutsHelper.publishChatShortcuts(this, chatsJson)
                    result.success(null)
                }
                "requestPinWidget" -> {
                    val widgetType = call.arguments as? String ?: "deadline-deck"
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val mgr = AppWidgetManager.getInstance(this)
                        if (mgr.isRequestPinAppWidgetSupported) {
                            val providerClass = when (widgetType) {
                                "today-hours" -> ZenTodayWidgetProvider::class.java
                                "quick-focus" -> ZenWidgetProvider::class.java
                                "chats-grid" -> ZenChatsGridWidgetProvider::class.java
                                else -> ZenDeadlinesWidgetProvider::class.java
                            }
                            val ok = mgr.requestPinAppWidget(
                                ComponentName(this, providerClass),
                                null,
                                null
                            )
                            result.success(ok)
                        } else {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        val tChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TIMER_NOTIF_CHANNEL)
        timerNotifChannel = tChannel
        tChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPendingTimerNotificationAction" -> {
                    val payload = pendingTimerNotifAction
                    pendingTimerNotifAction = null
                    result.success(payload)
                }
                "showOngoingTimerNotification" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    val sessionId = args?.get("sessionId") as? String ?: ""
                    val habitId = args?.get("habitId") as? String ?: "deep_work"
                    val habitName = args?.get("habitName") as? String ?: "Habit"
                    val sessionTitle = args?.get("sessionTitle") as? String ?: habitName
                    val isCountDown = args?.get("isCountDown") as? Boolean ?: true
                    val referenceEpochMs = (args?.get("referenceEpochMs") as? Number)?.toLong() ?: 0L
                    val ongoingNotifId = (args?.get("ongoingNotifId") as? Number)?.toInt() ?: -1
                    if (sessionId.isNotEmpty() && referenceEpochMs > 0L) {
                        BlockEndReceiver.showOngoingTimerNotification(
                            context = this,
                            sessionId = sessionId,
                            habitId = habitId,
                            habitName = habitName,
                            sessionTitle = sessionTitle,
                            isCountDown = isCountDown,
                            referenceEpochMs = referenceEpochMs,
                            notifIdOverride = ongoingNotifId
                        )
                    }
                    result.success(null)
                }
                "scheduleBlockEndAlarm" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    val sessionId = args?.get("sessionId") as? String ?: ""
                    val habitId = args?.get("habitId") as? String ?: "deep_work"
                    val habitName = args?.get("habitName") as? String ?: "Habit"
                    val sessionTitle = args?.get("sessionTitle") as? String ?: habitName
                    val targetEndAtMs = (args?.get("targetEndAtMs") as? Number)?.toLong() ?: 0L
                    val totalMinutes = (args?.get("totalMinutes") as? Number)?.toInt() ?: 10
                    val blockMinutes = (args?.get("blockMinutes") as? Number)?.toInt() ?: totalMinutes
                    val ongoingNotifId = (args?.get("ongoingNotifId") as? Number)?.toInt() ?: -1
                    if (sessionId.isNotEmpty() && targetEndAtMs > 0L) {
                        BlockEndReceiver.scheduleBlockEndAlarm(
                            context = this,
                            sessionId = sessionId,
                            habitId = habitId,
                            habitName = habitName,
                            sessionTitle = sessionTitle,
                            targetEndAtMs = targetEndAtMs,
                            totalMinutes = totalMinutes,
                            blockMinutes = blockMinutes,
                            ongoingNotifId = ongoingNotifId
                        )
                    }
                    result.success(null)
                }
                "cancelBlockEndAlarm" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    val sessionId = args?.get("sessionId") as? String ?: ""
                    val ongoingNotifId = (args?.get("ongoingNotifId") as? Number)?.toInt() ?: -1
                    if (sessionId.isNotEmpty()) {
                        BlockEndReceiver.cancelBlockEndAlarmAndNotification(
                            this,
                            sessionId,
                            ongoingNotifId
                        )
                    }
                    result.success(null)
                }
                "triggerBlockEndHaptic" -> {
                    BlockEndReceiver.triggerBlockEndHaptic(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val calChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NATIVE_CALENDAR_CHANNEL
        )
        calChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "hasPermission" -> {
                        result.success(NativeCalendarHelper.hasCalendarPermission(this))
                    }
                    "requestPermission" -> {
                        if (NativeCalendarHelper.hasCalendarPermission(this)) {
                            result.success(true)
                        } else {
                            pendingCalendarPermissionResult?.success(false)
                            pendingCalendarPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(
                                    Manifest.permission.READ_CALENDAR,
                                    Manifest.permission.WRITE_CALENDAR
                                ),
                                CALENDAR_PERMISSION_REQUEST_CODE
                            )
                        }
                    }
                    "listCalendars" -> {
                        result.success(NativeCalendarHelper.listWritableCalendars(this))
                    }
                    "createEvent" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as Map<String, Any?>
                        val eventId = NativeCalendarHelper.createEvent(
                            context = this,
                            calendarIdStr = args["calendarId"] as String,
                            title = args["title"] as? String ?: "Session",
                            description = args["description"] as? String ?: "",
                            startEpochMs = (args["startEpochMs"] as Number).toLong(),
                            endEpochMs = (args["endEpochMs"] as Number).toLong(),
                            colorId = args["colorId"] as? String ?: "7",
                            isAllDay = args["isAllDay"] as? Boolean ?: false
                        )
                        result.success(eventId)
                    }
                    "updateEvent" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as Map<String, Any?>
                        NativeCalendarHelper.updateEvent(
                            context = this,
                            calendarIdStr = args["calendarId"] as String,
                            eventIdStr = args["eventId"] as String,
                            title = args["title"] as? String ?: "Session",
                            description = args["description"] as? String ?: "",
                            startEpochMs = (args["startEpochMs"] as Number).toLong(),
                            endEpochMs = (args["endEpochMs"] as Number).toLong(),
                            colorId = args["colorId"] as? String ?: "7",
                            isAllDay = args["isAllDay"] as? Boolean ?: false
                        )
                        result.success(null)
                    }
                    "deleteEvent" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as Map<String, Any?>
                        NativeCalendarHelper.deleteEvent(
                            context = this,
                            eventIdStr = args["eventId"] as String
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("CALENDAR_ERROR", e.message, null)
            }
        }

        val updaterChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_UPDATER_CHANNEL
        )
        updaterChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getAppVersion" -> {
                        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            pkgInfo.longVersionCode
                        } else {
                            @Suppress("DEPRECATION")
                            pkgInfo.versionCode.toLong()
                        }
                        result.success(
                            mapOf(
                                "versionName" to (pkgInfo.versionName ?: "1.1.0"),
                                "versionCode" to versionCode,
                                "packageName" to packageName
                            )
                        )
                    }
                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Missing APK file path", null)
                            return@setMethodCallHandler
                        }
                        val apkFile = File(filePath)
                        if (!apkFile.exists()) {
                            result.error("NOT_FOUND", "APK file does not exist", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val permIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(permIntent)
                            result.success("needs_permission")
                            return@setMethodCallHandler
                        }
                        val apkUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.update_provider",
                            apkFile
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(
                                apkUri,
                                "application/vnd.android.package-archive"
                            )
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success("started")
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("UPDATER_ERROR", e.message, null)
            }
        }

        val eChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_EVENTS_CHANNEL
        )
        appEventsChannel = eChannel
        eChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPendingAppEvent" -> {
                    val payload = pendingAppEvent
                    pendingAppEvent = null
                    result.success(payload)
                }
                "showUpdateNotification" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    val ver = args?.get("version") as? String ?: ""
                    val notes = args?.get("notes") as? String
                    if (ver.isNotEmpty()) {
                        UpdateCheckReceiver.showUpdateNotification(this, ver, notes)
                    }
                    result.success(null)
                }
                "scheduleUpdateChecks" -> {
                    UpdateCheckReceiver.schedulePeriodicCheck(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val vChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            VOICE_NOTES_CHANNEL
        )
        voiceNotesChannel = vChannel
        vChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "hasPermission" -> {
                        val granted = ActivityCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }
                    "requestPermission" -> {
                        val granted = ActivityCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            result.success(true)
                        } else {
                            pendingVoicePermissionResult?.success(false)
                            pendingVoicePermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                VOICE_PERMISSION_REQUEST_CODE
                            )
                        }
                    }
                    "startRecording" -> {
                        val path = ZenVoiceHelper.startRecording(this)
                        result.success(path)
                    }
                    "stopRecording" -> {
                        result.success(ZenVoiceHelper.stopRecording())
                    }
                    "cancelRecording" -> {
                        ZenVoiceHelper.cancelRecording()
                        result.success(null)
                    }
                    "play" -> {
                        val path = call.argument<String>("path") ?: ""
                        if (path.isEmpty()) {
                            result.error("INVALID_PATH", "Missing audio path", null)
                            return@setMethodCallHandler
                        }
                        val state = ZenVoiceHelper.play(path) {
                            runOnUiThread {
                                voiceNotesChannel?.invokeMethod("playbackCompleted", null)
                            }
                        }
                        result.success(state)
                    }
                    "pause" -> result.success(ZenVoiceHelper.pause())
                    "seekTo" -> {
                        val posMs = (call.argument<Number>("positionMs"))?.toInt() ?: 0
                        result.success(ZenVoiceHelper.seekTo(posMs))
                    }
                    "stopPlayback" -> {
                        ZenVoiceHelper.stopPlayback()
                        result.success(null)
                    }
                    "getPlaybackState" -> result.success(ZenVoiceHelper.currentPlaybackState())
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("VOICE_ERROR", e.message, null)
            }
        }
    }

    override fun onDestroy() {
        ZenVoiceHelper.cancelRecording()
        ZenVoiceHelper.stopPlayback()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == CALENDAR_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingCalendarPermissionResult?.success(granted)
            pendingCalendarPermissionResult = null
            return
        }
        if (requestCode == VOICE_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingVoicePermissionResult?.success(granted)
            pendingVoicePermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        extractWidgetAction(intent)?.let { payload ->
            val channel = widgetChannel
            if (channel != null) {
                channel.invokeMethod("widgetAction", payload)
            } else {
                pendingWidgetAction = payload
            }
            return
        }

        extractTimerNotifAction(intent)?.let { payload ->
            val channel = timerNotifChannel
            if (channel != null) {
                channel.invokeMethod("timerNotificationAction", payload)
            } else {
                pendingTimerNotifAction = payload
            }
            return
        }

        extractAppEvent(intent)?.let { payload ->
            val channel = appEventsChannel
            if (channel != null) {
                channel.invokeMethod("appEvent", payload)
            } else {
                pendingAppEvent = payload
            }
        }
    }

    private fun extractAppEvent(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        if (intent.action == UpdateCheckReceiver.actionOpenUpdate(this)) {
            return mapOf("type" to "open_update")
        }
        if (intent.action == ZenHomeWidgets.actionOpenDeadlines(this)) {
            return mapOf("type" to "open_deadlines")
        }
        ZenShareShortcutsHelper.extractSharedImagesEvent(this, intent)?.let {
            return it
        }
        val data = intent.data
        if (intent.action == Intent.ACTION_VIEW && data != null) {
            val inviteQuery = data.getQueryParameter("invite")
            if (!inviteQuery.isNullOrBlank()) {
                return mapOf("type" to "open_invite", "value" to inviteQuery.trim())
            }
            if (data.scheme == "zen" && data.host == "invite") {
                val token = data.pathSegments.firstOrNull()?.trim()
                if (!token.isNullOrBlank()) {
                    return mapOf("type" to "open_invite", "value" to token)
                }
            }
        }
        return null
    }

    private fun extractWidgetAction(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        return when (intent.action) {
            ZenWidgetProvider.actionStartWidgetTimer(this) -> {
                val habitId = intent.getStringExtra(ZenWidgetProvider.EXTRA_HABIT_ID) ?: return null
                if (!intent.hasExtra(ZenWidgetProvider.EXTRA_PRESET_MINUTES)) return null
                mapOf(
                    "action" to "start",
                    "habitId" to habitId,
                    "presetMinutes" to intent.getIntExtra(ZenWidgetProvider.EXTRA_PRESET_MINUTES, 10)
                )
            }
            ZenWidgetProvider.actionOpenWidgetChat(this) -> {
                val habitId = intent.getStringExtra(ZenWidgetProvider.EXTRA_HABIT_ID) ?: return null
                mapOf(
                    "action" to "open",
                    "habitId" to habitId
                )
            }
            else -> null
        }
    }

    private fun extractTimerNotifAction(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val notifId = intent.getIntExtra(BlockEndReceiver.EXTRA_NOTIF_ID, -1)
        if (notifId > 0) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notifId)
        }
        return when (intent.action) {
            BlockEndReceiver.actionKeepGoing(this) -> mapOf(
                "action" to "keep_going",
                "sessionId" to intent.getStringExtra(BlockEndReceiver.EXTRA_SESSION_ID),
                "habitId" to intent.getStringExtra(BlockEndReceiver.EXTRA_HABIT_ID),
                "additionalMinutes" to intent.getIntExtra(BlockEndReceiver.EXTRA_ADDITIONAL_MINUTES, 10)
            )
            BlockEndReceiver.actionOpenHabitChat(this) -> mapOf(
                "action" to "open_habit",
                "sessionId" to intent.getStringExtra(BlockEndReceiver.EXTRA_SESSION_ID),
                "habitId" to intent.getStringExtra(BlockEndReceiver.EXTRA_HABIT_ID)
            )
            else -> null
        }
    }
}
