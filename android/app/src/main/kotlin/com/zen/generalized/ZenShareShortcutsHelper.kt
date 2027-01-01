package com.zen.generalized

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.webkit.MimeTypeMap
import androidx.core.app.Person
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.ColorUtils
import androidx.core.graphics.drawable.IconCompat
import org.json.JSONArray
import java.io.File
import java.io.FileOutputStream
import java.util.UUID

/**
 * Publishes Zen/Now chats as Android Direct Share Shortcuts (like WhatsApp top chats)
 * so sharing any screenshot or image surfaces your top chats right in the Android Share Sheet,
 * and copies incoming shared image URIs safely into persistent app storage.
 */
object ZenShareShortcutsHelper {
    const val SHARE_CATEGORY = "com.zen.generalized.category.IMAGE_SHARE_TARGET"
    private const val SHORTCUT_PREFIX = "chat_"

    fun publishChatShortcuts(context: Context, chatsJson: String) {
        try {
            val arr = JSONArray(chatsJson)
            val maxSlots = ShortcutManagerCompat.getMaxShortcutCountPerActivity(context)
                .coerceAtLeast(4)
                .coerceAtMost(6)
            val shortcuts = mutableListOf<ShortcutInfoCompat>()

            for (i in 0 until minOf(arr.length(), maxSlots)) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optString("id", "").trim()
                val name = obj.optString("name", "").trim()
                val colorHex = obj.optString("colorHex", "#EFCF5C").trim()
                if (id.isEmpty() || name.isEmpty()) continue

                val shortcutId = "$SHORTCUT_PREFIX$id"
                val icon = IconCompat.createWithAdaptiveBitmap(
                    renderChatShortcutBitmap(name, colorHex)
                )
                val person = Person.Builder()
                    .setName(name)
                    .setKey("zen_chat_$id")
                    .setIcon(icon)
                    .build()

                val launchIntent = Intent(Intent.ACTION_VIEW).apply {
                    setClassName(context.packageName, "com.zen.generalized.MainActivity")
                    putExtra("share_habit_id", id)
                }

                val info = ShortcutInfoCompat.Builder(context, shortcutId)
                    .setShortLabel(name)
                    .setLongLabel(name)
                    .setIcon(icon)
                    .setPerson(person)
                    .setLongLived(true)
                    .setRank(i)
                    .setCategories(setOf(SHARE_CATEGORY))
                    .setIntent(launchIntent)
                    .build()

                shortcuts.add(info)
            }

            if (shortcuts.isEmpty()) {
                ShortcutManagerCompat.removeAllDynamicShortcuts(context)
                return
            }

            // Replace dynamic shortcuts with exact top-ranked chat order
            ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts)
            // Also push top shortcuts so Android's ChooserActivity ranks them immediately
            for (info in shortcuts.reversed()) {
                ShortcutManagerCompat.pushDynamicShortcut(context, info)
            }
        } catch (_: Throwable) {
            // Never crash app startup if launcher/OS restricts dynamic shortcuts
        }
    }

    /**
     * Extracts shared image(s) and optional Direct Share target chat ID from an incoming
     * ACTION_SEND or ACTION_SEND_MULTIPLE intent, copying content:// URIs into persistent
     * private app storage so read permissions never expire.
     */
    fun extractSharedImagesEvent(context: Context, intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val action = intent.action ?: return null
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return null
        val mime = intent.type ?: ""
        if (!mime.startsWith("image/") && mime != "*/*") return null

        val uris = mutableListOf<Uri>()
        if (action == Intent.ACTION_SEND) {
            val single = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
            }
            if (single != null) uris.add(single)
        } else {
            val list = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            }
            if (list != null) uris.addAll(list)
        }

        if (uris.isEmpty()) return null

        val savedPaths = mutableListOf<String>()
        val destDir = File(context.filesDir, "shared_bottleneck_photos")
        if (!destDir.exists()) destDir.mkdirs()

        for (uri in uris) {
            val path = copyUriToPersistentFile(context, uri, destDir)
            if (path != null) savedPaths.add(path)
        }
        if (savedPaths.isEmpty()) return null

        // Resolve which chat was tapped in Direct Share (if any)
        var habitId: String? = null
        val shortcutId = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            intent.getStringExtra(Intent.EXTRA_SHORTCUT_ID)
        } else {
            intent.getStringExtra("android.intent.extra.shortcut.ID")
        }
        if (!shortcutId.isNullOrBlank() && shortcutId.startsWith(SHORTCUT_PREFIX)) {
            habitId = shortcutId.removePrefix(SHORTCUT_PREFIX).trim().ifEmpty { null }
        }
        if (habitId == null) {
            habitId = intent.getStringExtra("share_habit_id")?.trim()?.ifEmpty { null }
        }

        return mapOf(
            "type" to "share_images",
            "habitId" to habitId,
            "photoPaths" to savedPaths
        )
    }

    private fun copyUriToPersistentFile(context: Context, uri: Uri, destDir: File): String? {
        return try {
            val resolver = context.contentResolver
            val mime = resolver.getType(uri)
            val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime)
                ?.lowercase()
                ?.takeIf { it.isNotEmpty() && it.length <= 5 }
                ?: "jpg"
            val destFile = File(destDir, "${UUID.randomUUID()}.$ext")
            resolver.openInputStream(uri)?.use { input ->
                FileOutputStream(destFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null
            if (destFile.exists() && destFile.length() > 0L) destFile.absolutePath else null
        } catch (_: Throwable) {
            null
        }
    }

    /**
     * Draws a crisp 192x192 adaptive shortcut icon in the chat's frosted color
     * with a bold initial letter matching Zen's ink contrast rules.
     */
    private fun renderChatShortcutBitmap(name: String, colorHex: String): Bitmap {
        val size = 192
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)

        val baseColor = try {
            Color.parseColor(colorHex)
        } catch (_: Throwable) {
            Color.parseColor("#EFCF5C")
        }
        val topTint = ColorUtils.blendARGB(baseColor, Color.WHITE, 0.08f)
        val bottomTint = ColorUtils.blendARGB(baseColor, Color.BLACK, 0.14f)

        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, size.toFloat(), size.toFloat(),
                intArrayOf(topTint, baseColor, bottomTint),
                floatArrayOf(0f, 0.45f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, size.toFloat(), size.toFloat(), bgPaint)

        val luminance = ColorUtils.calculateLuminance(baseColor)
        val inkColor = if (luminance > 0.44) Color.parseColor("#111111") else Color.WHITE
        val initial = name.trim().firstOrNull()?.uppercaseChar()?.toString() ?: "Z"

        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = inkColor
            textSize = 68f
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val fm = textPaint.fontMetrics
        val centerY = size / 2f - (fm.ascent + fm.descent) / 2f
        canvas.drawText(initial, size / 2f, centerY, textPaint)
        return bmp
    }
}
