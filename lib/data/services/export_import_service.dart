import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;

class ImportSummary {
  final int habitCount;
  final int sessionCount;
  final int blockCount;
  final int bottleneckCount;
  final int milestoneCount;
  final int repLogCount;
  final int calendarLinkCount;
  final String? earliestDataDate;
  final String? latestDataDate;
  final int byteLength;
  final bool isCompactFormat;

  const ImportSummary({
    required this.habitCount,
    required this.sessionCount,
    required this.blockCount,
    required this.bottleneckCount,
    required this.milestoneCount,
    required this.repLogCount,
    required this.calendarLinkCount,
    required this.earliestDataDate,
    required this.latestDataDate,
    required this.byteLength,
    required this.isCompactFormat,
  });

  String get shortSummary =>
      '$habitCount chats · $sessionCount sessions · $blockCount blocks · $bottleneckCount bottlenecks';
}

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
  static const String compactPrefix = 'ZEN_GZ:';
  static const List<String> _preservedAccountSettingKeys = [
    'zen_account_token',
    'zen_account_email',
    'zen_account_user_id',
    'zen_account_owner_user_id',
    'zen_account_last_sync_iso',
  ];

  static String encodeCompactBackup(String jsonStr) {
    final gzBytes = gzip.encode(utf8.encode(jsonStr));
    return '$compactPrefix${base64Encode(gzBytes)}';
  }

  static ({String json, bool isCompact}) decodeRawBackup(String rawInput) {
    final cleaned = rawInput.replaceFirst('\uFEFF', '').trim();
    if (cleaned.isEmpty) {
      throw const FormatException('Backup is empty.');
    }

    if (cleaned.startsWith(compactPrefix)) {
      final b64 = cleaned
          .substring(compactPrefix.length)
          .replaceAll(RegExp(r'\s+'), '');
      if (b64.isEmpty) {
        throw const FormatException('Compact backup is empty.');
      }
      try {
        final decodedBytes = base64Decode(b64);
        final jsonBytes = gzip.decode(decodedBytes);
        return (json: utf8.decode(jsonBytes), isCompact: true);
      } catch (_) {
        throw FormatException(
          'Compact backup was corrupted or cut off (${(cleaned.length / 1024).toStringAsFixed(0)} KB). Tap "Choose .json file" instead.',
        );
      }
    }

    try {
      jsonDecode(cleaned);
      return (json: cleaned, isCompact: false);
    } on FormatException {
      final firstBrace = cleaned.indexOf('{');
      final lastBrace = cleaned.lastIndexOf('}');
      if (firstBrace != -1 && lastBrace > firstBrace) {
        final sliced = cleaned.substring(firstBrace, lastBrace + 1);
        try {
          jsonDecode(sliced);
          return (json: sliced, isCompact: false);
        } on FormatException {
          // Fall through to helpful error below.
        }
      }
      if (cleaned.startsWith('{') && !cleaned.endsWith('}')) {
        throw FormatException(
          'Backup text was cut off (${(cleaned.length / 1024).toStringAsFixed(0)} KB). Android clipboard truncates large JSON — tap "Choose .json file" instead.',
        );
      }
      throw const FormatException(
        'Backup text is not valid JSON. Tap "Choose .json file" to import the exported .json file directly.',
      );
    }
  }

  static bool _asBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      if (lower == 'true' || lower == '1') return true;
      if (lower == 'false' || lower == '0') return false;
    }
    return fallback;
  }

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = num.tryParse(value.trim());
      if (parsed != null) return parsed.toInt();
    }
    return fallback;
  }

  static int? _asNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = num.tryParse(value.trim());
      if (parsed != null) return parsed.toInt();
    }
    return null;
  }

  static String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static int _countMilestonesFromJsonString(String rawBnJson) {
    final parsed = BottleneckItem.tryParse(rawBnJson);
    return parsed?.milestones.length ?? 0;
  }

  static Map<String, dynamic> _extractDecodedRoot(String rawInput) {
    final decodedPair = decodeRawBackup(rawInput);
    final decoded = jsonDecode(decodedPair.json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid JSON backup root object.');
    }
    return decoded;
  }

  static ImportSummary parseAndPreview(String rawInput) {
    final decodedPair = decodeRawBackup(rawInput);
    final decoded = jsonDecode(decodedPair.json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid JSON backup root object.');
    }

    final habitsRaw = decoded['habits'];
    if (habitsRaw is! List<dynamic>) {
      throw const FormatException(
        'This file does not look like a Zen backup (missing habits list).',
      );
    }

    final sessionsList = decoded['sessions'] as List<dynamic>? ?? const [];
    final blocksList = (decoded['session_blocks'] ?? decoded['sessionBlocks'])
            as List<dynamic>? ??
        const [];
    final repLogsList = (decoded['rep_logs'] ?? decoded['repLogs'])
            as List<dynamic>? ??
        const [];
    final linksList = (decoded['calendar_links'] ?? decoded['calendarLinks'])
            as List<dynamic>? ??
        const [];

    final seenBottleneckKeys = <String>{};
    int milestoneCount = 0;

    final settingsObj = decoded['settings'];
    if (settingsObj is Map<String, dynamic>) {
      for (final entry in settingsObj.entries) {
        if (entry.key.startsWith('bottleneck:')) {
          seenBottleneckKeys.add(entry.key);
          milestoneCount += _countMilestonesFromJsonString(
            entry.value.toString(),
          );
        }
      }
    } else if (settingsObj is List<dynamic>) {
      for (final item in settingsObj) {
        if (item is Map<String, dynamic>) {
          final key = _asString(item['key']);
          if (key.startsWith('bottleneck:')) {
            seenBottleneckKeys.add(key);
            milestoneCount += _countMilestonesFromJsonString(
              _asString(item['value']),
            );
          }
        }
      }
    }

    final topBottlenecks = decoded['bottlenecks'] as List<dynamic>? ?? const [];
    for (final raw in topBottlenecks) {
      if (raw is Map<String, dynamic>) {
        final rawStr = jsonEncode(raw);
        final item = BottleneckItem.tryParse(rawStr);
        if (item != null) {
          final key = 'bottleneck:${item.habitId}:${item.id}';
          if (seenBottleneckKeys.add(key)) {
            milestoneCount += item.milestones.length;
          }
        }
      }
    }

    final dates = <String>[
      for (final s in sessionsList)
        if (s is Map<String, dynamic> &&
            _asString(s['localDate']).trim().isNotEmpty)
          _asString(s['localDate']).trim(),
      for (final r in repLogsList)
        if (r is Map<String, dynamic> &&
            _asString(r['localDate']).trim().isNotEmpty)
          _asString(r['localDate']).trim(),
    ]..sort();

    return ImportSummary(
      habitCount: habitsRaw.whereType<Map<String, dynamic>>().length,
      sessionCount: sessionsList.whereType<Map<String, dynamic>>().length,
      blockCount: blocksList.whereType<Map<String, dynamic>>().length,
      bottleneckCount: seenBottleneckKeys.length,
      milestoneCount: milestoneCount,
      repLogCount: repLogsList.whereType<Map<String, dynamic>>().length,
      calendarLinkCount: linksList.whereType<Map<String, dynamic>>().length,
      earliestDataDate: dates.isEmpty ? null : dates.first,
      latestDataDate: dates.isEmpty ? null : dates.last,
      byteLength: utf8.encode(decodedPair.json).length,
      isCompactFormat: decodedPair.isCompact,
    );
  }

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
    final rawSettingsMap = await db.getAllSettingsMap();
    // Never leak live bearer JWT auth tokens into exported JSON/clipboard backups.
    final settingsMap = Map<String, String>.from(rawSettingsMap)
      ..remove('zen_account_token');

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
          if (row['key'].toString() != 'zen_account_token')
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

  /// Imports a JSON backup (standard export OR Web/Cloud sync shape OR `ZEN_GZ:` compact)
  /// from the current or any earlier schemaVersion into [db], preserving all IDs, habits,
  /// colors, sessions, blocks, rep logs, calendar links, bottlenecks, milestones, notes,
  /// and settings.
  ///
  /// When [replaceExisting] is true, clears pre-seeded starter chats/sessions first so
  /// migrating never creates duplicate chats, while preserving any active signed-in
  /// `zen_account_*` credentials.
  /// When [stripPersonalSyncSettings] is true, omits private cloud sync timestamps and
  /// OAuth account keys so zero personal tokens transfer into a generalized install.
  static Future<ImportSummary> importFromJson(
    AppDatabase db,
    String jsonString, {
    bool replaceExisting = false,
    bool stripPersonalSyncSettings = false,
  }) async {
    final decodedPair = decodeRawBackup(jsonString);
    final decoded = _extractDecodedRoot(decodedPair.json);

    final hasHabitsList = decoded['habits'] is List<dynamic>;
    final exportVersion =
        _asNullableInt(decoded['exportVersion']) ?? (hasHabitsList ? 1 : null);
    final sourceSchemaVersion =
        _asNullableInt(decoded['schemaVersion']) ?? (hasHabitsList ? 1 : null);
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
        ((migrated['session_blocks'] ?? migrated['sessionBlocks'])
                as List<dynamic>? ??
            const []);
    final repLogsList =
        ((migrated['rep_logs'] ?? migrated['repLogs']) as List<dynamic>? ??
            const []);
    final linksList =
        ((migrated['calendar_links'] ?? migrated['calendarLinks'])
                as List<dynamic>? ??
            const []);
    final settingsObj = migrated['settings'];
    final topBottlenecks =
        (migrated['bottlenecks'] as List<dynamic>? ?? const []);
    final topSessionBns = migrated['sessionBottlenecks'];
    final topSessionBnNotes = migrated['sessionBottleneckNotes'];
    final topLastBns = migrated['lastBottlenecks'];

    int insertedHabits = 0;
    int insertedSessions = 0;
    int insertedBlocks = 0;
    int insertedRepLogs = 0;
    int insertedLinks = 0;
    final bottleneckKeys = <String>{};
    int milestoneCount = 0;
    final insertedDates = <String>[];

    await db.transaction(() async {
      final preservedAccountValues = <String, String>{};
      if (replaceExisting) {
        for (final key in _preservedAccountSettingKeys) {
          final existing = await db.getSetting(key);
          if (existing != null && existing.isNotEmpty) {
            preservedAccountValues[key] = existing;
          }
        }
        await db.delete(db.repLogs).go();
        await db.delete(db.calendarLinks).go();
        await db.delete(db.sessionBlocks).go();
        await db.delete(db.sessions).go();
        await db.delete(db.habits).go();
        await db.delete(db.settings).go();
      }

      final validHabitIds = <String>{};
      if (!replaceExisting) {
        for (final existingHabit in await db.getAllHabits()) {
          validHabitIds.add(existingHabit.id);
        }
      }

      for (final raw in habitsList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = _asString(raw['id']).trim();
        if (id.isEmpty) continue;
        final rawCreatedAt = _asInt(raw['createdAt']);
        await db.into(db.habits).insertOnConflictUpdate(
              HabitsCompanion.insert(
                id: id,
                parentId: Value(raw['parentId']?.toString()),
                name: _asString(raw['name'], fallback: 'Focus'),
                type: _asString(raw['type'], fallback: 'timed'),
                purpose: _asString(raw['purpose']),
                goal: _asInt(raw['goal'], fallback: 45),
                goalUnit: Value(_asString(raw['goalUnit'], fallback: 'min')),
                defaultSessionTitle: Value(
                  _asString(raw['defaultSessionTitle']),
                ),
                calendarColorId: Value(
                  _asString(raw['calendarColorId'], fallback: '7'),
                ),
                presetsJson: Value(
                  _asString(raw['presetsJson'], fallback: '[]'),
                ),
                isGroup: Value(_asBool(raw['isGroup'])),
                sortOrder: Value(_asInt(raw['sortOrder'])),
                createdAt: rawCreatedAt > 0
                    ? rawCreatedAt
                    : DateTime.now().millisecondsSinceEpoch,
                isArchived: Value(_asBool(raw['isArchived'])),
              ),
            );
        validHabitIds.add(id);
        insertedHabits++;
      }

      final validSessionIds = <String>{};
      if (!replaceExisting) {
        for (final existingSession in await db.select(db.sessions).get()) {
          validSessionIds.add(existingSession.id);
        }
      }

      for (final raw in sessionsList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = _asString(raw['id']).trim();
        final habitId = _asString(raw['habitId']).trim();
        if (id.isEmpty || habitId.isEmpty || !validHabitIds.contains(habitId)) {
          continue;
        }
        final localDate = _asString(raw['localDate']);
        await db.into(db.sessions).insertOnConflictUpdate(
              SessionsCompanion.insert(
                id: id,
                habitId: habitId,
                title: _asString(raw['title'], fallback: 'Session'),
                startedAt: _asInt(raw['startedAt']),
                endedAt: Value(_asNullableInt(raw['endedAt'])),
                activeBlockEndAt:
                    Value(_asNullableInt(raw['activeBlockEndAt'])),
                isStopwatch: Value(_asBool(raw['isStopwatch'])),
                status: _asString(raw['status'], fallback: 'completed'),
                totalMinutes: Value(_asInt(raw['totalMinutes'])),
                blockCount: Value(_asInt(raw['blockCount'], fallback: 1)),
                calendarEventId: Value(raw['calendarEventId']?.toString()),
                localDate: localDate,
                notes: db.schemaVersion >= 2
                    ? Value(raw['notes']?.toString())
                    : const Value.absent(),
              ),
            );
        validSessionIds.add(id);
        insertedSessions++;
        if (localDate.trim().isNotEmpty) {
          insertedDates.add(localDate.trim());
        }
      }

      for (final raw in blocksList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = _asString(raw['id']).trim();
        final sessionId = _asString(raw['sessionId']).trim();
        final habitId = _asString(raw['habitId']).trim();
        if (id.isEmpty ||
            !validSessionIds.contains(sessionId) ||
            !validHabitIds.contains(habitId)) {
          continue;
        }
        await db.into(db.sessionBlocks).insertOnConflictUpdate(
              SessionBlocksCompanion.insert(
                id: id,
                sessionId: sessionId,
                habitId: habitId,
                blockIndex: _asInt(raw['blockIndex'], fallback: 1),
                durationMinutes: _asInt(raw['durationMinutes']),
                isStopwatch: Value(_asBool(raw['isStopwatch'])),
                startedAt: _asInt(raw['startedAt']),
                targetEndAt: _asInt(raw['targetEndAt']),
                completedAt: Value(_asNullableInt(raw['completedAt'])),
                localDate: _asString(raw['localDate']),
              ),
            );
        insertedBlocks++;
      }

      for (final raw in repLogsList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = _asString(raw['id']).trim();
        final habitId = _asString(raw['habitId']).trim();
        if (id.isEmpty || !validHabitIds.contains(habitId)) continue;
        final localDate = _asString(raw['localDate']);
        await db.into(db.repLogs).insertOnConflictUpdate(
              RepLogsCompanion.insert(
                id: id,
                habitId: habitId,
                parentHabitId: Value(raw['parentHabitId']?.toString()),
                reps: _asInt(raw['reps']),
                loggedAt: _asInt(raw['loggedAt']),
                localDate: localDate,
                notes: db.schemaVersion >= 2
                    ? Value(raw['notes']?.toString())
                    : const Value.absent(),
              ),
            );
        insertedRepLogs++;
        if (localDate.trim().isNotEmpty) {
          insertedDates.add(localDate.trim());
        }
      }

      if (!stripPersonalSyncSettings) {
        for (final raw in linksList) {
          if (raw is! Map<String, dynamic>) continue;
          final id = _asString(raw['id']).trim();
          if (id.isEmpty) continue;
          await db.into(db.calendarLinks).insertOnConflictUpdate(
                CalendarLinksCompanion.insert(
                  id: id,
                  entityType: _asString(raw['entityType']),
                  entityId: _asString(raw['entityId']),
                  habitId: _asString(raw['habitId']),
                  localDate: _asString(raw['localDate']),
                  googleEventId: Value(raw['googleEventId']?.toString()),
                  calendarId: Value(raw['calendarId']?.toString()),
                  syncStatus:
                      _asString(raw['syncStatus'], fallback: 'pending_create'),
                  payloadJson: _asString(raw['payloadJson'], fallback: '{}'),
                  lastSyncedAt: Value(_asNullableInt(raw['lastSyncedAt'])),
                  lastError: Value(raw['lastError']?.toString()),
                  updatedAt: _asInt(raw['updatedAt']),
                  retryCount: db.schemaVersion >= 3
                      ? Value(_asInt(raw['retryCount']))
                      : const Value.absent(),
                ),
              );
          insertedLinks++;
        }
      }

      bool shouldSkipSetting(String key) {
        if (!stripPersonalSyncSettings) return false;
        if (key.startsWith('zen_cloud_') ||
            key.startsWith('zen_account_') ||
            key.startsWith('shared_chat:')) {
          return true;
        }
        if (key == 'google_account_email' ||
            key == 'habit_ledger_calendar_id' ||
            key == 'habit_ledger_calendar_name') {
          return true;
        }
        return false;
      }

      Future<void> writeSetting(String key, String value) async {
        if (shouldSkipSetting(key)) return;
        await db.setSetting(key, value);
        if (key.startsWith('bottleneck:')) {
          if (bottleneckKeys.add(key)) {
            milestoneCount += _countMilestonesFromJsonString(value);
          }
        }
      }

      if (settingsObj is Map<String, dynamic>) {
        for (final entry in settingsObj.entries) {
          if (entry.value == null) continue;
          await writeSetting(entry.key, entry.value.toString());
        }
      } else if (settingsObj is List<dynamic>) {
        for (final item in settingsObj) {
          if (item is Map<String, dynamic> && item['key'] != null) {
            await writeSetting(
              item['key'].toString(),
              _asString(item['value']),
            );
          }
        }
      }

      // Support Web / Cloud sync backup shape as well.
      for (final raw in topBottlenecks) {
        if (raw is! Map<String, dynamic>) continue;
        final item = BottleneckItem.tryParse(jsonEncode(raw));
        if (item == null || !validHabitIds.contains(item.habitId)) continue;
        final key = 'bottleneck:${item.habitId}:${item.id}';
        await db.setSetting(key, item.toJsonString());
        if (bottleneckKeys.add(key)) {
          milestoneCount += item.milestones.length;
        }
      }

      if (topSessionBns is Map<String, dynamic>) {
        for (final entry in topSessionBns.entries) {
          if (entry.value != null && entry.value.toString().isNotEmpty) {
            await db.setSetting(
              'session_bottleneck:${entry.key}',
              entry.value.toString(),
            );
          }
        }
      }

      if (topSessionBnNotes is Map<String, dynamic>) {
        for (final entry in topSessionBnNotes.entries) {
          if (entry.value != null && entry.value.toString().trim().isNotEmpty) {
            await db.setSetting(
              'session_bn_note:${entry.key}',
              entry.value.toString().trim(),
            );
          }
        }
      }

      if (topLastBns is Map<String, dynamic>) {
        for (final entry in topLastBns.entries) {
          if (entry.value != null && entry.value.toString().isNotEmpty) {
            await db.setSetting(
              'last_bottleneck:${entry.key}',
              entry.value.toString(),
            );
          }
        }
      }

      final obsessionId = migrated['obsessionHabitId']?.toString().trim() ?? '';
      if (obsessionId.isNotEmpty && validHabitIds.contains(obsessionId)) {
        await db.setObsessionHabitId(obsessionId);
      }

      final dailyTargetRaw = migrated['dailyZenTargetMinutes'];
      if (dailyTargetRaw != null) {
        final parsed = _asNullableInt(dailyTargetRaw);
        if (parsed != null) {
          await db.setDailyZenTargetMinutes(parsed);
        }
      }

      if (replaceExisting) {
        for (final entry in preservedAccountValues.entries) {
          await db.setSetting(entry.key, entry.value);
        }
        final activeUserId = preservedAccountValues['zen_account_user_id'];
        if (activeUserId != null && activeUserId.isNotEmpty) {
          await db.setSetting('zen_account_owner_user_id', activeUserId);
        }
        await db.setSetting('seed_completed_v1', 'true');
      }
    });

    insertedDates.sort();
    return ImportSummary(
      habitCount: insertedHabits,
      sessionCount: insertedSessions,
      blockCount: insertedBlocks,
      bottleneckCount: bottleneckKeys.length,
      milestoneCount: milestoneCount,
      repLogCount: insertedRepLogs,
      calendarLinkCount: insertedLinks,
      earliestDataDate: insertedDates.isEmpty ? null : insertedDates.first,
      latestDataDate: insertedDates.isEmpty ? null : insertedDates.last,
      byteLength: utf8.encode(decodedPair.json).length,
      isCompactFormat: decodedPair.isCompact,
    );
  }
}
