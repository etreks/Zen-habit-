package com.zen.generalized

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Lightweight background update checker: checks GitHub Releases periodically
 * (every ~2 hours, plus on boot) and posts a clean system notification whenever
 * a newer Zen release with a matching APK is published.
 */
class UpdateCheckReceiver : BroadcastReceiver() {
    companion object {
        private const val PREFS_NAME = "zen_update_prefs"
        private const val KEY_LAST_NOTIFIED_VERSION = "last_notified_version"
        private const val CHANNEL_ID = "zen_app_updates"
        private const val NOTIF_ID = 9501
        private const val ALARM_REQ_CODE = 9502
        private const val CHECK_INTERVAL_MS = 2L * 60L * 60L * 1000L // 2 hours
        private val executor = Executors.newSingleThreadExecutor()

        fun actionCheckUpdates(context: Context): String =
            "${context.packageName}.ACTION_CHECK_UPDATES"

        fun actionOpenUpdate(context: Context): String =
            "${context.packageName}.ACTION_OPEN_UPDATE"

        fun schedulePeriodicCheck(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(context, UpdateCheckReceiver::class.java).apply {
                action = actionCheckUpdates(context)
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val pi = PendingIntent.getBroadcast(context, ALARM_REQ_CODE, intent, flags)
            val triggerAt = SystemClock.elapsedRealtime() + (15L * 60L * 1000L)
            am.setInexactRepeating(
                AlarmManager.ELAPSED_REALTIME,
                triggerAt,
                CHECK_INTERVAL_MS,
                pi
            )
        }

        fun showUpdateNotification(context: Context, version: String, notes: String? = null) {
            val cleanVer = version.trim().removePrefix("v").removePrefix("V")
            if (cleanVer.isEmpty()) return

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(KEY_LAST_NOTIFIED_VERSION, cleanVer).apply()

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "Zen Updates",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Notifies you when a new Zen update is ready to install"
                }
                nm.createNotificationChannel(ch)
            }

            val openIntent = Intent(context, MainActivity::class.java).apply {
                action = actionOpenUpdate(context)
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val contentPi = PendingIntent.getActivity(context, NOTIF_ID, openIntent, piFlags)

            val summary = notes
                ?.lineSequence()
                ?.map { it.trim().removePrefix("#").removePrefix("-").removePrefix("*").trim() }
                ?.firstOrNull { it.isNotEmpty() && !it.startsWith("Zen v", ignoreCase = true) }
                ?: "Tap to download and install the latest Zen update."

            val notif = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Zen v$cleanVer is available")
                .setContentText(summary)
                .setStyle(NotificationCompat.BigTextStyle().bigText(summary))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(contentPi)
                .build()

            nm.notify(NOTIF_ID, notif)
        }

        private fun compareSemver(a: String, b: String): Int {
            fun parse(raw: String): List<Int> {
                return raw.trim()
                    .removePrefix("v")
                    .removePrefix("V")
                    .substringBefore("+")
                    .substringBefore("-")
                    .split(".")
                    .map { it.replace(Regex("[^0-9]"), "").toIntOrNull() ?: 0 }
            }
            val pa = parse(a)
            val pb = parse(b)
            val max = maxOf(pa.size, pb.size)
            for (i in 0 until max) {
                val va = pa.getOrElse(i) { 0 }
                val vb = pb.getOrElse(i) { 0 }
                if (va != vb) return va.compareTo(vb)
            }
            return 0
        }

        private fun getInstalledVersionName(context: Context): String {
            return try {
                val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    context.packageManager.getPackageInfo(
                        context.packageName,
                        PackageManager.PackageInfoFlags.of(0)
                    )
                } else {
                    @Suppress("DEPRECATION")
                    context.packageManager.getPackageInfo(context.packageName, 0)
                }
                pkgInfo.versionName ?: "5.0.0"
            } catch (_: Exception) {
                "5.0.0"
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED || action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            schedulePeriodicCheck(context)
            return
        }
        if (action != actionCheckUpdates(context)) return

        val pendingResult = goAsync()
        executor.execute {
            try {
                checkAndNotify(context.applicationContext)
            } catch (_: Exception) {
            } finally {
                pendingResult.finish()
            }
        }
    }

    private fun checkAndNotify(context: Context) {
        val installed = getInstalledVersionName(context)
        val pkgName = context.packageName
        val url = URL("https://api.github.com/repos/etreks/Zen-habit-/releases/latest")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 8000
            readTimeout = 8000
            setRequestProperty("Accept", "application/vnd.github+json")
            setRequestProperty("User-Agent", "Zen-Android-Updater")
        }
        try {
            if (conn.responseCode != 200) return
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            val json = JSONObject(body)
            val tag = json.optString("tag_name", "").trim().removePrefix("v").removePrefix("V")
            val notes = json.optString("body", "").trim()
            if (tag.isEmpty() || compareSemver(tag, installed) <= 0) return

            val assets = json.optJSONArray("assets") ?: return
            var hasMatchingApk = false
            for (i in 0 until assets.length()) {
                val asset = assets.optJSONObject(i) ?: continue
                val name = asset.optString("name", "").lowercase()
                if (!name.endsWith(".apk")) continue
                val matches = when (pkgName) {
                    "com.zen.now" -> name == "now.apk" || name.contains("now")
                    "com.satyampanwar.habitchats" ->
                        name == "zen-personal.apk" || name.contains("personal")
                    else -> name == "zen.apk" ||
                        (name.contains("zen") && !name.contains("personal") && !name.contains("now"))
                }
                if (matches) {
                    hasMatchingApk = true
                    break
                }
            }
            if (!hasMatchingApk) return

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val lastNotified = prefs.getString(KEY_LAST_NOTIFIED_VERSION, "") ?: ""
            if (compareSemver(tag, lastNotified) <= 0) return

            showUpdateNotification(context, tag, notes)
        } finally {
            conn.disconnect()
        }
    }
}
