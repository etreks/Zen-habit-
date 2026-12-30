package com.zen.generalized

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Color
import android.provider.CalendarContract
import androidx.core.content.ContextCompat
import java.util.TimeZone

/**
 * Native Android CalendarContract bridge so Zen writes focus blocks directly
 * to the user's on-device Google Calendar account — syncing automatically to
 * Google Calendar across all devices with standard system permission and zero
 * OAuth verification walls.
 */
object NativeCalendarHelper {

    private val googleColorIdToHex = mapOf(
        "1" to "#FF7986CB",  // Lavender
        "2" to "#FF33B679",  // Sage
        "3" to "#FF8E24AA",  // Grape
        "4" to "#FFE67C73",  // Flamingo
        "5" to "#FFF6BF26",  // Banana
        "6" to "#FFF4511E",  // Tangerine
        "7" to "#FF039BE5",  // Peacock
        "8" to "#FF616161",  // Graphite
        "9" to "#FF3F51B5",  // Blueberry
        "10" to "#FF0B8043", // Basil
        "11" to "#FFD50000"  // Tomato
    )

    fun hasCalendarPermission(context: Context): Boolean {
        val readOk = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.READ_CALENDAR
        ) == PackageManager.PERMISSION_GRANTED
        val writeOk = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.WRITE_CALENDAR
        ) == PackageManager.PERMISSION_GRANTED
        return readOk && writeOk
    }

    fun listWritableCalendars(context: Context): List<Map<String, Any?>> {
        if (!hasCalendarPermission(context)) return emptyList()

        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.ACCOUNT_TYPE,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.VISIBLE
        )

        val selection = "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ?"
        val selectionArgs = arrayOf(
            CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR.toString()
        )

        val results = mutableListOf<Map<String, Any?>>()
        context.contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            selection,
            selectionArgs,
            null
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars._ID)
            val nameIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME)
            val accNameIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.ACCOUNT_NAME)
            val accTypeIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.ACCOUNT_TYPE)
            val primaryIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.IS_PRIMARY)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idIdx).toString()
                val displayName = cursor.getString(nameIdx) ?: "Calendar"
                val accountName = cursor.getString(accNameIdx) ?: ""
                val accountType = cursor.getString(accTypeIdx) ?: ""
                val isPrimary = cursor.getInt(primaryIdx) == 1
                results.add(
                    mapOf(
                        "id" to id,
                        "summary" to displayName,
                        "accountName" to accountName,
                        "accountType" to accountType,
                        "isPrimary" to isPrimary
                    )
                )
            }
        }

        // Prioritize Google calendars (primary first, then secondary Google, then others)
        results.sortWith(
            compareByDescending<Map<String, Any?>> { it["accountType"] == "com.google" }
                .thenByDescending { it["isPrimary"] == true }
                .thenBy { (it["summary"] as? String ?: "").lowercase() }
        )
        return results
    }

    private fun resolveEventColorKey(
        context: Context,
        calendarId: Long,
        colorId: String
    ): Pair<String?, Int> {
        val fallbackColor = try {
            Color.parseColor(googleColorIdToHex[colorId] ?: "#FF039BE5")
        } catch (_: Exception) {
            Color.parseColor("#FF039BE5")
        }

        // Look up account for this calendar so we can match Google Calendar's exact COLOR_KEY
        var accountName: String? = null
        var accountType: String? = null
        context.contentResolver.query(
            ContentUris.withAppendedId(CalendarContract.Calendars.CONTENT_URI, calendarId),
            arrayOf(
                CalendarContract.Calendars.ACCOUNT_NAME,
                CalendarContract.Calendars.ACCOUNT_TYPE
            ),
            null,
            null,
            null
        )?.use { c ->
            if (c.moveToFirst()) {
                accountName = c.getString(0)
                accountType = c.getString(1)
            }
        }

        if (accountName != null && accountType != null) {
            context.contentResolver.query(
                CalendarContract.Colors.CONTENT_URI,
                arrayOf(
                    CalendarContract.Colors.COLOR_KEY,
                    CalendarContract.Colors.COLOR
                ),
                "${CalendarContract.Colors.ACCOUNT_NAME} = ? AND ${CalendarContract.Colors.ACCOUNT_TYPE} = ? AND ${CalendarContract.Colors.COLOR_TYPE} = ?",
                arrayOf(
                    accountName!!,
                    accountType!!,
                    CalendarContract.Colors.TYPE_EVENT.toString()
                ),
                null
            )?.use { c ->
                while (c.moveToNext()) {
                    val key = c.getString(0)
                    val colorInt = c.getInt(1)
                    if (key == colorId) {
                        return Pair(key, colorInt)
                    }
                }
            }
        }

        return Pair(null, fallbackColor)
    }

    fun createEvent(
        context: Context,
        calendarIdStr: String,
        title: String,
        description: String,
        startEpochMs: Long,
        endEpochMs: Long,
        colorId: String,
        isAllDay: Boolean
    ): String {
        if (!hasCalendarPermission(context)) {
            throw SecurityException("Calendar permission not granted.")
        }
        val calendarId = calendarIdStr.toLongOrNull()
            ?: throw IllegalArgumentException("Invalid calendarId: $calendarIdStr")

        val safeEnd = if (endEpochMs > startEpochMs) endEpochMs else startEpochMs + 60_000L
        val (colorKey, eventColor) = resolveEventColorKey(context, calendarId, colorId)

        val values = ContentValues().apply {
            put(CalendarContract.Events.CALENDAR_ID, calendarId)
            put(CalendarContract.Events.TITLE, title)
            put(CalendarContract.Events.DESCRIPTION, description)
            put(CalendarContract.Events.DTSTART, startEpochMs)
            put(CalendarContract.Events.DTEND, safeEnd)
            put(
                CalendarContract.Events.EVENT_TIMEZONE,
                if (isAllDay) "UTC" else TimeZone.getDefault().id
            )
            put(CalendarContract.Events.ALL_DAY, if (isAllDay) 1 else 0)
            if (colorKey != null) {
                put(CalendarContract.Events.EVENT_COLOR_KEY, colorKey)
            } else {
                put(CalendarContract.Events.EVENT_COLOR, eventColor)
            }
        }

        val uri = context.contentResolver.insert(CalendarContract.Events.CONTENT_URI, values)
            ?: throw IllegalStateException("Failed to insert calendar event.")
        return uri.lastPathSegment
            ?: throw IllegalStateException("Inserted event has no ID.")
    }

    fun updateEvent(
        context: Context,
        calendarIdStr: String,
        eventIdStr: String,
        title: String,
        description: String,
        startEpochMs: Long,
        endEpochMs: Long,
        colorId: String,
        isAllDay: Boolean
    ) {
        if (!hasCalendarPermission(context)) {
            throw SecurityException("Calendar permission not granted.")
        }
        val calendarId = calendarIdStr.toLongOrNull()
            ?: throw IllegalStateException("Invalid native calendarId: $calendarIdStr")
        val eventId = eventIdStr.toLongOrNull()
            ?: throw IllegalStateException("Invalid native eventId: $eventIdStr")
        val safeEnd = if (endEpochMs > startEpochMs) endEpochMs else startEpochMs + 60_000L
        val (colorKey, eventColor) = resolveEventColorKey(context, calendarId, colorId)

        val values = ContentValues().apply {
            put(CalendarContract.Events.TITLE, title)
            put(CalendarContract.Events.DESCRIPTION, description)
            put(CalendarContract.Events.DTSTART, startEpochMs)
            put(CalendarContract.Events.DTEND, safeEnd)
            put(
                CalendarContract.Events.EVENT_TIMEZONE,
                if (isAllDay) "UTC" else TimeZone.getDefault().id
            )
            put(CalendarContract.Events.ALL_DAY, if (isAllDay) 1 else 0)
            if (colorKey != null) {
                put(CalendarContract.Events.EVENT_COLOR_KEY, colorKey)
            } else {
                put(CalendarContract.Events.EVENT_COLOR, eventColor)
            }
        }

        val updateUri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)
        val rowsUpdated = context.contentResolver.update(updateUri, values, null, null)
        if (rowsUpdated <= 0) {
            throw IllegalStateException("Calendar event $eventId no longer exists.")
        }
    }

    fun deleteEvent(context: Context, eventIdStr: String) {
        if (!hasCalendarPermission(context)) {
            throw SecurityException("Calendar permission not granted.")
        }
        val eventId = eventIdStr.toLongOrNull() ?: return
        val deleteUri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)
        context.contentResolver.delete(deleteUri, null, null)
    }
}
