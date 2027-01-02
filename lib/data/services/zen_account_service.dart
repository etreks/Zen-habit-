import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/models/shared_chat.dart';
import 'package:http/http.dart' as http;

class ZenAccountSession {
  final String userId;
  final String email;
  final String token;

  const ZenAccountSession({
    required this.userId,
    required this.email,
    required this.token,
  });
}

class ZenAuthResult {
  final bool ok;
  final ZenAccountSession? session;
  final String? error;
  final bool otpSent;

  const ZenAuthResult({
    required this.ok,
    this.session,
    this.error,
    this.otpSent = false,
  });
}

class ZenSyncResult {
  final bool synced;
  final int mergedChats;
  final int mergedSessions;
  final String? error;

  const ZenSyncResult({
    required this.synced,
    this.mergedChats = 0,
    this.mergedSessions = 0,
    this.error,
  });
}

class ZenFeedbackResult {
  final bool sent;
  final String? error;

  const ZenFeedbackResult({required this.sent, this.error});
}

/// Handles zero-OAuth user accounts (Email + Password & 6-digit Email OTP),
/// encrypted-in-transit two-way sync with the Zen Web + iOS PWA, and direct
/// feedback delivery to the developer's inbox.
class ZenAccountService {
  static const String defaultApiBaseUrl = String.fromEnvironment(
    'ZEN_API_URL',
    defaultValue: 'https://zen-focus-app.netlify.app',
  );

  static const String keyToken = 'zen_account_token';
  static const String keyEmail = 'zen_account_email';
  static const String keyUserId = 'zen_account_user_id';
  static const String keyOwnerUserId = 'zen_account_owner_user_id';
  static const String keyLastSyncIso = 'zen_account_last_sync_iso';
  static const String keyDeletedChatIds = 'zen_account_deleted_chat_ids';
  static const String keyDeletedBottleneckIds =
      'zen_account_deleted_bottleneck_ids';
  static const String keyDeletedSessionIds = 'zen_account_deleted_session_ids';
  static const Set<String> _starterHabitIds = {
    'deep_work',
    'workout',
    'build',
    'reading',
  };

  final AppDatabase db;
  final String baseUrl;
  final http.Client _client;
  Future<ZenSyncResult>? _inFlightSync;
  bool _syncQueued = false;

  ZenAccountService({
    required this.db,
    String? baseUrl,
    http.Client? client,
  })  : baseUrl = (baseUrl ?? defaultApiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  Future<ZenAccountSession?> getSession() async {
    final token = (await db.getSetting(keyToken))?.trim() ?? '';
    final email = (await db.getSetting(keyEmail))?.trim() ?? '';
    final userId = (await db.getSetting(keyUserId))?.trim() ?? '';
    if (token.isEmpty || email.isEmpty) return null;
    return ZenAccountSession(userId: userId, email: email, token: token);
  }

  Future<String?> getLastSyncedIso() => db.getSetting(keyLastSyncIso);

  Future<void> _saveSession(ZenAccountSession session) async {
    await db.setSetting(keyToken, session.token);
    await db.setSetting(keyEmail, session.email);
    await db.setSetting(keyUserId, session.userId);
  }

  Future<void> signOut() async {
    await db.deleteSetting(keyToken);
    await db.deleteSetting(keyEmail);
    await db.deleteSetting(keyUserId);
    await db.deleteSetting(keyLastSyncIso);
  }

  /// Tracks locally deleted chat IDs so two-way sync propagates deletions cleanly.
  Future<void> recordDeletedChatId(String habitId) async {
    final raw = await db.getSetting(keyDeletedChatIds);
    final set = <String>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        for (final item in (jsonDecode(raw) as List<dynamic>)) {
          set.add(item.toString());
        }
      } catch (_) {}
    }
    set.add(habitId);
    await db.setSetting(keyDeletedChatIds, jsonEncode(set.toList()));
  }

  Future<List<String>> _getDeletedChatIds() async {
    return _readStringSetSetting(keyDeletedChatIds);
  }

  Future<void> recordDeletedBottleneckId(String bottleneckId) async {
    await _addStringSetSetting(keyDeletedBottleneckIds, bottleneckId);
  }

  Future<void> recordDeletedSessionId(String sessionId) async {
    await _addStringSetSetting(keyDeletedSessionIds, sessionId);
  }

  Future<void> _addStringSetSetting(String key, String value) async {
    if (value.trim().isEmpty) return;
    final set = (await _readStringSetSetting(key)).toSet();
    set.add(value.trim());
    await db.setSetting(key, jsonEncode(set.toList()));
  }

  Future<List<String>> _readStringSetSetting(String key) async {
    final raw = await db.getSetting(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>).map((e) => e.toString()).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Unified Instagram/Notion-style auth: signs into an existing account or
  /// creates a new one automatically if the email is new.
  Future<ZenAuthResult> continueWithEmail({
    required String email,
    required String password,
    String? name,
  }) async {
    final cleanName = name?.trim() ?? '';
    return _postAuth(
      '/api/auth/continue',
      {
        'email': email.trim().toLowerCase(),
        'password': password,
        if (cleanName.isNotEmpty) 'name': cleanName,
      },
    );
  }

  Future<ZenAuthResult> signUp({
    required String email,
    required String password,
    String? name,
  }) async {
    final cleanName = name?.trim() ?? '';
    return _postAuth(
      '/api/auth/signup',
      {
        'email': email.trim().toLowerCase(),
        'password': password,
        if (cleanName.isNotEmpty) 'name': cleanName,
      },
    );
  }

  Future<ZenAuthResult> signIn({
    required String email,
    required String password,
  }) async {
    return _postAuth(
      '/api/auth/login',
      {'email': email.trim().toLowerCase(), 'password': password},
    );
  }

  Future<ZenAuthResult> requestEmailOtp(String email) async {
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/auth/otp/request'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email.trim().toLowerCase()}),
          )
          .timeout(const Duration(seconds: 12));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return const ZenAuthResult(ok: true, otpSent: true);
      }
      return ZenAuthResult(
        ok: false,
        error: body?['error']?.toString() ?? 'Could not send email code.',
      );
    } catch (_) {
      return const ZenAuthResult(
        ok: false,
        error: 'No internet connection. Try again in a moment.',
      );
    }
  }

  Future<ZenAuthResult> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    return _postAuth('/api/auth/otp/verify', {
      'email': email.trim().toLowerCase(),
      'code': code.trim(),
    });
  }

  Future<ZenAuthResult> _postAuth(
    String path,
    Map<String, dynamic> payload,
  ) async {
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
        final token = body['token']?.toString() ?? '';
        final user = body['user'] as Map<String, dynamic>?;
        final email = user?['email']?.toString() ?? '';
        final userId = user?['id']?.toString() ?? '';
        final userName =
            (user?['name']?.toString() ?? payload['name']?.toString() ?? '')
                .trim();
        if (token.isEmpty || email.isEmpty) {
          return const ZenAuthResult(
            ok: false,
            error: 'Unexpected response from server.',
          );
        }
        final session = ZenAccountSession(
          userId: userId,
          email: email,
          token: token,
        );
        await _saveSession(session);
        if (userName.isNotEmpty) {
          final existingLabel =
              (await db.getSetting('settings_header_label'))?.trim() ?? '';
          if (existingLabel.isEmpty) {
            await db.setSetting('settings_header_label', userName);
          }
        }
        unawaited(syncNow());
        return ZenAuthResult(ok: true, session: session);
      }
      return ZenAuthResult(
        ok: false,
        error: body?['error']?.toString() ?? 'Authentication failed.',
      );
    } catch (_) {
      return const ZenAuthResult(
        ok: false,
        error: 'Could not reach Zen servers. Check your connection.',
      );
    }
  }

  /// Sends direct feedback to Zen's backend, which saves it and routes it to
  /// the developer's email inbox.
  Future<ZenFeedbackResult> submitFeedback({
    required String category,
    required String message,
    String? emailOverride,
    String appVersion = '1.1.0',
  }) async {
    try {
      final session = await getSession();
      final email = (emailOverride?.trim().isNotEmpty == true)
          ? emailOverride!.trim()
          : (session?.email ?? '');
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/feedback'),
            headers: {
              'Content-Type': 'application/json',
              if (session != null) 'Authorization': 'Bearer ${session.token}',
            },
            body: jsonEncode({
              'email': email,
              'category': category,
              'message': message.trim(),
              'appVersion': appVersion,
              'platform': 'android',
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return const ZenFeedbackResult(sent: true);
      }
      final body = _tryDecodeMap(res.body);
      return ZenFeedbackResult(
        sent: false,
        error: body?['error']?.toString() ?? 'Could not send feedback.',
      );
    } catch (_) {
      return const ZenFeedbackResult(
        sent: false,
        error: 'Offline — please try again when connected.',
      );
    }
  }

  /// Two-way lossless sync with the Zen backend (Android <-> Web <-> iOS PWA),
  /// queuing an immediate follow-up pass if new local edits arrive mid-sync.
  Future<ZenSyncResult> syncNow() {
    final existing = _inFlightSync;
    if (existing != null) {
      _syncQueued = true;
      return existing;
    }
    final fut = _runSyncLoop();
    _inFlightSync = fut;
    fut.whenComplete(() {
      if (identical(_inFlightSync, fut)) {
        _inFlightSync = null;
      }
    });
    return fut;
  }

  Future<ZenSyncResult> _runSyncLoop() async {
    ZenSyncResult last = await _doSyncNow();
    while (_syncQueued) {
      _syncQueued = false;
      last = await _doSyncNow();
    }
    return last;
  }

  Future<bool> _isLocalUntouchedStarterState() async {
    final deletedIds = await _getDeletedChatIds();
    if (deletedIds.isNotEmpty) return false;
    final habits = await db.getTopLevelHabits();
    if (habits.isEmpty) return true;
    for (final h in habits) {
      if (!_starterHabitIds.contains(h.id)) return false;
      final sessions = await db.getSessionsForHabit(h.id);
      if (sessions.isNotEmpty) return false;
      final bns = await db.getBottlenecksForHabit(h.id);
      if (bns.isNotEmpty) return false;
    }
    return true;
  }

  Future<ZenSyncResult> _doSyncNow() async {
    final session = await getSession();
    if (session == null) {
      return const ZenSyncResult(synced: false, error: 'Not signed in.');
    }

    try {
      final ownerUserId = (await db.getSetting(keyOwnerUserId))?.trim() ?? '';
      final switchedAccount = ownerUserId.isNotEmpty &&
          session.userId.isNotEmpty &&
          ownerUserId != session.userId;
      if (switchedAccount) {
        await db.deleteSetting(keyDeletedChatIds);
        await db.deleteSetting(keyDeletedBottleneckIds);
        await db.deleteSetting(keyDeletedSessionIds);
      }

      final isUntouchedStarter = await _isLocalUntouchedStarterState();
      final shouldPullFirst = isUntouchedStarter || switchedAccount;

      if (shouldPullFirst) {
        final pullRes = await _client
            .get(
              Uri.parse('$baseUrl/api/sync'),
              headers: {'Authorization': 'Bearer ${session.token}'},
            )
            .timeout(const Duration(seconds: 15));
        if (pullRes.statusCode == 401) {
          return const ZenSyncResult(
            synced: false,
            error: 'Session expired. Please sign in again.',
          );
        }
        if (pullRes.statusCode >= 200 && pullRes.statusCode < 300) {
          final pullBody = _tryDecodeMap(pullRes.body);
          final remote = pullBody?['data'] as Map<String, dynamic>?;
          final remoteSpaces = pullBody?['sharedSpaces'] as List<dynamic>?;
          final remoteHabits = remote?['habits'] as List<dynamic>? ?? const [];
          final remoteSessions =
              remote?['sessions'] as List<dynamic>? ?? const [];
          if (remote != null &&
              (switchedAccount ||
                  remoteHabits.isNotEmpty ||
                  remoteSessions.isNotEmpty)) {
            final counts = await _applyMergedPayload(
              remote,
              replaceLocal: true,
            );
            if (remoteSpaces != null) {
              await _reconcileSharedSpaces(remoteSpaces);
            }
            if (session.userId.isNotEmpty) {
              await db.setSetting(keyOwnerUserId, session.userId);
            }
            await db.setSetting(
              keyLastSyncIso,
              DateTime.now().toUtc().toIso8601String(),
            );
            return ZenSyncResult(
              synced: true,
              mergedChats: counts.chats,
              mergedSessions: counts.sessions,
            );
          } else if (switchedAccount) {
            // Brand-new account with empty cloud data: reset local DB instead of
            // leaking the previous account's private chats into the new account.
            await _applyMergedPayload(const {}, replaceLocal: true);
            await db.deleteSetting('seed_completed_v1');
            await db.seedDefaultHabitsIfNeeded();
            if (remoteSpaces != null) {
              await _reconcileSharedSpaces(remoteSpaces);
            }
          }
        }
      }

      final localPayload = await _buildLocalSyncPayload();
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/sync'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.token}',
            },
            body: jsonEncode(localPayload),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 401) {
        return const ZenSyncResult(
          synced: false,
          error: 'Session expired. Please sign in again.',
        );
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return ZenSyncResult(
          synced: false,
          error: 'Sync failed (${res.statusCode}).',
        );
      }

      final body = _tryDecodeMap(res.body);
      final merged = body?['data'] as Map<String, dynamic>?;
      final remoteSpaces = body?['sharedSpaces'] as List<dynamic>?;
      int mergedChats = 0;
      int mergedSessions = 0;
      if (merged != null) {
        final counts = await _applyMergedPayload(merged);
        mergedChats = counts.chats;
        mergedSessions = counts.sessions;
      }
      if (remoteSpaces != null) {
        await _reconcileSharedSpaces(remoteSpaces);
      }

      if (session.userId.isNotEmpty) {
        await db.setSetting(keyOwnerUserId, session.userId);
      }
      await db.setSetting(keyLastSyncIso, DateTime.now().toUtc().toIso8601String());
      return ZenSyncResult(
        synced: true,
        mergedChats: mergedChats,
        mergedSessions: mergedSessions,
      );
    } catch (e) {
      return ZenSyncResult(synced: false, error: 'Offline ($e)');
    }
  }

  Future<Map<String, dynamic>> _buildLocalSyncPayload() async {
    final habits = await db.getTopLevelHabits();
    final sharedLinks = await db.getAllSharedChatLinks();
    final deletedIds = await _getDeletedChatIds();
    final deletedBnIds = await _readStringSetSetting(keyDeletedBottleneckIds);
    final deletedSessionIds = await _readStringSetSetting(keyDeletedSessionIds);

    final habitsJson = <Map<String, dynamic>>[];
    final sessionsJson = <Map<String, dynamic>>[];
    final blocksJson = <Map<String, dynamic>>[];
    final bottlenecksJson = <Map<String, dynamic>>[];
    final sessionBottlenecks = <String, String>{};
    final sessionBottleneckNotes = <String, String>{};
    final lastBottlenecks = <String, String>{};
    final pinnedBottlenecks = <String, String>{};

    for (final h in habits) {
      habitsJson.add({
        'id': h.id,
        'name': h.name,
        'type': h.type,
        'purpose': h.purpose,
        'goal': h.goal,
        'goalUnit': h.goalUnit,
        'defaultSessionTitle': h.defaultSessionTitle,
        'calendarColorId': h.calendarColorId,
        'presetsJson': h.presetsJson,
        'sortOrder': h.sortOrder,
        'createdAt': h.createdAt,
        'isArchived': h.isArchived,
      });

      final sessions = await db.getSessionsForHabit(h.id);
      for (final s in sessions) {
        sessionsJson.add({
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
          'localDate': s.localDate,
        });
        final bnId = await db.getSessionBottleneckId(s.id);
        if (bnId != null && bnId.isNotEmpty) {
          sessionBottlenecks[s.id] = bnId;
        }
        final rawNote = await db.getSetting('session_bn_note:${s.id}');
        if (rawNote != null) {
          sessionBottleneckNotes[s.id] = rawNote.trim();
        }
      }

      final blocks = await (db.select(db.sessionBlocks)
            ..where((b) => b.habitId.equals(h.id)))
          .get();
      for (final b in blocks) {
        blocksJson.add({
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
        });
      }

      final sharedLink = sharedLinks[h.id];
      final bns = await db.getBottlenecksForHabit(h.id);
      if (sharedLink == null || sharedLink.isAdmin) {
        for (final bn in bns) {
          final prepared = await _ensureBottleneckMediaUploaded(bn);
          bottlenecksJson.add(prepared.toJson());
        }
      }

      final lastBn = await db.getLastSelectedBottleneckId(h.id);
      lastBottlenecks[h.id] = lastBn ?? '';

      final pinnedBn = await db.getPinnedBottleneckId(h.id);
      pinnedBottlenecks[h.id] = pinnedBn ?? '';
    }

    final obsessionHabitId = await db.getObsessionHabitId();
    final dailyZenTargetMinutes = await db.getDailyZenTargetMinutes();

    return {
      'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
      'deletedHabitIds': deletedIds,
      'deletedBottleneckIds': deletedBnIds,
      'deletedSessionIds': deletedSessionIds,
      'habits': habitsJson,
      'sessions': sessionsJson,
      'sessionBlocks': blocksJson,
      'bottlenecks': bottlenecksJson,
      'sessionBottlenecks': sessionBottlenecks,
      'sessionBottleneckNotes': sessionBottleneckNotes,
      'lastBottlenecks': lastBottlenecks,
      'pinnedBottlenecks': pinnedBottlenecks,
      'obsessionHabitId': obsessionHabitId ?? '',
      'dailyZenTargetMinutes': dailyZenTargetMinutes,
    };
  }

  Future<({int chats, int sessions})> _applyMergedPayload(
    Map<String, dynamic> data, {
    bool replaceLocal = false,
  }) async {
    final habitsList = data['habits'] as List<dynamic>? ?? const [];
    final sessionsList = data['sessions'] as List<dynamic>? ?? const [];
    final blocksList = data['sessionBlocks'] as List<dynamic>? ?? const [];
    final bottlenecksList = data['bottlenecks'] as List<dynamic>? ?? const [];
    final sessionBns = data['sessionBottlenecks'] as Map<String, dynamic>? ?? const {};
    final sessionBnNotes =
        data['sessionBottleneckNotes'] as Map<String, dynamic>? ?? const {};
    final lastBns = data['lastBottlenecks'] as Map<String, dynamic>? ?? const {};
    final pinnedBns =
        data['pinnedBottlenecks'] as Map<String, dynamic>? ?? const {};
    final deletedIds = (data['deletedHabitIds'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    final deletedBnIds =
        (data['deletedBottleneckIds'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toSet();
    final deletedSessionIds =
        (data['deletedSessionIds'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toSet();

    int chatsApplied = 0;
    int sessionsApplied = 0;

    await db.transaction(() async {
      if (replaceLocal) {
        await db.delete(db.repLogs).go();
        await db.delete(db.sessionBlocks).go();
        await db.delete(db.sessions).go();
        await db.delete(db.habits).go();
        await (db.delete(db.settings)
              ..where(
                (s) =>
                    s.key.like('bottleneck:%') |
                    s.key.like('session_bottleneck:%') |
                    s.key.like('session_bn_note:%') |
                    s.key.like('last_bottleneck:%') |
                    s.key.like('pinned_bn:%') |
                    s.key.equals('obsession_habit_id'),
              ))
            .go();
      }
      // Delete dependent child rows BEFORE deleting habits to satisfy SQLite FK constraints.
      for (final delId in deletedIds) {
        final delSessions = await db.getSessionsForHabit(delId);
        for (final s in delSessions) {
          await (db.delete(db.settings)
                ..where(
                  (st) =>
                      st.key.equals('session_bottleneck:${s.id}') |
                      st.key.equals('session_bn_note:${s.id}'),
                ))
              .go();
        }
        await (db.delete(db.settings)
              ..where(
                (st) =>
                    st.key.like('bottleneck:$delId:%') |
                    st.key.equals('last_bottleneck:$delId') |
                    st.key.equals('pinned_bn:$delId'),
              ))
            .go();
        await (db.delete(db.repLogs)..where((r) => r.habitId.equals(delId)))
            .go();
        await (db.delete(db.sessionBlocks)
              ..where((b) => b.habitId.equals(delId)))
            .go();
        await (db.delete(db.sessions)..where((s) => s.habitId.equals(delId)))
            .go();
        await (db.delete(db.habits)
              ..where((h) => h.id.equals(delId) | h.parentId.equals(delId)))
            .go();
      }

      for (final delSid in deletedSessionIds) {
        await (db.delete(db.sessionBlocks)
              ..where((b) => b.sessionId.equals(delSid)))
            .go();
        await (db.delete(db.sessions)..where((s) => s.id.equals(delSid))).go();
        await db.deleteSetting('session_bottleneck:$delSid');
        await db.deleteSetting('session_bn_note:$delSid');
        await db.deleteSetting('session_bn_note_at:$delSid');
      }

      for (final delBnId in deletedBnIds) {
        await (db.delete(db.settings)
              ..where((st) => st.key.like('bottleneck:%:$delBnId')))
            .go();
      }

      final validHabitIds = <String>{};
      if (!replaceLocal) {
        for (final h in await db.getAllHabits()) {
          validHabitIds.add(h.id);
        }
      }

      for (final raw in habitsList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = raw['id']?.toString() ?? '';
        if (id.isEmpty || deletedIds.contains(id)) continue;
        final createdAtRaw = (raw['createdAt'] as num?)?.toInt() ?? 0;
        await db.into(db.habits).insertOnConflictUpdate(
              HabitsCompanion.insert(
                id: id,
                parentId: const Value(null),
                name: raw['name']?.toString() ?? 'Focus',
                type: raw['type']?.toString() ?? 'timed',
                purpose: raw['purpose']?.toString() ?? '',
                goal: (raw['goal'] as num?)?.toInt() ?? 45,
                goalUnit: Value(raw['goalUnit']?.toString() ?? 'min'),
                defaultSessionTitle: Value(
                  raw['defaultSessionTitle']?.toString() ??
                      raw['name']?.toString() ??
                      'Focus',
                ),
                calendarColorId: Value(raw['calendarColorId']?.toString() ?? '9'),
                presetsJson: Value(
                  raw['presetsJson']?.toString() ?? '[10,20,30,40,-1]',
                ),
                isGroup: const Value(false),
                sortOrder: Value((raw['sortOrder'] as num?)?.toInt() ?? 1),
                createdAt: createdAtRaw > 0
                    ? createdAtRaw
                    : DateTime.now().millisecondsSinceEpoch,
                isArchived: Value(raw['isArchived'] == true),
              ),
            );
        validHabitIds.add(id);
        chatsApplied++;
      }

      final validSessionIds = <String>{};
      if (!replaceLocal) {
        for (final s in await db.select(db.sessions).get()) {
          validSessionIds.add(s.id);
        }
      }

      for (final raw in sessionsList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = raw['id']?.toString() ?? '';
        final habitId = raw['habitId']?.toString() ?? '';
        if (id.isEmpty ||
            habitId.isEmpty ||
            deletedIds.contains(habitId) ||
            deletedSessionIds.contains(id) ||
            !validHabitIds.contains(habitId)) {
          continue;
        }
        await db.into(db.sessions).insertOnConflictUpdate(
              SessionsCompanion.insert(
                id: id,
                habitId: habitId,
                title: raw['title']?.toString() ?? 'Session',
                startedAt: (raw['startedAt'] as num?)?.toInt() ?? 0,
                endedAt: Value((raw['endedAt'] as num?)?.toInt()),
                activeBlockEndAt: Value((raw['activeBlockEndAt'] as num?)?.toInt()),
                isStopwatch: Value(raw['isStopwatch'] == true),
                status: raw['status']?.toString() ?? 'completed',
                totalMinutes: Value((raw['totalMinutes'] as num?)?.toInt() ?? 0),
                blockCount: Value((raw['blockCount'] as num?)?.toInt() ?? 1),
                calendarEventId: const Value.absent(),
                localDate: raw['localDate']?.toString() ?? '',
              ),
            );
        validSessionIds.add(id);
        sessionsApplied++;
      }

      for (final raw in blocksList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = raw['id']?.toString() ?? '';
        final sessionId = raw['sessionId']?.toString() ?? '';
        final habitId = raw['habitId']?.toString() ?? '';
        if (id.isEmpty ||
            sessionId.isEmpty ||
            deletedIds.contains(habitId) ||
            deletedSessionIds.contains(sessionId) ||
            !validHabitIds.contains(habitId) ||
            !validSessionIds.contains(sessionId)) {
          continue;
        }
        await db.into(db.sessionBlocks).insertOnConflictUpdate(
              SessionBlocksCompanion.insert(
                id: id,
                sessionId: sessionId,
                habitId: habitId,
                blockIndex: (raw['blockIndex'] as num?)?.toInt() ?? 1,
                durationMinutes: (raw['durationMinutes'] as num?)?.toInt() ?? 10,
                isStopwatch: Value(raw['isStopwatch'] == true),
                startedAt: (raw['startedAt'] as num?)?.toInt() ?? 0,
                targetEndAt: (raw['targetEndAt'] as num?)?.toInt() ?? 0,
                completedAt: Value((raw['completedAt'] as num?)?.toInt()),
                localDate: raw['localDate']?.toString() ?? '',
              ),
            );
      }

      for (final raw in bottlenecksList) {
        if (raw is! Map<String, dynamic>) continue;
        final item = BottleneckItem.tryParse(jsonEncode(raw));
        if (item == null ||
            deletedIds.contains(item.habitId) ||
            deletedBnIds.contains(item.id) ||
            !validHabitIds.contains(item.habitId)) {
          continue;
        }
        final existing = await db.getBottleneckById(item.habitId, item.id);
        if (existing == null || item.updatedAtMs >= existing.updatedAtMs) {
          await db.setSetting(
            'bottleneck:${item.habitId}:${item.id}',
            item.toJsonString(),
          );
        }
      }

      for (final entry in sessionBns.entries) {
        if (deletedSessionIds.contains(entry.key)) continue;
        if (entry.value != null && entry.value.toString().isNotEmpty) {
          await db.setSetting(
            'session_bottleneck:${entry.key}',
            entry.value.toString(),
          );
        }
      }

      for (final entry in sessionBnNotes.entries) {
        if (deletedSessionIds.contains(entry.key)) continue;
        if (entry.value != null) {
          await db.setSetting(
            'session_bn_note:${entry.key}',
            entry.value.toString().trim(),
          );
        }
      }

      for (final entry in lastBns.entries) {
        if (deletedIds.contains(entry.key)) continue;
        final val = entry.value?.toString().trim() ?? '';
        if (val.isEmpty || deletedBnIds.contains(val)) {
          await db.deleteSetting('last_bottleneck:${entry.key}');
        } else {
          await db.setSetting('last_bottleneck:${entry.key}', val);
        }
      }

      for (final entry in pinnedBns.entries) {
        if (deletedIds.contains(entry.key)) continue;
        final val = entry.value?.toString().trim() ?? '';
        if (val.isEmpty || deletedBnIds.contains(val)) {
          await db.deleteSetting('pinned_bn:${entry.key}');
        } else {
          await db.setSetting('pinned_bn:${entry.key}', val);
        }
      }

      if (data.containsKey('obsessionHabitId')) {
        final obsessionId = data['obsessionHabitId']?.toString().trim() ?? '';
        if (obsessionId.isNotEmpty &&
            !deletedIds.contains(obsessionId) &&
            validHabitIds.contains(obsessionId)) {
          await db.setObsessionHabitId(obsessionId);
        } else {
          await db.setObsessionHabitId(null);
        }
      }

      final dailyTargetRaw = data['dailyZenTargetMinutes'];
      if (dailyTargetRaw is num) {
        await db.setDailyZenTargetMinutes(dailyTargetRaw.toInt());
      } else if (dailyTargetRaw is String) {
        final parsed = int.tryParse(dailyTargetRaw.trim());
        if (parsed != null) {
          await db.setDailyZenTargetMinutes(parsed);
        }
      }

      if (habitsList.isNotEmpty) {
        await db.setSetting('seed_completed_v1', 'true');
      }
    });

    return (chats: chatsApplied, sessions: sessionsApplied);
  }

  // -------------------------------------------------------------------------
  // Shared Invitation-Based Chats (v5.0.0 — One-Time Selective Links)
  // -------------------------------------------------------------------------

  static String extractInviteToken(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return '';
    try {
      final uri = Uri.parse(trimmed);
      final q = uri.queryParameters['invite']?.trim();
      if (q != null && q.isNotEmpty) return q;
      if (uri.scheme == 'zen' && uri.host == 'invite' && uri.pathSegments.isNotEmpty) {
        return uri.pathSegments.first.trim();
      }
      if (uri.pathSegments.length >= 2 && uri.pathSegments.first == 'invite') {
        return uri.pathSegments[1].trim();
      }
    } catch (_) {}
    final match = RegExp(r'z5_[A-Za-z0-9_-]+').firstMatch(trimmed);
    if (match != null) return match.group(0)!;
    return trimmed;
  }

  static final Map<String, String> _uploadedMediaCache = <String, String>{};

  static String _mimeForMediaPath(String filePath) {
    final lower = filePath.toLowerCase();
    if (lower.endsWith('.m4a') || lower.endsWith('.mp4')) return 'audio/mp4';
    if (lower.endsWith('.aac')) return 'audio/aac';
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.webm')) return 'audio/webm';
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  /// Uploads any local photo OR voice audio file to Zen cloud media so it
  /// loads and plays immediately on Web, iOS, and every collaborator's phone.
  Future<String?> uploadMediaFile(String localFilePath) async {
    final trimmed = localFilePath.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final cached = _uploadedMediaCache[trimmed];
    if (cached != null) return cached;
    final session = await getSession();
    if (session == null) return null;
    try {
      final file = File(trimmed);
      if (!file.existsSync()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 6000000) return null;
      final contentType = _mimeForMediaPath(trimmed);
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/media/upload'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.token}',
            },
            body: jsonEncode({
              'dataBase64': base64Encode(bytes),
              'contentType': contentType,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final map = _tryDecodeMap(res.body);
        final url = map?['url']?.toString().trim();
        if (url != null && url.isNotEmpty) {
          _uploadedMediaCache[trimmed] = url;
          return url;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> uploadMediaPhoto(String localFilePath) =>
      uploadMediaFile(localFilePath);

  /// Uploads every local photo AND voice note (in `photoPaths`, inline
  /// `[photo:...]` / `[voice:...]` note lines, and `milestones[].audioPath`)
  /// so collaborators can see and play audio in real time across devices.
  Future<BottleneckItem> _ensureBottleneckMediaUploaded(
    BottleneckItem bn,
  ) async {
    bool photosChanged = false;
    bool notesChanged = false;
    bool milestonesChanged = false;

    // 1. Legacy/structured photoPaths
    final nextPaths = <String>[];
    for (final p in bn.photoPaths) {
      if (p.startsWith('http://') || p.startsWith('https://')) {
        nextPaths.add(p);
      } else {
        final uploaded = await uploadMediaFile(p);
        if (uploaded != null) {
          nextPaths.add(uploaded);
          photosChanged = true;
        } else {
          nextPaths.add(p);
        }
      }
    }

    // 2. Inline [photo:path] and [voice:dur:path] lines inside solutionNotes
    final rawLines = bn.solutionNotes.split('\n');
    final nextLines = <String>[];
    for (final line in rawLines) {
      final voice = BottleneckVoiceMarker.tryParseLine(line);
      if (voice != null &&
          !voice.path.startsWith('http://') &&
          !voice.path.startsWith('https://')) {
        final uploaded = await uploadMediaFile(voice.path);
        if (uploaded != null) {
          nextLines.add(BottleneckVoiceMarker.encode(voice.durationSec, uploaded));
          notesChanged = true;
          continue;
        }
      }
      final photo = BottleneckPhotoMarker.tryParseLine(line);
      if (photo != null &&
          !photo.path.startsWith('http://') &&
          !photo.path.startsWith('https://')) {
        final uploaded = await uploadMediaFile(photo.path);
        if (uploaded != null) {
          nextLines.add(BottleneckPhotoMarker.encode(uploaded));
          notesChanged = true;
          continue;
        }
      }
      nextLines.add(line);
    }

    // 3. Voice deadlines (milestones[].audioPath)
    final nextMilestones = <BottleneckMilestone>[];
    for (final m in bn.milestones) {
      final ap = m.audioPath?.trim() ?? '';
      if (ap.isNotEmpty &&
          !ap.startsWith('http://') &&
          !ap.startsWith('https://')) {
        final uploaded = await uploadMediaFile(ap);
        if (uploaded != null) {
          nextMilestones.add(
            m.copyWith(
              audioPath: uploaded,
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
          );
          milestonesChanged = true;
          continue;
        }
      }
      nextMilestones.add(m);
    }

    if (!photosChanged && !notesChanged && !milestonesChanged) return bn;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final updated = bn.copyWith(
      photoPaths: nextPaths,
      solutionNotes: notesChanged ? nextLines.join('\n') : bn.solutionNotes,
      milestones: nextMilestones,
      updatedAtMs: nowMs,
      photosUpdatedAtMs: photosChanged ? nowMs : bn.photosUpdatedAtMs,
      notesUpdatedAtMs: notesChanged ? nowMs : bn.notesUpdatedAtMs,
    );
    await db.saveBottleneckRaw(updated);
    return updated;
  }

  /// Fast single-space pull for real-time collab refresh (every few seconds
  /// while a shared chat or bottleneck page is open).
  Future<SharedChatSpace?> pullSharedSpaceNow(String habitId) async {
    final link = await db.getSharedChatLink(habitId);
    if (link == null) return null;
    final session = await getSession();
    if (session == null) return null;
    try {
      final res = await _client
          .get(
            Uri.parse('$baseUrl/api/shared/spaces/${link.spaceId}'),
            headers: {'Authorization': 'Bearer ${session.token}'},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = _tryDecodeMap(res.body);
        final rawSpace = body?['space'] as Map<String, dynamic>?;
        if (rawSpace != null) {
          final space = SharedChatSpace.fromJson(rawSpace);
          await _applySingleSharedSpace(space);
          return space;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<({bool ok, SharedInviteCreated? invite, String? error})>
      createSharedInvite({
    required Habit habit,
    required List<BottleneckItem> selectedBottlenecks,
    required List<BottleneckItem> allHabitBottlenecks,
  }) async {
    final session = await getSession();
    if (session == null) {
      return (
        ok: false,
        invite: null,
        error: 'Sign in to your Zen Account first to invite others.',
      );
    }
    if (selectedBottlenecks.isEmpty) {
      return (
        ok: false,
        invite: null,
        error: 'Select at least one bottleneck to share.',
      );
    }
    try {
      final preparedAll = <BottleneckItem>[];
      final selectedIds = selectedBottlenecks.map((b) => b.id).toSet();
      for (final bn in allHabitBottlenecks) {
        if (selectedIds.contains(bn.id)) {
          preparedAll.add(await _ensureBottleneckMediaUploaded(bn));
        } else {
          preparedAll.add(bn);
        }
      }

      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/shared/invite'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.token}',
            },
            body: jsonEncode({
              'habitId': habit.id,
              'chatName': habit.name,
              'chatPurpose': habit.purpose,
              'calendarColorId': habit.calendarColorId,
              'bottleneckIds': selectedBottlenecks.map((b) => b.id).toList(),
              'bottlenecks': preparedAll.map((b) => b.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
        final rawSpace = body['space'] as Map<String, dynamic>?;
        final space = rawSpace != null ? SharedChatSpace.fromJson(rawSpace) : null;
        if (space != null) {
          await db.saveSharedChatLink(habit.id, SharedChatLink.fromSpace(space));
        }
        return (
          ok: true,
          invite: SharedInviteCreated(
            spaceId: body['spaceId']?.toString() ?? '',
            token: body['token']?.toString() ?? '',
            inviteUrl: body['inviteUrl']?.toString() ?? '',
            bottleneckCount: (body['bottleneckCount'] as num?)?.toInt() ??
                selectedBottlenecks.length,
            space: space,
          ),
          error: null,
        );
      }
      return (
        ok: false,
        invite: null,
        error: body?['error']?.toString() ?? 'Could not create invitation link.',
      );
    } catch (_) {
      return (
        ok: false,
        invite: null,
        error: 'Offline — check your connection and try again.',
      );
    }
  }

  Future<SharedInvitePreview> previewSharedInvite(String tokenOrUrl) async {
    final token = extractInviteToken(tokenOrUrl);
    if (token.isEmpty) {
      return const SharedInvitePreview(
        ok: false,
        error: 'Paste a valid Zen invitation link.',
      );
    }
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl/api/shared/invite/$token'))
          .timeout(const Duration(seconds: 12));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
        return SharedInvitePreview(
          ok: true,
          used: body['used'] == true,
          token: body['token']?.toString() ?? token,
          spaceId: body['spaceId']?.toString() ?? '',
          chatName: body['chatName']?.toString() ?? 'Shared Chat',
          ownerEmail: body['ownerEmail']?.toString() ?? '',
          bottleneckCount: (body['bottleneckCount'] as num?)?.toInt() ?? 0,
        );
      }
      return SharedInvitePreview(
        ok: false,
        used: body?['used'] == true || res.statusCode == 410,
        chatName: body?['chatName']?.toString() ?? '',
        error: body?['error']?.toString() ?? 'Invitation link is invalid or used.',
      );
    } catch (_) {
      return const SharedInvitePreview(
        ok: false,
        error: 'Could not reach Zen servers. Check your connection.',
      );
    }
  }

  Future<({bool ok, String? localHabitId, String? chatName, String? error})>
      acceptSharedInvite(String tokenOrUrl) async {
    final session = await getSession();
    if (session == null) {
      return (
        ok: false,
        localHabitId: null,
        chatName: null,
        error: 'Sign in to join this shared chat.',
      );
    }
    final token = extractInviteToken(tokenOrUrl);
    if (token.isEmpty) {
      return (
        ok: false,
        localHabitId: null,
        chatName: null,
        error: 'Invalid invitation link.',
      );
    }
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/shared/invite/$token/accept'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.token}',
            },
          )
          .timeout(const Duration(seconds: 15));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
        final rawSpace = body['space'] as Map<String, dynamic>?;
        if (rawSpace == null) {
          return (
            ok: false,
            localHabitId: null,
            chatName: null,
            error: 'Unexpected response from server.',
          );
        }
        final space = SharedChatSpace.fromJson(rawSpace);
        final localHabitId = await _applySingleSharedSpace(space);
        unawaited(syncNow());
        return (
          ok: true,
          localHabitId: localHabitId,
          chatName: space.chatName,
          error: null,
        );
      }
      return (
        ok: false,
        localHabitId: null,
        chatName: null,
        error: body?['error']?.toString() ?? 'Could not join shared chat.',
      );
    } catch (_) {
      return (
        ok: false,
        localHabitId: null,
        chatName: null,
        error: 'Offline — check your connection and try again.',
      );
    }
  }

  Future<({bool ok, String? error})> pushSharedBottleneckEdit({
    required String habitId,
    required BottleneckItem bottleneck,
  }) async {
    final link = await db.getSharedChatLink(habitId);
    if (link == null) return (ok: true, error: null);
    final session = await getSession();
    if (session == null) return (ok: false, error: 'Not signed in.');

    try {
      final prepared = await _ensureBottleneckMediaUploaded(bottleneck);
      final res = await _client
          .post(
            Uri.parse(
              '$baseUrl/api/shared/spaces/${link.spaceId}/bottlenecks/${prepared.id}',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.token}',
            },
            body: jsonEncode(prepared.toJson()),
          )
          .timeout(const Duration(seconds: 15));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
        final rawBn = body['bottleneck'] as Map<String, dynamic>?;
        if (rawBn != null) {
          final merged =
              BottleneckItem.fromJson(rawBn).copyWith(habitId: habitId);
          await db.saveBottleneckRaw(merged);
        }
        final rawSpace = body['space'] as Map<String, dynamic>?;
        if (rawSpace != null) {
          await db.saveSharedChatLink(
            habitId,
            SharedChatLink.fromSpace(SharedChatSpace.fromJson(rawSpace)),
          );
        }
        return (ok: true, error: null);
      }
      return (
        ok: false,
        error: body?['error']?.toString() ?? 'Could not sync shared edit.',
      );
    } catch (_) {
      return (ok: false, error: 'Offline — saved locally.');
    }
  }

  Future<({bool ok, String? error})> deleteSharedBottleneck({
    required String habitId,
    required String bottleneckId,
  }) async {
    final link = await db.getSharedChatLink(habitId);
    if (link == null || !link.isAdmin) return (ok: true, error: null);
    final session = await getSession();
    if (session == null) return (ok: false, error: 'Not signed in.');
    try {
      final res = await _client
          .delete(
            Uri.parse(
              '$baseUrl/api/shared/spaces/${link.spaceId}/bottlenecks/$bottleneckId',
            ),
            headers: {'Authorization': 'Bearer ${session.token}'},
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = _tryDecodeMap(res.body);
        final rawSpace = body?['space'] as Map<String, dynamic>?;
        if (rawSpace != null) {
          await db.saveSharedChatLink(
            habitId,
            SharedChatLink.fromSpace(SharedChatSpace.fromJson(rawSpace)),
          );
        }
        return (ok: true, error: null);
      }
      return (ok: false, error: 'Could not delete from shared space.');
    } catch (_) {
      return (ok: false, error: 'Offline.');
    }
  }

  Future<({bool ok, SharedChatSpace? space, String? error})> updateMemberAccess({
    required String habitId,
    required String spaceId,
    required String memberUserId,
    List<String>? allowedBottleneckIds,
    bool remove = false,
  }) async {
    final session = await getSession();
    if (session == null) {
      return (ok: false, space: null, error: 'Not signed in.');
    }
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl/api/shared/spaces/$spaceId/members/$memberUserId'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.token}',
            },
            body: jsonEncode({
              if (remove) 'remove': true,
              if (allowedBottleneckIds != null)
                'allowedBottleneckIds': allowedBottleneckIds,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final body = _tryDecodeMap(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
        final rawSpace = body['space'] as Map<String, dynamic>?;
        final space = rawSpace != null ? SharedChatSpace.fromJson(rawSpace) : null;
        if (space != null) {
          await db.saveSharedChatLink(habitId, SharedChatLink.fromSpace(space));
        }
        return (ok: true, space: space, error: null);
      }
      return (
        ok: false,
        space: null,
        error: body?['error']?.toString() ?? 'Could not update member access.',
      );
    } catch (_) {
      return (ok: false, space: null, error: 'Offline — try again later.');
    }
  }

  Future<({bool ok, String? error})> leaveSharedChat({
    required String habitId,
    required String spaceId,
  }) async {
    final session = await getSession();
    if (session == null) return (ok: false, error: 'Not signed in.');
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/api/shared/spaces/$spaceId/leave'),
            headers: {'Authorization': 'Bearer ${session.token}'},
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {}
    final bns = await db.getBottlenecksForHabit(habitId);
    for (final bn in bns) {
      await db.deleteBottleneck(habitId: habitId, bottleneckId: bn.id);
    }
    await db.deleteSharedChatLink(habitId);
    await db.deleteCustomHabit(habitId);
    await recordDeletedChatId(habitId);
    unawaited(syncNow());
    return (ok: true, error: null);
  }

  Future<String> _applySingleSharedSpace(SharedChatSpace space) async {
    if (space.isAdmin) {
      final localHabitId = space.ownerHabitId;
      final existingHabit = await db.getHabitById(localHabitId);
      if (existingHabit != null) {
        await db.saveSharedChatLink(
          localHabitId,
          SharedChatLink.fromSpace(space),
        );
        for (final bn in space.bottlenecks) {
          final localBn = await db.getBottleneckById(localHabitId, bn.id);
          if (localBn == null || bn.updatedAtMs >= localBn.updatedAtMs) {
            await db.saveBottleneckRaw(bn.copyWith(habitId: localHabitId));
          }
        }
      }
      return localHabitId;
    }

    // Member space: map to dedicated local habit (personal tracker, goal, color)
    final existingLocalId = await db.findLocalHabitIdForSharedSpace(space.id);
    final localHabitId = existingLocalId ?? 'shared_${space.id}';
    final existingHabit = await db.getHabitById(localHabitId);

    if (existingHabit == null) {
      final topHabits = await db.getTopLevelHabits();
      final nextOrder = topHabits.isEmpty
          ? 1
          : topHabits
                  .map((h) => h.sortOrder)
                  .reduce((a, b) => a > b ? a : b) +
              1;
      await db.into(db.habits).insertOnConflictUpdate(
            HabitsCompanion.insert(
              id: localHabitId,
              parentId: const Value(null),
              name: space.chatName,
              type: 'timed',
              purpose: space.chatPurpose,
              goal: 60,
              goalUnit: const Value('min'),
              defaultSessionTitle: Value(space.chatName),
              calendarColorId: Value(space.calendarColorId),
              presetsJson: const Value('[10,20,30,40,-1]'),
              isGroup: const Value(false),
              sortOrder: Value(nextOrder),
              createdAt: DateTime.now().millisecondsSinceEpoch,
              isArchived: const Value(false),
            ),
          );
      await db.setSetting('seed_completed_v1', 'true');
    } else if (existingHabit.name != space.chatName) {
      await (db.update(db.habits)..where((t) => t.id.equals(localHabitId)))
          .write(
        HabitsCompanion(
          name: Value(space.chatName),
          defaultSessionTitle: Value(space.chatName),
        ),
      );
    }

    await db.saveSharedChatLink(localHabitId, SharedChatLink.fromSpace(space));

    // Synchronize ONLY assigned bottlenecks and remove any revoked ones locally.
    final allowedIds = space.bottlenecks.map((b) => b.id).toSet();
    final currentLocalBns = await db.getBottlenecksForHabit(localHabitId);
    for (final old in currentLocalBns) {
      if (!allowedIds.contains(old.id)) {
        await db.deleteBottleneck(habitId: localHabitId, bottleneckId: old.id);
      }
    }
    for (final bn in space.bottlenecks) {
      await db.saveBottleneckRaw(bn.copyWith(habitId: localHabitId));
    }
    return localHabitId;
  }

  Future<void> _reconcileSharedSpaces(List<dynamic> rawSpaces) async {
    final spaces = rawSpaces
        .whereType<Map<String, dynamic>>()
        .map(SharedChatSpace.fromJson)
        .where((s) => s.id.isNotEmpty)
        .toList();

    final activeSpaceIds = <String>{};
    for (final space in spaces) {
      activeSpaceIds.add(space.id);
      await _applySingleSharedSpace(space);
    }

    // Revoke any local member shared chats that are no longer accessible
    final localLinks = await db.getAllSharedChatLinks();
    for (final entry in localLinks.entries) {
      if (!activeSpaceIds.contains(entry.value.spaceId)) {
        if (entry.value.isMember) {
          final bns = await db.getBottlenecksForHabit(entry.key);
          for (final bn in bns) {
            await db.deleteBottleneck(habitId: entry.key, bottleneckId: bn.id);
          }
        }
        await db.deleteSharedChatLink(entry.key);
      }
    }
  }

  Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
