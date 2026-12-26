import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;

class ExportSnapshot {
  final String json;
  final String exportedLocalDate;
  final String? earliestDataDate;
  final String? latestDataDate;
  final int habitCount;
  final int sessionCount;
  final int bottleneckCount;

  const ExportSnapshot({
    required this.json,
    required this.exportedLocalDate,
    required this.earliestDataDate,
    required this.latestDataDate,
    required this.habitCount,
    required this.sessionCount,
    required this.bottleneckCount,
  });
}

class ExportImportService {
  static const int currentExportVersion = 1;

  static String _toLocalDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Exports all database tables up to the latest second, reconciling any
  /// finished timers first, sorting sessions newest-first, and including
  /// `earliestDataDate` / `latestDataDate` metadata at the top.
  static Future<ExportSnapshot> exportSnapshot(AppDatabase db) async {
    try {
      await db.reconcileExpiredTimedSessions();
    } catch (_) {
      // Safe fallback for older schema migration test databases.
    }

    final now = DateTime.now();
    final habitsList = await db.getAllHabits();
    final sessionsList = await (db.select(db.sessions)
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]))
        .get();
    final blocksList = await (db.select(db.sessionBlocks)
          ..orderBy([(b) => OrderingTerm.desc(b.startedAt)]))
        .get();
    final repLogsList = await (db.select(db.repLogs)
          ..orderBy([(r) => OrderingTerm.desc(r.loggedAt)]))
        .get();
    final calendarLinksList = await db.getAllCalendarLinks();
    final settingsMap = await db.getAllSettingsMap();

    final allDates = <String>[
      for (final s in sessionsList)
        if (s.localDate.trim().isNotEmpty) s.localDate.trim(),
      for (final r in repLogsList)
        if (r.localDate.trim().isNotEmpty) r.localDate.trim(),
    ]..sort();
    final earliestDate = allDates.isEmpty ? null : allDates.first;
    final latestDate = allDates.isEmpty ? null : allDates.last;
    final bottleneckCount = settingsMap.keys
        .where((k) => k.startsWith('bottleneck:'))
        .length;
    final exportedLocalDate = _toLocalDateKey(now);

    final payload = <String, dynamic>{
      'exportVersion': currentExportVersion,
      'schemaVersion': db.schemaVersion,
      'exportedAt': now.toUtc().toIso8601String(),
      'exportedLocalDate': exportedLocalDate,
      'earliestDataDate': earliestDate,
      'latestDataDate': latestDate,
      'counts': {
        'habits': habitsList.length,
        'sessions': sessionsList.length,
        'sessionBlocks': blocksList.length,
        'repLogs': repLogsList.length,
        'bottlenecks': bottleneckCount,
      },
      'habits': habitsList
          .map((h) => {
                'id': h.id,
                'parentId': h.parentId,
                'name': h.name,
                'type': h.type,
                'purpose': h.purpose,
                'goal': h.goal,
                'goalUnit': h.goalUnit,
                'defaultSessionTitle': h.defaultSessionTitle,
                'calendarColorId': h.calendarColorId,
                'presetsJson': h.presetsJson,
                'isGroup': h.isGroup,
                'sortOrder': h.sortOrder,
                'createdAt': h.createdAt,
                'isArchived': h.isArchived,
              })
          .toList(),
      'sessions': sessionsList
          .map((s) => {
                'id': s.id,
                'habitId': s.habitId,
                'title': s.title,
                'startedAt': s.startedAt,
                'endedAt': s.endedAt,
                'activeBlockEndAt': s.activeBlockEndAt,
                'isStopwatch': s.isStopwatch,
                'status': s.status,
                'totalMinutes': s.totalMinutes,
                'blockCount': s.blockCount,
                'calendarEventId': s.calendarEventId,
                'localDate': s.localDate,
                if (db.schemaVersion >= 2) 'notes': s.notes,
              })
          .toList(),
      'session_blocks': blocksList
          .map((b) => {
                'id': b.id,
                'sessionId': b.sessionId,
                'habitId': b.habitId,
                'blockIndex': b.blockIndex,
                'durationMinutes': b.durationMinutes,
                'isStopwatch': b.isStopwatch,
                'startedAt': b.startedAt,
                'targetEndAt': b.targetEndAt,
                'completedAt': b.completedAt,
                'localDate': b.localDate,
              })
          .toList(),
      'rep_logs': repLogsList
          .map((r) => {
                'id': r.id,
                'habitId': r.habitId,
                'parentHabitId': r.parentHabitId,
                'reps': r.reps,
                'loggedAt': r.loggedAt,
                'localDate': r.localDate,
                if (db.schemaVersion >= 2) 'notes': r.notes,
              })
          .toList(),
      'calendar_links': calendarLinksList
          .map((c) => {
                'id': c.id,
                'entityType': c.entityType,
                'entityId': c.entityId,
                'habitId': c.habitId,
                'localDate': c.localDate,
                'googleEventId': c.googleEventId,
                'calendarId': c.calendarId,
                'syncStatus': c.syncStatus,
                'payloadJson': c.payloadJson,
                'lastSyncedAt': c.lastSyncedAt,
                'lastError': c.lastError,
                'updatedAt': c.updatedAt,
                if (db.schemaVersion >= 3) 'retryCount': c.retryCount,
              })
          .toList(),
      'settings': settingsMap,
    };

    return ExportSnapshot(
      json: const JsonEncoder.withIndent('  ').convert(payload),
      exportedLocalDate: exportedLocalDate,
      earliestDataDate: earliestDate,
      latestDataDate: latestDate,
      habitCount: habitsList.length,
      sessionCount: sessionsList.length,
      bottleneckCount: bottleneckCount,
    );
  }

  /// Exports all database tables to a structured JSON string including
  /// `exportVersion`, `schemaVersion`, and `latestDataDate`.
  static Future<String> exportToJson(AppDatabase db) async {
    final snapshot = await exportSnapshot(db);
    return snapshot.json;
  }

  /// Exports directly from a raw SQLite file (e.g. `habits.backup-v{N}.sqlite` on the
  /// Migration Recovery Screen when a migration fails).
  static String exportRawSqliteFileToJson(String sqliteFilePath) {
    final file = File(sqliteFilePath);
    if (!file.existsSync()) {
      throw StateError('Backup database file does not exist: $sqliteFilePath');
    }

    final rawDb = raw_sqlite.sqlite3.open(sqliteFilePath);
    try {
      final versionRes = rawDb.select('PRAGMA user_version;');
      final schemaVersion = versionRes.isNotEmpty
          ? ((versionRes.first.values.first as int?) ?? 1)
          : 1;

      List<Map<String, dynamic>> selectTable(String table) {
        final exists = rawDb.select(
          "SELECT name FROM sqlite_master WHERE type='table' AND name=?;",
          [table],
        );
        if (exists.isEmpty) return [];
        final rows = rawDb.select('SELECT * FROM "$table";');
        return rows.map((r) => Map<String, dynamic>.from(r)).toList();
      }

      final rawHabits = selectTable('habits');
      final rawSessions = selectTable('sessions');
      final rawBlocks = selectTable('session_blocks');
      final rawReps = selectTable('rep_logs');
      final rawLinks = selectTable('calendar_links');
      final rawSettings = selectTable('settings');

      final settingsMap = <String, String>{
        for (final row in rawSettings)
          row['key'].toString(): row['value'].toString(),
      };

      final payload = <String, dynamic>{
        'exportVersion': currentExportVersion,
        'schemaVersion': schemaVersion,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'habits': rawHabits
            .map((h) => {
                  'id': h['id'],
                  'parentId': h['parent_id'],
                  'name': h['name'],
                  'type': h['type'],
                  'purpose': h['purpose'],
                  'goal': h['goal'],
                  'goalUnit': h['goal_unit'] ?? 'min',
                  'defaultSessionTitle': h['default_session_title'] ?? '',
                  'calendarColorId': h['calendar_color_id'] ?? '7',
                  'presetsJson': h['presets_json'] ?? '[]',
                  'isGroup': (h['is_group'] ?? 0) == 1,
                  'sortOrder': h['sort_order'] ?? 0,
                  'createdAt': h['created_at'] ?? 0,
                  'isArchived': (h['is_archived'] ?? 0) == 1,
                })
            .toList(),
        'sessions': rawSessions
            .map((s) => {
                  'id': s['id'],
                  'habitId': s['habit_id'],
                  'title': s['title'],
                  'startedAt': s['started_at'],
                  'endedAt': s['ended_at'],
                  'activeBlockEndAt': s['active_block_end_at'],
                  'isStopwatch': (s['is_stopwatch'] ?? 0) == 1,
                  'status': s['status'],
                  'totalMinutes': s['total_minutes'] ?? 0,
                  'blockCount': s['block_count'] ?? 1,
                  'calendarEventId': s['calendar_event_id'],
                  'localDate': s['local_date'],
                  if (s.containsKey('notes')) 'notes': s['notes'],
                })
            .toList(),
        'session_blocks': rawBlocks
            .map((b) => {
                  'id': b['id'],
                  'sessionId': b['session_id'],
                  'habitId': b['habit_id'],
                  'blockIndex': b['block_index'],
                  'durationMinutes': b['duration_minutes'],
                  'isStopwatch': (b['is_stopwatch'] ?? 0) == 1,
                  'startedAt': b['started_at'],
                  'targetEndAt': b['target_end_at'],
                  'completedAt': b['completed_at'],
                  'localDate': b['local_date'],
                })
            .toList(),
        'rep_logs': rawReps
            .map((r) => {
                  'id': r['id'],
                  'habitId': r['habit_id'],
                  'parentHabitId': r['parent_habit_id'],
                  'reps': r['reps'],
                  'loggedAt': r['logged_at'],
                  'localDate': r['local_date'],
                  if (r.containsKey('notes')) 'notes': r['notes'],
                })
            .toList(),
        'calendar_links': rawLinks
            .map((c) => {
                  'id': c['id'],
                  'entityType': c['entity_type'],
                  'entityId': c['entity_id'],
                  'habitId': c['habit_id'],
                  'localDate': c['local_date'],
                  'googleEventId': c['google_event_id'],
                  'calendarId': c['calendar_id'],
                  'syncStatus': c['sync_status'],
                  'payloadJson': c['payload_json'],
                  'lastSyncedAt': c['last_synced_at'],
                  'lastError': c['last_error'],
                  'updatedAt': c['updated_at'],
                  if (c.containsKey('retry_count'))
                    'retryCount': c['retry_count'],
                })
            .toList(),
        'settings': settingsMap,
      };

      return const JsonEncoder.withIndent('  ').convert(payload);
    } finally {
      rawDb.dispose();
    }
  }

  /// Runs step-by-step schema migrations on a parsed JSON export payload from
  /// [fromSchema] up to [toSchema] so exports from any earlier schemaVersion import cleanly.
  static Map<String, dynamic> migrateJsonPayloadStepByStep(
    Map<String, dynamic> input, {
    required int fromSchema,
    required int toSchema,
  }) {
    final migrated = jsonDecode(jsonEncode(input)) as Map<String, dynamic>;
    var current = fromSchema;

    while (current < toSchema) {
      if (current == 1) {
        // v1 -> v2: add nullable `notes` to sessions and rep_logs
        final sessions =
            (migrated['sessions'] as List<dynamic>? ?? <dynamic>[]);
        for (final item in sessions) {
          if (item is Map<String, dynamic> && !item.containsKey('notes')) {
            item['notes'] = null;
          }
        }
        final repLogs = (migrated['rep_logs'] as List<dynamic>? ?? <dynamic>[]);
        for (final item in repLogs) {
          if (item is Map<String, dynamic> && !item.containsKey('notes')) {
            item['notes'] = null;
          }
        }
        current = 2;
      } else if (current == 2) {
        // v2 -> v3: add `retryCount` (default 0) to calendar_links
        final links =
            (migrated['calendar_links'] as List<dynamic>? ?? <dynamic>[]);
        for (final item in links) {
          if (item is Map<String, dynamic> && !item.containsKey('retryCount')) {
            item['retryCount'] = item['retry_count'] ?? 0;
          }
        }
        current = 3;
      } else {
        current++;
      }
    }

    migrated['schemaVersion'] = toSchema;
    return migrated;
  }

  /// Imports a JSON backup (from the current or any earlier schemaVersion) into [db],
  /// preserving all IDs, habits, colors, sessions, blocks, rep logs, calendar links, and settings.
  ///
  /// When [replaceExisting] is true, clears pre-seeded starter chats/sessions first so
  /// migrating from personal Zen into Zen (Generalized) never creates duplicate chats.
  /// When [stripPersonalSyncSettings] is true, omits private cloud sync credentials and
  /// OAuth account keys so zero personal tokens transfer into a generalized install.
  static Future<void> importFromJson(
    AppDatabase db,
    String jsonString, {
    bool replaceExisting = false,
    bool stripPersonalSyncSettings = false,
  }) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid JSON backup root object.');
    }

    final exportVersion = decoded['exportVersion'] as int?;
    final sourceSchemaVersion = decoded['schemaVersion'] as int?;
    if (exportVersion == null || sourceSchemaVersion == null) {
      throw const FormatException(
        'JSON backup must include exportVersion and schemaVersion.',
      );
    }

    if (sourceSchemaVersion > db.schemaVersion) {
      throw DatabaseDowngradeException(
        databaseVersion: sourceSchemaVersion,
        appVersion: db.schemaVersion,
      );
    }

    final migrated = migrateJsonPayloadStepByStep(
      decoded,
      fromSchema: sourceSchemaVersion,
      toSchema: db.schemaVersion,
    );

    final habitsList = (migrated['habits'] as List<dynamic>? ?? const []);
    final sessionsList = (migrated['sessions'] as List<dynamic>? ?? const []);
    final blocksList =
        (migrated['session_blocks'] as List<dynamic>? ?? const []);
    final repLogsList = (migrated['rep_logs'] as List<dynamic>? ?? const []);
    final linksList =
        (migrated['calendar_links'] as List<dynamic>? ?? const []);
    final settingsObj = migrated['settings'];

    await db.transaction(() async {
      if (replaceExisting) {
        await db.delete(db.repLogs).go();
        await db.delete(db.calendarLinks).go();
        await db.delete(db.sessionBlocks).go();
        await db.delete(db.sessions).go();
        await db.delete(db.habits).go();
        await db.delete(db.settings).go();
      }

      for (final raw in habitsList) {
        final h = raw as Map<String, dynamic>;
        await db.into(db.habits).insertOnConflictUpdate(
              HabitsCompanion.insert(
                id: h['id'] as String,
                parentId: Value(h['parentId'] as String?),
                name: h['name'] as String,
                type: h['type'] as String,
                purpose: (h['purpose'] as String?) ?? '',
                goal: (h['goal'] as num).toInt(),
                goalUnit: Value((h['goalUnit'] as String?) ?? 'min'),
                defaultSessionTitle:
                    Value((h['defaultSessionTitle'] as String?) ?? ''),
                calendarColorId:
                    Value((h['calendarColorId'] as String?) ?? '7'),
                presetsJson: Value((h['presetsJson'] as String?) ?? '[]'),
                isGroup: Value((h['isGroup'] as bool?) ?? false),
                sortOrder: Value(((h['sortOrder'] as num?) ?? 0).toInt()),
                createdAt: ((h['createdAt'] as num?) ?? 0).toInt(),
                isArchived: Value((h['isArchived'] as bool?) ?? false),
              ),
            );
      }

      for (final raw in sessionsList) {
        final s = raw as Map<String, dynamic>;
        await db.into(db.sessions).insertOnConflictUpdate(
              SessionsCompanion.insert(
                id: s['id'] as String,
                habitId: s['habitId'] as String,
                title: s['title'] as String,
                startedAt: (s['startedAt'] as num).toInt(),
                endedAt: Value((s['endedAt'] as num?)?.toInt()),
                activeBlockEndAt:
                    Value((s['activeBlockEndAt'] as num?)?.toInt()),
                isStopwatch: Value((s['isStopwatch'] as bool?) ?? false),
                status: s['status'] as String,
                totalMinutes:
                    Value(((s['totalMinutes'] as num?) ?? 0).toInt()),
                blockCount: Value(((s['blockCount'] as num?) ?? 1).toInt()),
                calendarEventId: Value(s['calendarEventId'] as String?),
                localDate: s['localDate'] as String,
                notes: db.schemaVersion >= 2
                    ? Value(s['notes'] as String?)
                    : const Value.absent(),
              ),
            );
      }

      for (final raw in blocksList) {
        final b = raw as Map<String, dynamic>;
        await db.into(db.sessionBlocks).insertOnConflictUpdate(
              SessionBlocksCompanion.insert(
                id: b['id'] as String,
                sessionId: b['sessionId'] as String,
                habitId: b['habitId'] as String,
                blockIndex: (b['blockIndex'] as num).toInt(),
                durationMinutes: (b['durationMinutes'] as num).toInt(),
                isStopwatch: Value((b['isStopwatch'] as bool?) ?? false),
                startedAt: (b['startedAt'] as num).toInt(),
                targetEndAt: (b['targetEndAt'] as num).toInt(),
                completedAt: Value((b['completedAt'] as num?)?.toInt()),
                localDate: b['localDate'] as String,
              ),
            );
      }

      for (final raw in repLogsList) {
        final r = raw as Map<String, dynamic>;
        await db.into(db.repLogs).insertOnConflictUpdate(
              RepLogsCompanion.insert(
                id: r['id'] as String,
                habitId: r['habitId'] as String,
                parentHabitId: Value(r['parentHabitId'] as String?),
                reps: (r['reps'] as num).toInt(),
                loggedAt: (r['loggedAt'] as num).toInt(),
                localDate: r['localDate'] as String,
                notes: db.schemaVersion >= 2
                    ? Value(r['notes'] as String?)
                    : const Value.absent(),
              ),
            );
      }

      for (final raw in linksList) {
        final c = raw as Map<String, dynamic>;
        await db.into(db.calendarLinks).insertOnConflictUpdate(
              CalendarLinksCompanion.insert(
                id: c['id'] as String,
                entityType: c['entityType'] as String,
                entityId: c['entityId'] as String,
                habitId: c['habitId'] as String,
                localDate: c['localDate'] as String,
                googleEventId: Value(c['googleEventId'] as String?),
                calendarId: Value(c['calendarId'] as String?),
                syncStatus: c['syncStatus'] as String,
                payloadJson: c['payloadJson'] as String,
                lastSyncedAt: Value((c['lastSyncedAt'] as num?)?.toInt()),
                lastError: Value(c['lastError'] as String?),
                updatedAt: (c['updatedAt'] as num).toInt(),
                retryCount: db.schemaVersion >= 3
                    ? Value(((c['retryCount'] as num?) ?? 0).toInt())
                    : const Value.absent(),
              ),
            );
      }

      bool shouldSkipSetting(String key) {
        if (!stripPersonalSyncSettings) return false;
        if (key.startsWith('zen_cloud_')) return true;
        if (key == 'google_account_email' ||
            key == 'habit_ledger_calendar_id' ||
            key == 'habit_ledger_calendar_name') {
          return true;
        }
        return false;
      }

      if (settingsObj is Map<String, dynamic>) {
        for (final entry in settingsObj.entries) {
          if (shouldSkipSetting(entry.key)) continue;
          await db.setSetting(entry.key, entry.value.toString());
        }
      } else if (settingsObj is List<dynamic>) {
        for (final item in settingsObj) {
          if (item is Map<String, dynamic>) {
            final key = item['key'].toString();
            if (shouldSkipSetting(key)) continue;
            await db.setSetting(key, item['value'].toString());
          }
        }
      }

      if (replaceExisting) {
        await db.setSetting('seed_completed_v1', 'true');
      }
    });
  }
}
