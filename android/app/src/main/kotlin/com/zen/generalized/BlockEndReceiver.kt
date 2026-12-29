package com.zen.generalized

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat

class BlockEndReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_BLOCK_ENDED = ".ACTION_BLOCK_ENDED"
        const val ACTION_KEEP_GOING_NOTIFICATION = ".ACTION_KEEP_GOING_NOTIFICATION"
        const val ACTION_OPEN_HABIT_CHAT = ".ACTION_OPEN_HABIT_CHAT"
        fun actionBlockEnded(context: Context): String = "${context.packageName}$ACTION_BLOCK_ENDED"
        fun actionKeepGoing(context: Context): String = "${context.packageName}$ACTION_KEEP_GOING_NOTIFICATION"
        fun actionOpenHabitChat(context: Context): String = "${context.packageName}$ACTION_OPEN_HABIT_CHAT"

        const val EXTRA_SESSION_ID = "session_id"
        const val EXTRA_HABIT_ID = "habit_id"
        const val EXTRA_HABIT_NAME = "habit_name"
        const val EXTRA_SESSION_TITLE = "session_title"
        const val EXTRA_TOTAL_MINUTES = "total_minutes"
        const val EXTRA_BLOCK_MINUTES = "block_minutes"
        const val EXTRA_ADDITIONAL_MINUTES = "additional_minutes"
        const val EXTRA_NOTIF_ID = "notif_id"
        const val EXTRA_ONGOING_NOTIF_ID = "ongoing_notif_id"

        // Bumped channel ID so Android never uses stale silent-vibration channel settings
        private const val CHANNEL_BLOCK_DONE = "habit_chats_block_done_haptic_v3"
        private const val CHANNEL_ONGOING = "habit_chats_ongoing_timer_v2"

        // Crisp, unmistakable 3-pulse haptic pattern (~980ms total, 100% silent — no audio)
        private val HAPTIC_TIMINGS = longArrayOf(0L, 220L, 110L, 220L, 110L, 320L)
        private val HAPTIC_AMPLITUDES = intArrayOf(0, 255, 0, 255, 0, 255)

        @Volatile
        private var lastHapticTriggeredAtMs: Long = 0L

        fun blockDoneNotificationId(sessionId: String): Int =
            200000 + ((sessionId.hashCode() and 0x7fffffff) % 100000)

        fun ongoingNotificationId(sessionId: String): Int =
            100000 + ((sessionId.hashCode() and 0x7fffffff) % 100000)

        fun alarmRequestCode(sessionId: String): Int =
            300000 + ((sessionId.hashCode() and 0x7fffffff) % 100000)

        fun formatMinutesCompact(minutes: Int): String {
            return if (minutes >= 60) {
                val h = minutes / 60
                val m = minutes % 60
                if (m == 0) "${h}h" else "${h}h ${m}m"
            } else {
                "${minutes}m"
            }
        }

        /**
         * Plays an unmistakable 3-pulse tactile haptic buzz directly on the hardware motor.
         * Uses USAGE_ALARM on Android 13+ so it fires reliably on Pixel 7 even when locked,
         * in Doze, in background, or when notification sound is silent.
         * Deduplicates within 4 seconds so background alarm + foreground ticker never double-buzz.
         */
        @Synchronized
        fun triggerBlockEndHaptic(context: Context) {
            val nowMs = SystemClock.elapsedRealtime()
            if (nowMs - lastHapticTriggeredAtMs in 0L..4000L) {
                return
            }
            lastHapticTriggeredAtMs = nowMs

            val appCtx = context.applicationContext
            val pm = appCtx.getSystemService(Context.POWER_SERVICE) as? PowerManager
            val wakeLock = try {
                pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "HabitChats:BlockEndHaptic")?.apply {
                    acquire(2000L)
                }
            } catch (_: Exception) {
                null
            }

            try {
                val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val vm = appCtx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                    vm?.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    appCtx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                }

                if (vibrator == null || !vibrator.hasVibrator()) return

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val effect = if (vibrator.hasAmplitudeControl()) {
                        VibrationEffect.createWaveform(HAPTIC_TIMINGS, HAPTIC_AMPLITUDES, -1)
                    } else {
                        VibrationEffect.createWaveform(HAPTIC_TIMINGS, -1)
                    }

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val attrs = VibrationAttributes.Builder()
                            .setUsage(VibrationAttributes.USAGE_ALARM)
                            .build()
                        vibrator.vibrate(effect, attrs)
                    } else {
                        @Suppress("DEPRECATION")
                        val audioAttrs = android.media.AudioAttributes.Builder()
                            .setUsage(android.media.AudioAttributes.USAGE_ALARM)
                            .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                        @Suppress("DEPRECATION")
                        vibrator.vibrate(effect, audioAttrs)
                    }
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(HAPTIC_TIMINGS, -1)
                }
            } catch (_: Exception) {
            } finally {
                // Keep brief wakelock until Android's timeout auto-releases after 2s so waveform completes
                if (wakeLock != null && !wakeLock.isHeld) {
                    // no-op
                }
            }
        }

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_BLOCK_DONE,
                "Block Completed (Haptic)",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Minimalistic haptic notification when a 10/20/30/40m focus block ends, with 1-tap keep-going actions."
                setSound(null, null)
                enableVibration(true)
                vibrationPattern = HAPTIC_TIMINGS
                setShowBadge(true)
            }
            nm.createNotificationChannel(channel)

            val ongoingChannel = NotificationChannel(
                CHANNEL_ONGOING,
                "Active Focus Timer",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Minimal live countdown for active focus sessions (silent)."
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }
            nm.createNotificationChannel(ongoingChannel)
        }

        fun showOngoingTimerNotification(
            context: Context,
            sessionId: String,
            habitId: String,
            habitName: String,
            sessionTitle: String,
            isCountDown: Boolean,
            referenceEpochMs: Long,
            notifIdOverride: Int = -1
        ) {
            ensureChannel(context)
            val nowMs = System.currentTimeMillis()
            val remainingMs = if (isCountDown) referenceEpochMs - nowMs else -1L
            if (isCountDown && remainingMs <= 0L) return

            val baseElapsed = if (isCountDown) {
                SystemClock.elapsedRealtime() + remainingMs
            } else {
                val elapsedSoFar = (nowMs - referenceEpochMs).coerceAtLeast(0L)
                SystemClock.elapsedRealtime() - elapsedSoFar
            }

            val cleanHabit = habitName.trim()
            val cleanTitle = sessionTitle.trim()
            val isDefaultTitle = cleanTitle.isEmpty() ||
                cleanTitle.equals("$cleanHabit Session", ignoreCase = true) ||
                cleanTitle.equals(cleanHabit, ignoreCase = true)
            val labelText = when {
                !isCountDown && isDefaultTitle -> "$cleanHabit · Stopwatch"
                isDefaultTitle -> cleanHabit
                else -> "$cleanHabit · $cleanTitle"
            }

            val contentView = RemoteViews(context.packageName, R.layout.ongoing_timer_notification).apply {
                setTextViewText(R.id.notif_habit_label, labelText)
                setChronometer(R.id.notif_chronometer, baseElapsed, null, true)
                setChronometerCountDown(R.id.notif_chronometer, isCountDown)
            }

            val notifId = if (notifIdOverride > 0) notifIdOverride else ongoingNotificationId(sessionId)

            val openIntent = Intent(context, MainActivity::class.java).apply {
                action = actionOpenHabitChat(context)
                putExtra(EXTRA_HABIT_ID, habitId)
                putExtra(EXTRA_SESSION_ID, sessionId)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                notifId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val builder = NotificationCompat.Builder(context, CHANNEL_ONGOING)
                .setSmallIcon(R.drawable.ic_stat_zen)
                .setOngoing(true)
                .setAutoCancel(false)
                .setSilent(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .setGroup("habit_chats_live_timer_$sessionId")
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setStyle(NotificationCompat.DecoratedCustomViewStyle())
                .setCustomContentView(contentView)
                .setCustomBigContentView(contentView)
                .setContentIntent(openPending)

            if (isCountDown && remainingMs > 0L) {
                builder.setTimeoutAfter(remainingMs)
            }

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(notifId, builder.build())
        }

        fun scheduleBlockEndAlarm(
            context: Context,
            sessionId: String,
            habitId: String,
            habitName: String,
            sessionTitle: String,
            targetEndAtMs: Long,
            totalMinutes: Int,
            blockMinutes: Int,
            ongoingNotifId: Int = -1
        ) {
            ensureChannel(context)
            val nowMs = System.currentTimeMillis()
            if (targetEndAtMs <= nowMs) return

            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, BlockEndReceiver::class.java).apply {
                action = actionBlockEnded(context)
                putExtra(EXTRA_SESSION_ID, sessionId)
                putExtra(EXTRA_HABIT_ID, habitId)
                putExtra(EXTRA_HABIT_NAME, habitName)
                putExtra(EXTRA_SESSION_TITLE, sessionTitle)
                putExtra(EXTRA_TOTAL_MINUTES, totalMinutes)
                putExtra(EXTRA_BLOCK_MINUTES, blockMinutes)
                putExtra(EXTRA_ONGOING_NOTIF_ID, ongoingNotifId)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                alarmRequestCode(sessionId),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val showIntent = Intent(context, MainActivity::class.java).apply {
                action = actionOpenHabitChat(context)
                putExtra(EXTRA_HABIT_ID, habitId)
                putExtra(EXTRA_SESSION_ID, sessionId)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val showPending = PendingIntent.getActivity(
                context,
                alarmRequestCode(sessionId) + 1,
                showIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            try {
                val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
                if (canExact) {
                    // setAlarmClock fires at the exact second even when Pixel 7 is in Deep Doze!
                    am.setAlarmClock(AlarmManager.AlarmClockInfo(targetEndAtMs, showPending), pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, targetEndAtMs, pi)
                }
            } catch (_: Exception) {
                try {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, targetEndAtMs, pi)
                } catch (_: Exception) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, targetEndAtMs, pi)
                }
            }
        }

        fun cancelBlockEndAlarmAndNotification(
            context: Context,
            sessionId: String,
            ongoingNotifId: Int = -1
        ) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, BlockEndReceiver::class.java).apply {
                action = actionBlockEnded(context)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                alarmRequestCode(sessionId),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.cancel(pi)

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(blockDoneNotificationId(sessionId))
            nm.cancel(ongoingNotificationId(sessionId))
            if (ongoingNotifId > 0) {
                nm.cancel(ongoingNotifId)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != actionBlockEnded(context)) return

        val sessionId = intent.getStringExtra(EXTRA_SESSION_ID) ?: return
        val habitId = intent.getStringExtra(EXTRA_HABIT_ID) ?: "study"
        val habitName = intent.getStringExtra(EXTRA_HABIT_NAME) ?: "Habit"
        val totalMinutes = intent.getIntExtra(EXTRA_TOTAL_MINUTES, 10)
        val blockMinutes = intent.getIntExtra(EXTRA_BLOCK_MINUTES, 10)
        val passedOngoingId = intent.getIntExtra(EXTRA_ONGOING_NOTIF_ID, -1)

        ensureChannel(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // Dismiss ongoing countdown notification now that the block ended
        if (passedOngoingId > 0) {
            nm.cancel(passedOngoingId)
        }
        nm.cancel(ongoingNotificationId(sessionId))

        val notifId = blockDoneNotificationId(sessionId)
        val isGym = habitId.equals("gym", ignoreCase = true)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            action = actionOpenHabitChat(context)
            putExtra(EXTRA_HABIT_ID, habitId)
            putExtra(EXTRA_SESSION_ID, sessionId)
            putExtra(EXTRA_NOTIF_ID, notifId)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPending = PendingIntent.getActivity(
            context,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val title = "$habitName · ${formatMinutesCompact(totalMinutes)} done"
        val body = if (isGym) "Session saved" else "Keep going?"

        val builder = NotificationCompat.Builder(context, CHANNEL_BLOCK_DONE)
            .setSmallIcon(R.drawable.ic_stat_zen)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(openPending)
            .setSound(null)
            .setVibrate(HAPTIC_TIMINGS)

        if (!isGym) {
            // Up to 3 crisp 1-tap keep-going actions right on the notification
            val quickOptions = if (blockMinutes == 40) listOf(10, 20, 40) else listOf(10, 20, 30)
            quickOptions.forEachIndexed { index, mins ->
                val actionIntent = Intent(context, MainActivity::class.java).apply {
                    action = actionKeepGoing(context)
                    putExtra(EXTRA_SESSION_ID, sessionId)
                    putExtra(EXTRA_HABIT_ID, habitId)
                    putExtra(EXTRA_ADDITIONAL_MINUTES, mins)
                    putExtra(EXTRA_NOTIF_ID, notifId)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                val actionPending = PendingIntent.getActivity(
                    context,
                    notifId + 1000 + index * 100 + mins,
                    actionIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                builder.addAction(0, "+${mins}m", actionPending)
            }
        }

        nm.notify(notifId, builder.build())
        // Fire crisp direct hardware haptic pulse so user ALWAYS feels block end even on silent/locked screen
        triggerBlockEndHaptic(context)
    }
}
