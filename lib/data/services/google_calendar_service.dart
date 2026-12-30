import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';

class CalendarEventSpec {
  final String title;
  final String description;
  final String colorId;
  final bool isAllDay;
  final String localDate;
  final int? startEpochMs;
  final int? endEpochMs;

  const CalendarEventSpec({
    required this.title,
    required this.description,
    required this.colorId,
    required this.isAllDay,
    required this.localDate,
    this.startEpochMs,
    this.endEpochMs,
  });

  factory CalendarEventSpec.fromPayloadJson(String payloadJson) {
    final map = jsonDecode(payloadJson) as Map<String, dynamic>;
    return CalendarEventSpec(
      title: map['title'] as String? ?? 'Session',
      description: map['description'] as String? ?? '',
      colorId: map['colorId'] as String? ?? '7',
      isAllDay: map['isAllDay'] as bool? ?? false,
      localDate: map['localDate'] as String? ??
          HabitDateUtils.toLocalDateKey(DateTime.now()),
      startEpochMs: (map['startEpochMs'] as num?)?.toInt(),
      endEpochMs: (map['endEpochMs'] as num?)?.toInt(),
    );
  }
}

class RemoteCalendarInfo {
  final String id;
  final String summary;
  final String accountName;
  final bool isPrimary;

  const RemoteCalendarInfo({
    required this.id,
    required this.summary,
    this.accountName = '',
    this.isPrimary = false,
  });
}

abstract class CalendarRemoteGateway {
  Future<bool> get isAuthenticated;
  Future<String?> get signedInEmail;
  Future<String?> signInInteractive();
  Future<bool> trySilentSignIn();
  Future<void> signOut();
  Future<List<RemoteCalendarInfo>> listCalendars();
  Future<RemoteCalendarInfo> createCalendar(String summary);
  Future<String> createEvent(String calendarId, CalendarEventSpec spec);
  Future<void> updateEvent(
    String calendarId,
    String eventId,
    CalendarEventSpec spec,
  );
  Future<void> deleteEvent(String calendarId, String eventId);
}

/// Native Android CalendarContract gateway: connects directly to the user's
/// on-device Google Calendar account via standard Android Calendar permission.
/// Events sync automatically to Google Calendar across all devices with zero
/// OAuth verification blocks for any friend.
class NativeAndroidCalendarGateway implements CalendarRemoteGateway {
  static const MethodChannel _channel = MethodChannel(
    'com.zen.generalized/native_calendar',
  );

  bool _connected = false;
  String? _accountLabel;

  @override
  Future<bool> get isAuthenticated async {
    if (!_connected) return false;
    try {
      final hasPerm =
          await _channel.invokeMethod<bool>('hasPermission') ?? false;
      if (!hasPerm) _connected = false;
      return _connected;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> get signedInEmail async => _accountLabel;

  @override
  Future<String?> signInInteractive() async {
    final granted =
        await _channel.invokeMethod<bool>('requestPermission') ?? false;
    if (!granted) return null;

    final cals = await listCalendars();
    if (cals.isEmpty) {
      throw StateError(
        'No writable Google Calendar found on this device. Open Google Calendar once and sign in.',
      );
    }

    _connected = true;
    final primary = cals.first;
    _accountLabel = primary.accountName.isNotEmpty
        ? primary.accountName
        : primary.summary;
    return _accountLabel;
  }

  @override
  Future<bool> trySilentSignIn() async {
    try {
      final hasPerm =
          await _channel.invokeMethod<bool>('hasPermission') ?? false;
      if (!hasPerm) return false;
      final cals = await listCalendars();
      if (cals.isEmpty) return false;
      _connected = true;
      _accountLabel = cals.first.accountName.isNotEmpty
          ? cals.first.accountName
          : cals.first.summary;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    _connected = false;
    _accountLabel = null;
  }

  @override
  Future<List<RemoteCalendarInfo>> listCalendars() async {
    final raw =
        await _channel.invokeMethod<List<dynamic>>('listCalendars') ?? const [];
    final out = <RemoteCalendarInfo>[];
    for (final item in raw) {
      if (item is Map) {
        final id = item['id']?.toString() ?? '';
        final summary = item['summary']?.toString() ?? 'Calendar';
        final accountName = item['accountName']?.toString() ?? '';
        final isPrimary = item['isPrimary'] == true;
        if (id.isNotEmpty) {
          out.add(
            RemoteCalendarInfo(
              id: id,
              summary: summary,
              accountName: accountName,
              isPrimary: isPrimary,
            ),
          );
        }
      }
    }
    return out;
  }

  @override
  Future<RemoteCalendarInfo> createCalendar(String summary) async {
    // Device CalendarProvider cannot create a remote Google calendar without
    // sync-adapter privileges, so pick the user's primary Google Calendar.
    final cals = await listCalendars();
    if (cals.isEmpty) {
      throw StateError('No writable Google Calendar found on this device.');
    }
    return cals.first;
  }

  Map<String, dynamic> _specToArgs(String calendarId, CalendarEventSpec spec) {
    final int startMs;
    final int endMs;
    if (spec.isAllDay) {
      final startDay = HabitDateUtils.parseLocalDateKey(spec.localDate);
      final endDay = startDay.add(const Duration(days: 1));
      startMs = DateTime.utc(startDay.year, startDay.month, startDay.day)
          .millisecondsSinceEpoch;
      endMs = DateTime.utc(endDay.year, endDay.month, endDay.day)
          .millisecondsSinceEpoch;
    } else {
      startMs = spec.startEpochMs ?? DateTime.now().millisecondsSinceEpoch;
      endMs = spec.endEpochMs ?? (startMs + 600000);
    }
    return {
      'calendarId': calendarId,
      'title': spec.title,
      'description': spec.description,
      'startEpochMs': startMs,
      'endEpochMs': endMs,
      'colorId': GoogleCalendarColors.byId(spec.colorId).googleEventColorId,
      'isAllDay': spec.isAllDay,
    };
  }

  @override
  Future<String> createEvent(String calendarId, CalendarEventSpec spec) async {
    final id = await _channel.invokeMethod<String>(
      'createEvent',
      _specToArgs(calendarId, spec),
    );
    if (id == null || id.isEmpty) {
      throw StateError('Failed to create calendar event.');
    }
    return id;
  }

  @override
  Future<void> updateEvent(
    String calendarId,
    String eventId,
    CalendarEventSpec spec,
  ) async {
    final args = _specToArgs(calendarId, spec);
    args['eventId'] = eventId;
    await _channel.invokeMethod<void>('updateEvent', args);
  }

  @override
  Future<void> deleteEvent(String calendarId, String eventId) async {
    await _channel.invokeMethod<void>('deleteEvent', {
      'calendarId': calendarId,
      'eventId': eventId,
    });
  }
}

class GoogleCalendarService {
  static const String ledgerCalendarName = 'Habit Ledger';
  static const String settingCalendarIdKey = 'habit_ledger_calendar_id';
  static const String settingCalendarNameKey = 'habit_ledger_calendar_name';
  static const String settingGoogleEmailKey = 'google_account_email';
  static const String settingLastRepSyncDateKey = 'last_daily_rep_sync_date';

  final AppDatabase db;
  final CalendarRemoteGateway gateway;
  Future<int>? _activeSyncFuture;

  GoogleCalendarService({
    required this.db,
    CalendarRemoteGateway? gateway,
  }) : gateway = gateway ?? NativeAndroidCalendarGateway();

  Future<String?> getPersistedAccountEmail() =>
      db.getSetting(settingGoogleEmailKey);

  Future<String?> getPersistedLedgerCalendarId() =>
      db.getSetting(settingCalendarIdKey);

  Future<String?> getPersistedLedgerCalendarName() =>
      db.getSetting(settingCalendarNameKey);

  Future<List<RemoteCalendarInfo>> listAvailableCalendars() async {
    final authed = await gateway.isAuthenticated || await gateway.trySilentSignIn();
    if (!authed) return const [];
    return gateway.listCalendars();
  }

  Future<void> selectCalendar(RemoteCalendarInfo calendar) async {
    await db.setSetting(settingCalendarIdKey, calendar.id);
    await db.setSetting(settingCalendarNameKey, calendar.summary);
    if (calendar.accountName.isNotEmpty) {
      await db.setSetting(settingGoogleEmailKey, calendar.accountName);
    }
  }

  Future<String?> signInAndSetupLedger() async {
    final email = await gateway.signInInteractive();
    if (email == null) return null;
    await db.setSetting(settingGoogleEmailKey, email);
    await ensureHabitLedgerCalendarId();
    await syncAll(now: DateTime.now());
    return email;
  }

  Future<void> signOut() async {
    await gateway.signOut();
    await db.deleteSetting(settingGoogleEmailKey);
    await db.deleteSetting(settingCalendarIdKey);
    await db.deleteSetting(settingCalendarNameKey);
  }

  /// Resolves the target Google Calendar without ever creating duplicates:
  /// 1. Uses persisted `habit_ledger_calendar_id` if still available.
  /// 2. Reuses an existing calendar named "Habit Ledger" or "Zen" if present.
  /// 3. Falls back to the user's primary Google Calendar (or creates via gateway).
  Future<String> ensureHabitLedgerCalendarId() async {
    final persistedId = await db.getSetting(settingCalendarIdKey);
    final remoteCalendars = await gateway.listCalendars();

    if (persistedId != null && persistedId.isNotEmpty) {
      for (final cal in remoteCalendars) {
        if (cal.id == persistedId) {
          await db.setSetting(settingCalendarNameKey, cal.summary);
          return persistedId;
        }
      }
    }

    for (final cal in remoteCalendars) {
      final lower = cal.summary.trim().toLowerCase();
      if (lower == ledgerCalendarName.toLowerCase() || lower == 'zen') {
        await db.setSetting(settingCalendarIdKey, cal.id);
        await db.setSetting(settingCalendarNameKey, cal.summary);
        return cal.id;
      }
    }

    if (remoteCalendars.isNotEmpty) {
      final preferred = remoteCalendars.first;
      await db.setSetting(settingCalendarIdKey, preferred.id);
      await db.setSetting(settingCalendarNameKey, preferred.summary);
      return preferred.id;
    }

    final created = await gateway.createCalendar(ledgerCalendarName);
    await db.setSetting(settingCalendarIdKey, created.id);
    await db.setSetting(settingCalendarNameKey, created.summary);
    return created.id;
  }

  /// Syncs all pending calendar_links idempotently.
  Future<int> syncAll({
    DateTime? now,
    bool forceTodayReps = false,
  }) {
    final inFlight = _activeSyncFuture;
    if (inFlight != null) return inFlight;

    final future = _doSyncAll(now: now, forceTodayReps: forceTodayReps);
    _activeSyncFuture = future;
    future.whenComplete(() {
      if (identical(_activeSyncFuture, future)) {
        _activeSyncFuture = null;
      }
    });
    return future;
  }

  Future<int> _doSyncAll({
    DateTime? now,
    bool forceTodayReps = false,
  }) async {
    final current = now ?? DateTime.now();

    try {
      await db.prepareDailyRepSyncLinks(
        now: current,
        forceToday: forceTodayReps,
      );

      bool authed = await gateway.isAuthenticated;
      if (!authed) {
        final persistedEmail = await getPersistedAccountEmail();
        if (persistedEmail != null && persistedEmail.isNotEmpty) {
          authed = await gateway.trySilentSignIn();
        }
      }
      if (!authed) {
        return 0;
      }

      final pending = await db.getPendingCalendarLinks();
      if (pending.isEmpty) return 0;

      final calendarId = await ensureHabitLedgerCalendarId();
      int syncedCount = 0;

      for (final item in pending) {
        final link = await db.getCalendarLinkById(item.id) ?? item;
        if (link.syncStatus == 'synced') continue;
        try {
          if (link.syncStatus == 'pending_delete') {
            if (link.googleEventId != null && link.googleEventId!.isNotEmpty) {
              await gateway.deleteEvent(
                link.calendarId ?? calendarId,
                link.googleEventId!,
              );
            }
            await db.deleteCalendarLinkById(link.id);
            syncedCount++;
            continue;
          }
          final spec = CalendarEventSpec.fromPayloadJson(link.payloadJson);
          final targetCalId = (link.calendarId != null &&
                  link.calendarId!.isNotEmpty)
              ? link.calendarId!
              : calendarId;
          if (link.googleEventId != null && link.googleEventId!.isNotEmpty) {
            try {
              await gateway.updateEvent(
                targetCalId,
                link.googleEventId!,
                spec,
              );
              await db.markCalendarLinkSynced(
                linkId: link.id,
                googleEventId: link.googleEventId!,
                calendarId: targetCalId,
                now: current,
              );
            } catch (_) {
              // Event may have been deleted externally or live on an older device:
              // recreate it cleanly in the active calendar.
              final recreatedId = await gateway.createEvent(calendarId, spec);
              await db.markCalendarLinkSynced(
                linkId: link.id,
                googleEventId: recreatedId,
                calendarId: calendarId,
                now: current,
              );
            }
          } else {
            final eventId = await gateway.createEvent(calendarId, spec);
            await db.markCalendarLinkSynced(
              linkId: link.id,
              googleEventId: eventId,
              calendarId: calendarId,
              now: current,
            );
          }
          syncedCount++;
        } catch (e) {
          await db.markCalendarLinkFailed(
            linkId: link.id,
            error: e.toString(),
            now: current,
          );
        }
      }

      if (current.toLocal().hour >= 22 || forceTodayReps) {
        await db.setSetting(
          settingLastRepSyncDateKey,
          HabitDateUtils.toLocalDateKey(current),
        );
      }

      return syncedCount;
    } catch (_) {
      return 0;
    }
  }
}
