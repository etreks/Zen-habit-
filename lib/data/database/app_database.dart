import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/database/schema_versions.dart';
import 'package:habit_chats/data/database/tables.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/models/shared_chat.dart';
import 'package:uuid/uuid.dart';

part 'app_database.g.dart';

class MonthlyProgressionPoint {
  final int year;
  final int month;
  final String label;
  final int totalMinutesOrReps;
  final int elapsedDays;
  final double average;
  final double cumulativeAverage;

  const MonthlyProgressionPoint({
    required this.year,
    required this.month,
    required this.label,
    required this.totalMinutesOrReps,
    required this.elapsedDays,
    required this.average,
    required this.cumulativeAverage,
  });
}

class WeeklyProgressionPoint {
  final String weekStartKey;
  final String weekEndKey;
  final String label;
  final int totalMinutesOrReps;
  final int elapsedDays;
  final double weekAverage;
  final double cumulativeAverage;

  const WeeklyProgressionPoint({
    required this.weekStartKey,
    required this.weekEndKey,
    required this.label,
    required this.totalMinutesOrReps,
    required this.elapsedDays,
    required this.weekAverage,
    required this.cumulativeAverage,
  });
}

class HabitStatsSummary {
  final String habitId;
  final bool isTimed;
  final int todaySessionsOrSets;
  final int todayTotalMinutesOrReps;
  // Map of 'YYYY-MM-DD' -> total minutes or reps for the 7 days of the selected week
  final Map<String, int> weeklyTotalsByDate;
  final int weeklyTotalMinutesOrReps;
  final int weeklyElapsedDays;
  final double weeklyAverage;
  // Set of 'YYYY-MM-DD' where the user showed up (>=1 block or >=1 set)
  final Set<String> showedUpDates;
  final int daysShowedUpInMonth;
  final int monthlyTotalMinutesOrReps;
  final int monthlyElapsedDays;
  final double monthlyAverage;
  final int allTimeTotalMinutesOrReps;
  final int allTimeElapsedDays;
  final double allTimeAverage;
  final List<MonthlyProgressionPoint> monthlyProgression;
  final List<WeeklyProgressionPoint> weeklyAllTimeProgression;
  final int currentStreak;
  final int longestStreak;

  const HabitStatsSummary({
    required this.habitId,
    required this.isTimed,
    required this.todaySessionsOrSets,
    required this.todayTotalMinutesOrReps,
    required this.weeklyTotalsByDate,
    required this.weeklyTotalMinutesOrReps,
    required this.weeklyElapsedDays,
    required this.weeklyAverage,
    required this.showedUpDates,
    required this.daysShowedUpInMonth,
    required this.monthlyTotalMinutesOrReps,
    required this.monthlyElapsedDays,
    required this.monthlyAverage,
    required this.allTimeTotalMinutesOrReps,
    required this.allTimeElapsedDays,
    required this.allTimeAverage,
    required this.monthlyProgression,
    required this.weeklyAllTimeProgression,
    required this.currentStreak,
    required this.longestStreak,
  });
}

@DriftDatabase(
  tables: [
    Habits,
    Sessions,
    SessionBlocks,
    RepLogs,
    CalendarLinks,
    Settings,
  ],
)
class AppDatabase extends _$AppDatabase {
  final int _targetSchemaVersion;
  final bool forceMigrationFailure;
  static const _uuid = Uuid();

  /// By default in v1, database schemaVersion starts at 1.
  /// When upgrading to v2 or v3 (or in migration tests), pass [targetSchemaVersion].
  AppDatabase(
    super.e, {
    int targetSchemaVersion = 1,
    this.forceMigrationFailure = false,
  }) : _targetSchemaVersion = targetSchemaVersion;

  @override
  int get schemaVersion => _targetSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          if (_targetSchemaVersion == 1) {
            final s1 = Schema1(database: this);
            for (final entity in s1.entities) {
              await m.create(entity);
            }
          } else if (_targetSchemaVersion == 2) {
            final s2 = Schema2(database: this);
            for (final entity in s2.entities) {
              await m.create(entity);
            }
          } else {
            await m.createAll();
          }
          await seedDefaultHabitsIfNeeded();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from > to) {
            throw DatabaseDowngradeException(
              databaseVersion: from,
              appVersion: to,
            );
          }
          if (forceMigrationFailure) {
            throw MigrationFailedException(
              fromVersion: from,
              toVersion: to,
              cause: 'Forced migration failure for recovery verification.',
            );
          }
          await customStatement('PRAGMA foreign_keys = OFF');
          await transaction(() async {
            await stepByStep(
              from1To2: (m, schema) async {
                await m.addColumn(schema.sessions, schema.sessions.notes);
                await m.addColumn(schema.repLogs, schema.repLogs.notes);
              },
              from2To3: (m, schema) async {
                await m.addColumn(
                  schema.calendarLinks,
                  schema.calendarLinks.retryCount,
                );
              },
            )(m, from, to);
          });
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          if (details.wasCreated) {
            await seedDefaultHabitsIfNeeded();
          }
        },
      );

  /// Seeds starter chats ONLY when the database is first created and empty.
  /// Never re-adds chats the user intentionally deleted or edited.
  Future<void> seedDefaultHabitsIfNeeded() async {
    final seedFlag = await getSetting('seed_completed_v1');
    if (seedFlag == 'true') return;

    final existingCountExp = habits.id.count();
    final query = selectOnly(habits)..addColumns([existingCountExp]);
    final count = await query.map((row) => row.read(existingCountExp)).getSingle();
    if ((count ?? 0) > 0) {
      await setSetting('seed_completed_v1', 'true');
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await batch((b) {
      for (final spec in DefaultHabits.initialHabits) {
        b.insert(
          habits,
          HabitsCompanion.insert(
            id: spec.id,
            parentId: Value(spec.parentId),
            name: spec.name,
            type: spec.type,
            purpose: spec.purpose,
            goal: spec.goal,
            goalUnit: Value(spec.goalUnit),
            defaultSessionTitle: Value(spec.defaultSessionTitle),
            calendarColorId: Value(spec.calendarColorId),
            presetsJson: Value(spec.presetsJson),
            isGroup: Value(spec.isGroup),
            sortOrder: Value(spec.sortOrder),
            createdAt: nowMs,
            isArchived: const Value(false),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
    await setSetting('seed_completed_v1', 'true');
  }

  // ---------------------------------------------------------------------------
  // SETTINGS
  // ---------------------------------------------------------------------------

  Future<String?> getSetting(String key) async {
    final row = await (select(settings)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) async {
    await into(settings).insertOnConflictUpdate(
      SettingsCompanion.insert(key: key, value: value),
    );
  }

  Future<void> deleteSetting(String key) async {
    await (delete(settings)..where((t) => t.key.equals(key))).go();
  }

  Future<Map<String, String>> getAllSettingsMap() async {
    final rows = await select(settings).get();
    return {for (final r in rows) r.key: r.value};
  }

  // ---------------------------------------------------------------------------
  // HABITS
  // ---------------------------------------------------------------------------

  Future<List<Habit>> getTopLevelHabits() {
    return (select(habits)
          ..where((h) => h.parentId.isNull() & h.isArchived.equals(false))
          ..orderBy([(h) => OrderingTerm.asc(h.sortOrder)]))
        .get();
  }

  Stream<List<Habit>> watchTopLevelHabits() {
    return (select(habits)
          ..where((h) => h.parentId.isNull() & h.isArchived.equals(false))
          ..orderBy([(h) => OrderingTerm.asc(h.sortOrder)]))
        .watch();
  }

  Future<List<Habit>> getSubHabits(String parentId) {
    return (select(habits)
          ..where(
              (h) => h.parentId.equals(parentId) & h.isArchived.equals(false))
          ..orderBy([(h) => OrderingTerm.asc(h.sortOrder)]))
        .get();
  }

  Future<List<Habit>> getAllHabits() {
    return (select(habits)..orderBy([(h) => OrderingTerm.asc(h.sortOrder)]))
        .get();
  }

  Future<Habit?> getHabitById(String id) {
    return (select(habits)..where((h) => h.id.equals(id))).getSingleOrNull();
  }

  Stream<Habit?> watchHabitById(String id) {
    return (select(habits)..where((h) => h.id.equals(id))).watchSingleOrNull();
  }

  Future<void> updateHabitDetails({
    required String id,
    String? name,
    String? purpose,
    int? goal,
    String? defaultSessionTitle,
    String? calendarColorId,
    List<int>? presets,
  }) async {
    await transaction(() async {
      await (update(habits)..where((h) => h.id.equals(id))).write(
        HabitsCompanion(
          name: name != null ? Value(name) : const Value.absent(),
          purpose: purpose != null ? Value(purpose) : const Value.absent(),
          goal: goal != null ? Value(goal) : const Value.absent(),
          defaultSessionTitle: defaultSessionTitle != null
              ? Value(defaultSessionTitle)
              : const Value.absent(),
          calendarColorId: calendarColorId != null
              ? Value(calendarColorId)
              : const Value.absent(),
          presetsJson: presets != null
              ? Value(jsonEncode(presets))
              : const Value.absent(),
        ),
      );

      // If a group habit's color changed, keep sub-habits' color in sync with the group.
      if (calendarColorId != null) {
        await (update(habits)..where((h) => h.parentId.equals(id))).write(
          HabitsCompanion(calendarColorId: Value(calendarColorId)),
        );
      }
    });
  }

  /// Creates a new custom timed chat for any activity the user wants to track.
  Future<Habit> createCustomHabit({
    required String name,
    required String calendarColorId,
    required int goal,
    required List<int> presets,
    String purpose = '',
    DateTime? now,
  }) async {
    final trimmedName = name.trim();
    final safeGoal = goal.clamp(5, 480);
    final safePresets =
        presets.isEmpty ? DefaultHabits.flexiblePresets : presets;
    final existing = await getTopLevelHabits();
    final nextSort = existing.isEmpty
        ? 1
        : existing.map((h) => h.sortOrder).reduce(math.max) + 1;
    final id = 'chat_${_uuid.v4().replaceAll('-', '').substring(0, 12)}';
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;

    final companion = HabitsCompanion.insert(
      id: id,
      parentId: const Value(null),
      name: trimmedName,
      type: 'timed',
      purpose: purpose.trim(),
      goal: safeGoal,
      goalUnit: const Value('min'),
      defaultSessionTitle: Value(trimmedName),
      calendarColorId: Value(calendarColorId),
      presetsJson: Value(jsonEncode(safePresets)),
      isGroup: const Value(false),
      sortOrder: Value(nextSort),
      createdAt: nowMs,
      isArchived: const Value(false),
    );
    await into(habits).insert(companion);
    return (await getHabitById(id))!;
  }

  /// Permanently deletes a chat and all of its local sessions, blocks,
  /// bottlenecks, and calendar link metadata.
  Future<void> deleteCustomHabit(String habitId) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await transaction(() async {
      final subHabits = await getSubHabits(habitId);
      final allHabitIds = <String>[habitId, ...subHabits.map((h) => h.id)];

      for (final hid in allHabitIds) {
        final habitSessions = await getSessionsForHabit(hid);
        for (final s in habitSessions) {
          await (delete(settings)
                ..where(
                  (st) =>
                      st.key.equals('$_sessionBottleneckPrefix${s.id}') |
                      st.key.equals('$_sessionBottleneckNotePrefix${s.id}') |
                      st.key.equals('$_sessionBottleneckNoteAtPrefix${s.id}'),
                ))
              .go();
        }
        await (delete(settings)
              ..where(
                (st) =>
                    st.key.like('$_bottleneckPrefix$hid:%') |
                    st.key.equals('$_lastBottleneckPrefix$hid') |
                    st.key.equals('$_pinnedBottleneckPrefix$hid'),
              ))
            .go();
        await (delete(repLogs)..where((r) => r.habitId.equals(hid))).go();

        // Queue deletion of any already-synced Calendar events instead of orphaning them.
        final links = await (select(calendarLinks)
              ..where((c) => c.habitId.equals(hid)))
            .get();
        for (final link in links) {
          if (link.googleEventId != null && link.googleEventId!.isNotEmpty) {
            await (update(calendarLinks)..where((c) => c.id.equals(link.id)))
                .write(
              CalendarLinksCompanion(
                syncStatus: const Value('pending_delete'),
                updatedAt: Value(nowMs),
              ),
            );
          } else {
            await (delete(calendarLinks)..where((c) => c.id.equals(link.id)))
                .go();
          }
        }

        await (delete(sessionBlocks)..where((b) => b.habitId.equals(hid))).go();
        await (delete(sessions)..where((s) => s.habitId.equals(hid))).go();
      }

      final currentObs = await getObsessionHabitId();
      if (currentObs != null && allHabitIds.contains(currentObs)) {
        await setObsessionHabitId(null);
      }

      await (delete(habits)
            ..where((h) => h.id.equals(habitId) | h.parentId.equals(habitId)))
          .go();
    });
  }

  /// Allows adding future habits (drawing, writing, projects) without any structural changes.
  Future<Habit> addNewHabit({
    required String name,
    required String type,
    required String purpose,
    required int goal,
    required String goalUnit,
    required String defaultSessionTitle,
    required String calendarColorId,
    required List<int> presets,
    String? parentId,
    bool isGroup = false,
  }) async {
    final id = _uuid.v4();
    final existing = await getAllHabits();
    final nextOrder = existing.isEmpty
        ? 1
        : existing.map((e) => e.sortOrder).reduce(math.max) + 1;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await into(habits).insert(
      HabitsCompanion.insert(
        id: id,
        parentId: Value(parentId),
        name: name,
        type: type,
        purpose: purpose,
        goal: goal,
        goalUnit: Value(goalUnit),
        defaultSessionTitle: Value(defaultSessionTitle),
        calendarColorId: Value(calendarColorId),
        presetsJson: Value(jsonEncode(presets)),
        isGroup: Value(isGroup),
        sortOrder: Value(nextOrder),
        createdAt: nowMs,
        isArchived: const Value(false),
      ),
    );
    return (await getHabitById(id))!;
  }

  // ---------------------------------------------------------------------------
  // TIMED SESSIONS & BLOCKS
  // ---------------------------------------------------------------------------

  static const int keepGoingWindowMs = 2 * 60 * 1000; // 2 minutes

  Future<List<Session>> getSessionsForHabit(String habitId) {
    return (select(sessions)
          ..where((s) => s.habitId.equals(habitId))
          ..orderBy([(s) => OrderingTerm.asc(s.startedAt)]))
        .get();
  }

  Stream<List<Session>> watchSessionsForHabit(String habitId) {
    return (select(sessions)
          ..where((s) => s.habitId.equals(habitId))
          ..orderBy([(s) => OrderingTerm.asc(s.startedAt)]))
        .watch();
  }

  Future<List<SessionBlock>> getBlocksForSession(String sessionId) {
    return (select(sessionBlocks)
          ..where((b) => b.sessionId.equals(sessionId))
          ..orderBy([(b) => OrderingTerm.asc(b.blockIndex)]))
        .get();
  }

  Future<Session?> getActiveOrKeepGoingSession(String habitId) async {
    final rows = await (select(sessions)
          ..where(
            (s) =>
                s.habitId.equals(habitId) &
                s.status.isIn(const [
                  'running',
                  'overtime',
                  'awaiting_keep_going',
                ]),
          )
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first;
  }

  /// Reconciles any timed sessions whose countdown block has finished while the app
  /// was closed or in the background.
  /// - For Gym: completes directly after the 1h 30m countdown.
  /// - For Study / Reading: transitions into `'awaiting_keep_going'` (2-minute keep-going
  ///   window without running an overtime stopwatch), and auto-completes once 2 min pass.
  Future<List<Session>> reconcileExpiredTimedSessions({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final nowMs = current.millisecondsSinceEpoch;
    final transitionedSessions = <Session>[];

    final activeSessions = await (select(sessions)
          ..where(
            (s) => s.status.isIn(
              const ['running', 'overtime', 'awaiting_keep_going'],
            ),
          ))
        .get();

    for (final s in activeSessions) {
      if (s.status == 'overtime') {
        // Gracefully finalize any legacy overtime session from v1.0.1 on update.
        await (update(sessions)..where((tbl) => tbl.id.equals(s.id))).write(
          const SessionsCompanion(
            status: Value('completed'),
            activeBlockEndAt: Value(null),
          ),
        );
        continue;
      }

      if (s.status == 'running' && !s.isStopwatch && s.activeBlockEndAt != null) {
        final targetEnd = s.activeBlockEndAt!;
        if (nowMs >= targetEnd) {
          // Mark any uncompleted blocks as completed at targetEnd
          await (update(sessionBlocks)
                ..where(
                  (b) => b.sessionId.equals(s.id) & b.completedAt.isNull(),
                ))
              .write(SessionBlocksCompanion(completedAt: Value(targetEnd)));

          final habit = await getHabitById(s.habitId);
          final isFixedNoKeepGoing = habit != null &&
              DefaultHabits.isSingleFixedBlock(
                DefaultHabits.decodePresets(habit.presetsJson),
              );
          final expiredKeepGoing = (nowMs - targetEnd) > keepGoingWindowMs;
          final nextStatus = (isFixedNoKeepGoing || expiredKeepGoing)
              ? 'completed'
              : 'awaiting_keep_going';

          await (update(sessions)..where((tbl) => tbl.id.equals(s.id))).write(
            SessionsCompanion(
              status: Value(nextStatus),
              endedAt: Value(targetEnd),
              activeBlockEndAt: const Value(null),
            ),
          );

          final updated = await (select(sessions)
                ..where((tbl) => tbl.id.equals(s.id)))
              .getSingle();
          transitionedSessions.add(updated);
        }
      } else if (s.status == 'awaiting_keep_going' && s.endedAt != null) {
        if (nowMs - s.endedAt! > keepGoingWindowMs) {
          await (update(sessions)..where((tbl) => tbl.id.equals(s.id))).write(
            const SessionsCompanion(status: Value('completed')),
          );
        }
      }
    }

    return transitionedSessions;
  }

  Future<int> getTodayTotalMinutesForHabit(
    String habitId,
    String localDate,
  ) async {
    final blocks = await (select(sessionBlocks)
          ..where(
            (b) =>
                b.habitId.equals(habitId) & b.localDate.equals(localDate),
          ))
        .get();
    return blocks.fold<int>(0, (sum, b) => sum + b.durationMinutes);
  }

  /// Starts a new timed session (either fixed preset minutes or Stopwatch) and queues
  /// its Google Calendar event creation immediately.
  /// When [bottleneckId] is supplied, the bottleneck's title becomes the session &
  /// Google Calendar event title, and the session's duration accumulates onto that bottleneck.
  Future<Session> startTimedSession({
    required String habitId,
    required String title,
    required int durationMinutes,
    required bool isStopwatch,
    String? bottleneckId,
    DateTime? now,
  }) async {
    final startDt = now ?? DateTime.now();
    final startMs = startDt.millisecondsSinceEpoch;
    final localDate = HabitDateUtils.toLocalDateKey(startDt);
    final habit = (await getHabitById(habitId))!;
    final linkedBottleneck = bottleneckId != null
        ? await getBottleneckById(habitId, bottleneckId)
        : null;
    final effectiveTitle = linkedBottleneck != null
        ? linkedBottleneck.title
        : (title.trim().isEmpty
            ? (habit.defaultSessionTitle.isEmpty
                ? '${habit.name} Session'
                : habit.defaultSessionTitle)
            : title.trim());

    final sessionId = _uuid.v4();
    final blockId = _uuid.v4();
    final targetEndMs = isStopwatch
        ? startMs + const Duration(minutes: 1).inMilliseconds
        : startMs + Duration(minutes: durationMinutes).inMilliseconds;

    await transaction(() async {
      await into(sessions).insert(
        SessionsCompanion.insert(
          id: sessionId,
          habitId: habitId,
          title: effectiveTitle,
          startedAt: startMs,
          endedAt: Value(isStopwatch ? null : targetEndMs),
          activeBlockEndAt: Value(isStopwatch ? null : targetEndMs),
          isStopwatch: Value(isStopwatch),
          status: 'running',
          totalMinutes: Value(isStopwatch ? 0 : durationMinutes),
          blockCount: const Value(1),
          localDate: localDate,
        ),
      );

      await into(sessionBlocks).insert(
        SessionBlocksCompanion.insert(
          id: blockId,
          sessionId: sessionId,
          habitId: habitId,
          blockIndex: 1,
          durationMinutes: isStopwatch ? 0 : durationMinutes,
          isStopwatch: Value(isStopwatch),
          startedAt: startMs,
          targetEndAt: targetEndMs,
          completedAt: const Value(null),
          localDate: localDate,
        ),
      );

      if (linkedBottleneck != null) {
        await setSetting(
          '$_sessionBottleneckPrefix$sessionId',
          linkedBottleneck.id,
        );
        await setSetting(
          '$_lastBottleneckPrefix$habitId',
          linkedBottleneck.id,
        );
      }

      final todayTotal = await getTodayTotalMinutesForHabit(habitId, localDate);
      final bottleneckTotal = linkedBottleneck != null
          ? await getTotalMinutesForBottleneck(habitId, linkedBottleneck.id)
          : null;
      final description = _buildTimedEventDescription(
        habitName: habit.name,
        blocksSoFar: 1,
        sessionMinutes: isStopwatch ? 0 : durationMinutes,
        todayTotalMinutes: todayTotal,
        bottleneckTitle: linkedBottleneck?.title,
        bottleneckTotalMinutes: bottleneckTotal,
      );

      final payload = {
        'title': effectiveTitle,
        'description': description,
        'startEpochMs': startMs,
        'endEpochMs': targetEndMs,
        'colorId': habit.calendarColorId,
        'isAllDay': false,
        'localDate': localDate,
      };

      await into(calendarLinks).insertOnConflictUpdate(
        CalendarLinksCompanion.insert(
          id: 'session:$sessionId',
          entityType: 'timed_session',
          entityId: sessionId,
          habitId: habitId,
          localDate: localDate,
          syncStatus: 'pending_create',
          payloadJson: jsonEncode(payload),
          updatedAt: startMs,
        ),
      );
    });

    return (await (select(sessions)..where((s) => s.id.equals(sessionId)))
        .getSingle());
  }

  /// Finishes a running Stopwatch session when the user taps Finish.
  Future<Session> finishStopwatchSession({
    required String sessionId,
    DateTime? now,
  }) async {
    final endDt = now ?? DateTime.now();
    final endMs = endDt.millisecondsSinceEpoch;

    return transaction(() async {
      final session = await (select(sessions)
            ..where((s) => s.id.equals(sessionId)))
          .getSingle();
      // Prevent double-tap / stale finish from duplicating stopwatch minutes.
      if (session.status != 'running' || !session.isStopwatch) {
        return session;
      }
      final habit = (await getHabitById(session.habitId))!;
      final blocks = await getBlocksForSession(sessionId);
      final blockStartMs =
          blocks.isNotEmpty ? blocks.last.startedAt : session.startedAt;

      final elapsedSeconds =
          math.max(1, ((endMs - blockStartMs) / 1000).round());
      final elapsedMinutes = math.max(1, (elapsedSeconds / 60).round());

      if (blocks.isNotEmpty) {
        final lastBlock = blocks.last;
        await (update(sessionBlocks)..where((b) => b.id.equals(lastBlock.id)))
            .write(
          SessionBlocksCompanion(
            durationMinutes: Value(elapsedMinutes),
            targetEndAt: Value(endMs),
            completedAt: Value(endMs),
          ),
        );
      }

      final newSessionTotal = session.totalMinutes + elapsedMinutes;
      await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
        SessionsCompanion(
          endedAt: Value(endMs),
          activeBlockEndAt: const Value(null),
          status: const Value('awaiting_keep_going'),
          totalMinutes: Value(newSessionTotal),
        ),
      );

      final todayTotal = await getTodayTotalMinutesForHabit(
        session.habitId,
        session.localDate,
      );
      final bId = await getSessionBottleneckId(sessionId);
      final linkedBottleneck = bId != null
          ? await getBottleneckById(session.habitId, bId)
          : null;
      final bottleneckTotal = linkedBottleneck != null
          ? await getTotalMinutesForBottleneck(
              session.habitId,
              linkedBottleneck.id,
            )
          : null;
      final description = _buildTimedEventDescription(
        habitName: habit.name,
        blocksSoFar: session.blockCount,
        sessionMinutes: newSessionTotal,
        todayTotalMinutes: todayTotal,
        bottleneckTitle: linkedBottleneck?.title,
        bottleneckTotalMinutes: bottleneckTotal,
      );

      final existingLink = await (select(calendarLinks)
            ..where((c) => c.id.equals('session:$sessionId')))
          .getSingleOrNull();

      final payload = {
        'title': session.title,
        'description': description,
        'startEpochMs': session.startedAt,
        'endEpochMs': endMs,
        'colorId': habit.calendarColorId,
        'isAllDay': false,
        'localDate': session.localDate,
      };

      await into(calendarLinks).insertOnConflictUpdate(
        CalendarLinksCompanion(
          id: Value('session:$sessionId'),
          entityType: const Value('timed_session'),
          entityId: Value(sessionId),
          habitId: Value(session.habitId),
          localDate: Value(session.localDate),
          googleEventId: Value(existingLink?.googleEventId),
          calendarId: Value(existingLink?.calendarId),
          syncStatus: Value(
            existingLink?.googleEventId != null
                ? 'pending_update'
                : 'pending_create',
          ),
          payloadJson: Value(jsonEncode(payload)),
          updatedAt: Value(endMs),
        ),
      );

      return (await (select(sessions)..where((s) => s.id.equals(sessionId)))
          .getSingle());
    });
  }

  /// Finalizes an `'overtime'` timed session when the user taps Done.
  /// Total duration includes the initial planned block PLUS all extra stopwatch time
  /// elapsed after the block ended, and updates the SAME Google Calendar event.
  Future<Session> completeOvertimeSession({
    required String sessionId,
    DateTime? now,
  }) async {
    final doneDt = now ?? DateTime.now();
    final doneMs = doneDt.millisecondsSinceEpoch;

    return transaction(() async {
      final session = await (select(sessions)
            ..where((s) => s.id.equals(sessionId)))
          .getSingle();
      if (session.status == 'completed') {
        return session;
      }
      final habit = (await getHabitById(session.habitId))!;
      final blocks = await getBlocksForSession(sessionId);
      final lastBlock = blocks.isNotEmpty ? blocks.last : null;

      final blockEndMs =
          session.endedAt ?? lastBlock?.targetEndAt ?? session.startedAt;
      final extraMs = math.max(0, doneMs - blockEndMs);
      final extraMinutes = (extraMs / 60000).round();
      final finalSessionTotal = session.totalMinutes + extraMinutes;
      final finalEndMs = math.max(blockEndMs, doneMs);

      if (lastBlock != null) {
        final finalBlockDuration = lastBlock.durationMinutes + extraMinutes;
        await (update(sessionBlocks)..where((b) => b.id.equals(lastBlock.id)))
            .write(
          SessionBlocksCompanion(
            durationMinutes: Value(finalBlockDuration),
            targetEndAt: Value(finalEndMs),
            completedAt: Value(finalEndMs),
          ),
        );
      }

      await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
        SessionsCompanion(
          status: const Value('completed'),
          endedAt: Value(finalEndMs),
          activeBlockEndAt: const Value(null),
          totalMinutes: Value(finalSessionTotal),
        ),
      );

      final todayTotal = await getTodayTotalMinutesForHabit(
        session.habitId,
        session.localDate,
      );
      final description = _buildTimedEventDescription(
        habitName: habit.name,
        blocksSoFar: session.blockCount,
        sessionMinutes: finalSessionTotal,
        todayTotalMinutes: todayTotal,
      );

      final existingLink = await (select(calendarLinks)
            ..where((c) => c.id.equals('session:$sessionId')))
          .getSingleOrNull();

      final payload = {
        'title': session.title,
        'description': description,
        'startEpochMs': session.startedAt,
        'endEpochMs': finalEndMs,
        'colorId': habit.calendarColorId,
        'isAllDay': false,
        'localDate': session.localDate,
      };

      await into(calendarLinks).insertOnConflictUpdate(
        CalendarLinksCompanion(
          id: Value('session:$sessionId'),
          entityType: const Value('timed_session'),
          entityId: Value(sessionId),
          habitId: Value(session.habitId),
          localDate: Value(session.localDate),
          googleEventId: Value(existingLink?.googleEventId),
          calendarId: Value(existingLink?.calendarId),
          syncStatus: Value(
            existingLink?.googleEventId != null
                ? 'pending_update'
                : 'pending_create',
          ),
          payloadJson: Value(jsonEncode(payload)),
          updatedAt: Value(finalEndMs),
        ),
      );

      return (await (select(sessions)..where((s) => s.id.equals(sessionId)))
          .getSingle());
    });
  }

  /// Stops a running timed session early (e.g. Gym Stop -> Finish & Save) and saves
  /// the actual elapsed minutes, updating the Google Calendar event end time.
  Future<Session> stopTimedSessionEarly({
    required String sessionId,
    DateTime? now,
  }) async {
    final stopDt = now ?? DateTime.now();
    final stopMs = stopDt.millisecondsSinceEpoch;

    return transaction(() async {
      final session = await (select(sessions)
            ..where((s) => s.id.equals(sessionId)))
          .getSingle();
      if (session.status != 'running') {
        return session;
      }
      final habit = (await getHabitById(session.habitId))!;
      final blocks = await getBlocksForSession(sessionId);
      final lastBlock = blocks.isNotEmpty ? blocks.last : null;

      final priorMinutes = lastBlock == null
          ? 0
          : blocks
              .where((b) => b.id != lastBlock.id)
              .fold<int>(0, (sum, b) => sum + b.durationMinutes);
      final blockStartMs = lastBlock?.startedAt ?? session.startedAt;
      final elapsedMs = math.max(0, stopMs - blockStartMs);
      final actualBlockMinutes = math.max(1, (elapsedMs / 60000).round());
      final actualSessionTotal = priorMinutes + actualBlockMinutes;
      final effectiveEndMs = math.max(
        session.startedAt + const Duration(minutes: 1).inMilliseconds,
        stopMs,
      );

      if (lastBlock != null) {
        await (update(sessionBlocks)..where((b) => b.id.equals(lastBlock.id)))
            .write(
          SessionBlocksCompanion(
            durationMinutes: Value(actualBlockMinutes),
            targetEndAt: Value(effectiveEndMs),
            completedAt: Value(effectiveEndMs),
          ),
        );
      }

      await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
        SessionsCompanion(
          status: const Value('completed'),
          endedAt: Value(effectiveEndMs),
          activeBlockEndAt: const Value(null),
          totalMinutes: Value(actualSessionTotal),
        ),
      );

      final todayTotal = await getTodayTotalMinutesForHabit(
        session.habitId,
        session.localDate,
      );
      final bId = await getSessionBottleneckId(sessionId);
      final linkedBottleneck = bId != null
          ? await getBottleneckById(session.habitId, bId)
          : null;
      final bottleneckTotal = linkedBottleneck != null
          ? await getTotalMinutesForBottleneck(
              session.habitId,
              linkedBottleneck.id,
            )
          : null;
      final description = _buildTimedEventDescription(
        habitName: habit.name,
        blocksSoFar: session.blockCount,
        sessionMinutes: actualSessionTotal,
        todayTotalMinutes: todayTotal,
        bottleneckTitle: linkedBottleneck?.title,
        bottleneckTotalMinutes: bottleneckTotal,
      );

      final existingLink = await (select(calendarLinks)
            ..where((c) => c.id.equals('session:$sessionId')))
          .getSingleOrNull();

      final payload = {
        'title': session.title,
        'description': description,
        'startEpochMs': session.startedAt,
        'endEpochMs': effectiveEndMs,
        'colorId': habit.calendarColorId,
        'isAllDay': false,
        'localDate': session.localDate,
      };

      await into(calendarLinks).insertOnConflictUpdate(
        CalendarLinksCompanion(
          id: Value('session:$sessionId'),
          entityType: const Value('timed_session'),
          entityId: Value(sessionId),
          habitId: Value(session.habitId),
          localDate: Value(session.localDate),
          googleEventId: Value(existingLink?.googleEventId),
          calendarId: Value(existingLink?.calendarId),
          syncStatus: Value(
            existingLink?.googleEventId != null
                ? 'pending_update'
                : 'pending_create',
          ),
          payloadJson: Value(jsonEncode(payload)),
          updatedAt: Value(stopMs),
        ),
      );

      return (await (select(sessions)..where((s) => s.id.equals(sessionId)))
          .getSingle());
    });
  }

  /// Discards a running timed session completely (deletes local rows and queues
  /// deletion of the Google Calendar event if it was already synced).
  Future<void> discardTimedSession({
    required String sessionId,
    DateTime? now,
  }) async {
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;

    await transaction(() async {
      await (delete(sessionBlocks)
            ..where((b) => b.sessionId.equals(sessionId)))
          .go();
      await (delete(sessions)..where((s) => s.id.equals(sessionId))).go();
      await deleteSetting('$_sessionBottleneckPrefix$sessionId');
      await deleteSetting('$_sessionBottleneckNotePrefix$sessionId');
      await deleteSetting('$_sessionBottleneckNoteAtPrefix$sessionId');

      final linkId = 'session:$sessionId';
      final existingLink = await (select(calendarLinks)
            ..where((c) => c.id.equals(linkId)))
          .getSingleOrNull();
      if (existingLink != null) {
        if (existingLink.googleEventId != null &&
            existingLink.googleEventId!.isNotEmpty) {
          await (update(calendarLinks)..where((c) => c.id.equals(linkId)))
              .write(
            CalendarLinksCompanion(
              syncStatus: const Value('pending_delete'),
              updatedAt: Value(nowMs),
            ),
          );
        } else {
          await (delete(calendarLinks)..where((c) => c.id.equals(linkId))).go();
        }
      }
    });
  }

  Future<void> deleteCalendarLinkById(String linkId) async {
    await (delete(calendarLinks)..where((c) => c.id.equals(linkId))).go();
  }

  /// Handles tapping one of the Keep going (10 / 20 / 30 / 40 / Stopwatch) buttons after a block ends.
  /// - If <= 2 minutes have passed since the previous block ended, starts the next block now
  ///   and extends the SAME calendar event's end time and updates its description.
  /// - If > 2 minutes have passed since the previous block ended, closes the old session and
  ///   creates a NEW session + NEW calendar event instead.
  Future<({Session session, bool extendedExistingEvent})> keepGoingSession({
    required String sessionId,
    required int additionalMinutes,
    bool isStopwatch = false,
    DateTime? now,
  }) async {
    final tapDt = now ?? DateTime.now();
    final tapMs = tapDt.millisecondsSinceEpoch;

    final existingSession = await (select(sessions)
          ..where((s) => s.id.equals(sessionId)))
        .getSingle();

    // Prevent double-tap from inserting overlapping blocks into an already-running session.
    if (existingSession.status == 'running') {
      return (session: existingSession, extendedExistingEvent: true);
    }

    final prevEndMs =
        existingSession.endedAt ?? existingSession.activeBlockEndAt ?? tapMs;
    final elapsedAfterBlockEnd = tapMs - prevEndMs;
    final tapLocalDate = HabitDateUtils.toLocalDateKey(tapDt);
    final canExtend = existingSession.status == 'awaiting_keep_going' &&
        elapsedAfterBlockEnd <= keepGoingWindowMs &&
        tapLocalDate == existingSession.localDate;

    if (!canExtend) {
      // More than 2 minutes passed, midnight rolled over, or session was already closed:
      // Close old session and create a brand-new session & calendar event.
      if (existingSession.status != 'completed') {
        await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
          const SessionsCompanion(
            status: Value('completed'),
            activeBlockEndAt: Value(null),
          ),
        );
      }
      final prevBottleneckId = await getSessionBottleneckId(sessionId);
      final newSession = await startTimedSession(
        habitId: existingSession.habitId,
        title: existingSession.title,
        durationMinutes: isStopwatch ? 0 : additionalMinutes,
        isStopwatch: isStopwatch,
        bottleneckId: prevBottleneckId,
        now: tapDt,
      );
      return (session: newSession, extendedExistingEvent: false);
    }

    // Within 2 minutes: extend the SAME session and SAME calendar event!
    return transaction(() async {
      final habit = (await getHabitById(existingSession.habitId))!;
      final nextBlockIndex = existingSession.blockCount + 1;
      final newTargetEndMs = isStopwatch
          ? tapMs + const Duration(minutes: 1).inMilliseconds
          : tapMs + Duration(minutes: additionalMinutes).inMilliseconds;
      final newTotalMinutes = isStopwatch
          ? existingSession.totalMinutes
          : existingSession.totalMinutes + additionalMinutes;
      final localDate = HabitDateUtils.toLocalDateKey(tapDt);

      await into(sessionBlocks).insert(
        SessionBlocksCompanion.insert(
          id: _uuid.v4(),
          sessionId: sessionId,
          habitId: existingSession.habitId,
          blockIndex: nextBlockIndex,
          durationMinutes: isStopwatch ? 0 : additionalMinutes,
          isStopwatch: Value(isStopwatch),
          startedAt: tapMs,
          targetEndAt: newTargetEndMs,
          completedAt: const Value(null),
          localDate: localDate,
        ),
      );

      await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
        SessionsCompanion(
          endedAt: Value(isStopwatch ? null : newTargetEndMs),
          activeBlockEndAt: Value(isStopwatch ? null : newTargetEndMs),
          isStopwatch: Value(isStopwatch),
          status: const Value('running'),
          totalMinutes: Value(newTotalMinutes),
          blockCount: Value(nextBlockIndex),
        ),
      );

      final todayTotal = await getTodayTotalMinutesForHabit(
        existingSession.habitId,
        localDate,
      );
      final bId = await getSessionBottleneckId(sessionId);
      final linkedBottleneck = bId != null
          ? await getBottleneckById(existingSession.habitId, bId)
          : null;
      final bottleneckTotal = linkedBottleneck != null
          ? await getTotalMinutesForBottleneck(
              existingSession.habitId,
              linkedBottleneck.id,
            )
          : null;
      final description = _buildTimedEventDescription(
        habitName: habit.name,
        blocksSoFar: nextBlockIndex,
        sessionMinutes: newTotalMinutes,
        todayTotalMinutes: todayTotal,
        bottleneckTitle: linkedBottleneck?.title,
        bottleneckTotalMinutes: bottleneckTotal,
      );

      final existingLink = await (select(calendarLinks)
            ..where((c) => c.id.equals('session:$sessionId')))
          .getSingleOrNull();

      final payload = {
        'title': existingSession.title,
        'description': description,
        'startEpochMs': existingSession.startedAt,
        'endEpochMs': newTargetEndMs,
        'colorId': habit.calendarColorId,
        'isAllDay': false,
        'localDate': existingSession.localDate,
      };

      await into(calendarLinks).insertOnConflictUpdate(
        CalendarLinksCompanion(
          id: Value('session:$sessionId'),
          entityType: const Value('timed_session'),
          entityId: Value(sessionId),
          habitId: Value(existingSession.habitId),
          localDate: Value(existingSession.localDate),
          googleEventId: Value(existingLink?.googleEventId),
          calendarId: Value(existingLink?.calendarId),
          syncStatus: Value(
            existingLink?.googleEventId != null
                ? 'pending_update'
                : 'pending_create',
          ),
          payloadJson: Value(jsonEncode(payload)),
          updatedAt: Value(tapMs),
        ),
      );

      final updatedSession = await (select(sessions)
            ..where((s) => s.id.equals(sessionId)))
          .getSingle();
      return (session: updatedSession, extendedExistingEvent: true);
    });
  }

  Future<void> closeSession(String sessionId) async {
    await (update(sessions)..where((s) => s.id.equals(sessionId))).write(
      const SessionsCompanion(
        status: Value('completed'),
        activeBlockEndAt: Value(null),
      ),
    );
  }

  String _buildTimedEventDescription({
    required String habitName,
    required int blocksSoFar,
    required int sessionMinutes,
    required int todayTotalMinutes,
    String? bottleneckTitle,
    int? bottleneckTotalMinutes,
  }) {
    final buf = StringBuffer()..writeln('Habit: $habitName');
    if (bottleneckTitle != null && bottleneckTitle.isNotEmpty) {
      buf.writeln('Bottleneck: $bottleneckTitle');
    }
    buf.writeln('Blocks so far: $blocksSoFar');
    buf.writeln('Session total: $sessionMinutes min');
    if (bottleneckTotalMinutes != null) {
      buf.writeln(
        'Total on bottleneck: ${BottleneckItem.formatDedicatedTime(bottleneckTotalMinutes)}',
      );
    }
    buf.write('Total minutes today: $todayTotalMinutes min');
    return buf.toString();
  }

  // ---------------------------------------------------------------------------
  // REORDERING & CONCENTRATION PREFERENCES (OBSESSION VS MAINTENANCE)
  // ---------------------------------------------------------------------------

  static const String obsessionHabitIdSettingKey = 'obsession_habit_id';
  static const String dailyZenTargetMinutesSettingKey =
      'daily_zen_target_minutes';

  Future<String?> getObsessionHabitId() async {
    final id = (await getSetting(obsessionHabitIdSettingKey))?.trim();
    if (id == null || id.isEmpty) return null;
    final h = await getHabitById(id);
    if (h == null || h.isArchived) return null;
    return h.id;
  }

  Future<void> setObsessionHabitId(String? habitId) async {
    if (habitId == null || habitId.trim().isEmpty) {
      await deleteSetting(obsessionHabitIdSettingKey);
    } else {
      await setSetting(obsessionHabitIdSettingKey, habitId.trim());
    }
  }

  Future<int> getDailyZenTargetMinutes() async {
    final raw = await getSetting(dailyZenTargetMinutesSettingKey);
    final parsed = int.tryParse(raw ?? '');
    if (parsed == null || parsed < 30 || parsed > 960) return 240; // 4h default
    return parsed;
  }

  Future<void> setDailyZenTargetMinutes(int minutes) async {
    await setSetting(
      dailyZenTargetMinutesSettingKey,
      minutes.clamp(30, 960).toString(),
    );
  }

  Future<void> moveHabitToTop(String habitId) async {
    final top = await getTopLevelHabits();
    if (top.isEmpty || top.first.id == habitId) return;
    final reordered = <String>[
      habitId,
      for (final h in top)
        if (h.id != habitId) h.id,
    ];
    await reorderTopLevelHabits(reordered);
  }

  Future<void> reorderTopLevelHabits(List<String> orderedIds) async {
    await transaction(() async {
      for (int i = 0; i < orderedIds.length; i++) {
        await (update(habits)..where((h) => h.id.equals(orderedIds[i]))).write(
          HabitsCompanion(sortOrder: Value(i + 1)),
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // BOTTLENECKS (PER-CHAT TOGGLE NOTES, MILESTONES & TIME LEDGER)
  // ---------------------------------------------------------------------------

  static const String _bottleneckPrefix = 'bottleneck:';
  static const String _sessionBottleneckPrefix = 'session_bottleneck:';
  static const String _sessionBottleneckNotePrefix = 'session_bn_note:';
  static const String _sessionBottleneckNoteAtPrefix = 'session_bn_note_at:';
  static const String _lastBottleneckPrefix = 'last_bottleneck:';

  Future<List<BottleneckItem>> getBottlenecksForHabit(String habitId) async {
    final prefix = '$_bottleneckPrefix$habitId:';
    final rows = await (select(settings)..where((t) => t.key.like('$prefix%')))
        .get();
    final items = <BottleneckItem>[];
    for (final row in rows) {
      final parsed = BottleneckItem.tryParse(row.value);
      if (parsed != null) items.add(parsed);
    }
    items.sort((a, b) {
      if (a.isOvercome != b.isOvercome) {
        return a.isOvercome ? 1 : -1;
      }
      if (a.isOvercome) {
        return (b.overcomeAtMs ?? b.updatedAtMs)
            .compareTo(a.overcomeAtMs ?? a.updatedAtMs);
      }
      return b.createdAtMs.compareTo(a.createdAtMs);
    });
    return items;
  }

  Future<BottleneckItem?> getBottleneckById(
    String habitId,
    String bottleneckId,
  ) async {
    final raw = await getSetting('$_bottleneckPrefix$habitId:$bottleneckId');
    if (raw == null || raw.isEmpty) return null;
    return BottleneckItem.tryParse(raw);
  }

  Future<BottleneckItem> createBottleneck({
    required String habitId,
    required String title,
    String solutionNotes = '',
    List<String> photoPaths = const [],
    List<BottleneckMilestone> milestones = const [],
    DateTime? now,
  }) async {
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final sortedMilestones = List<BottleneckMilestone>.from(milestones)
      ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    final item = BottleneckItem(
      id: _uuid.v4(),
      habitId: habitId,
      title: title.trim(),
      solutionNotes: solutionNotes.trim(),
      photoPaths: photoPaths,
      milestones: sortedMilestones,
      isOvercome: false,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );
    await setSetting(
      '$_bottleneckPrefix$habitId:${item.id}',
      item.toJsonString(),
    );
    // If this chat has no default bottleneck chosen yet, automatically make the
    // newly created bottleneck the default so the user doesn't have to pick it.
    final existingDefault = await getLastSelectedBottleneckId(habitId);
    if (existingDefault == null) {
      await setLastSelectedBottleneckId(habitId, item.id);
    }
    return item;
  }

  /// Inserts or updates a bottleneck received from remote cloud sync using its
  /// exact remote [id] so repeated syncs remain strictly idempotent.
  Future<BottleneckItem> upsertRemoteBottleneck({
    required String id,
    required String habitId,
    required String title,
    String solutionNotes = '',
    bool isOvercome = false,
    bool isArchived = false,
    bool setAsDefault = false,
    int? createdAtMs,
  }) async {
    final nowMs = createdAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final existing = await getBottleneckById(habitId, id);
    final item = existing != null
        ? existing.copyWith(
            title: title.trim().isEmpty ? existing.title : title.trim(),
            solutionNotes: solutionNotes.trim(),
            isOvercome: isOvercome,
            isArchived: isArchived,
            updatedAtMs: nowMs,
            overcomeAtMs: isOvercome ? (existing.overcomeAtMs ?? nowMs) : null,
            archivedAtMs: isArchived ? (existing.archivedAtMs ?? nowMs) : null,
            clearOvercomeAt: !isOvercome,
            clearArchivedAt: !isArchived,
          )
        : BottleneckItem(
            id: id,
            habitId: habitId,
            title: title.trim(),
            solutionNotes: solutionNotes.trim(),
            isOvercome: isOvercome,
            isArchived: isArchived,
            createdAtMs: nowMs,
            updatedAtMs: nowMs,
            overcomeAtMs: isOvercome ? nowMs : null,
            archivedAtMs: isArchived ? nowMs : null,
          );
    await setSetting(
      '$_bottleneckPrefix$habitId:${item.id}',
      item.toJsonString(),
    );
    if (item.isActive) {
      final existingDefault = await getLastSelectedBottleneckId(habitId);
      if (setAsDefault || existingDefault == null) {
        await setLastSelectedBottleneckId(habitId, item.id);
      }
    } else {
      final rawDefault = await getSetting('$_lastBottleneckPrefix$habitId');
      if (rawDefault == item.id) {
        await setLastSelectedBottleneckId(habitId, null);
      }
      final pinned = await getPinnedBottleneckId(habitId);
      if (pinned == item.id) {
        await setPinnedBottleneckId(habitId, null);
      }
    }
    return item;
  }

  static const String _pinnedBottleneckPrefix = 'pinned_bn:';

  Future<String?> getPinnedBottleneckId(String habitId) async {
    final id = await getSetting('$_pinnedBottleneckPrefix$habitId');
    if (id == null || id.isEmpty) return null;
    return id;
  }

  Future<void> setPinnedBottleneckId(
    String habitId,
    String? bottleneckId,
  ) async {
    if (bottleneckId == null || bottleneckId.isEmpty) {
      await deleteSetting('$_pinnedBottleneckPrefix$habitId');
    } else {
      await setSetting('$_pinnedBottleneckPrefix$habitId', bottleneckId);
    }
  }

  Future<BottleneckItem?> updateBottleneck({
    required String habitId,
    required String bottleneckId,
    String? title,
    String? solutionNotes,
    List<String>? photoPaths,
    List<BottleneckMilestone>? milestones,
    bool? isOvercome,
    bool? isArchived,
    DateTime? now,
  }) async {
    final existing = await getBottleneckById(habitId, bottleneckId);
    if (existing == null) return null;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final nextTitle = title != null ? title.trim() : existing.title;
    final nextNotes =
        solutionNotes != null ? solutionNotes.trim() : existing.solutionNotes;
    final nextPhotos = photoPaths ?? existing.photoPaths;
    final nextOvercome = isOvercome ?? existing.isOvercome;
    final nextArchived = isArchived ?? existing.isArchived;
    final nextMilestones = milestones != null
        ? (List<BottleneckMilestone>.from(milestones)
          ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey)))
        : existing.milestones;
    final deletedMs = Set<String>.from(existing.deletedMilestoneIds);
    if (milestones != null) {
      final keptIds = nextMilestones.map((m) => m.id).toSet();
      for (final oldM in existing.milestones) {
        if (!keptIds.contains(oldM.id)) {
          deletedMs.add(oldM.id);
        }
      }
      for (final id in keptIds) {
        deletedMs.remove(id);
      }
    }
    final titleChanged = nextTitle != existing.title;
    final notesChanged = nextNotes != existing.solutionNotes;
    final photosChanged = photoPaths != null &&
        (nextPhotos.length != existing.photoPaths.length ||
            !nextPhotos.asMap().entries.every(
                  (e) => existing.photoPaths[e.key] == e.value,
                ));
    final statusChanged =
        nextOvercome != existing.isOvercome || nextArchived != existing.isArchived;
    final updated = existing.copyWith(
      title: nextTitle,
      solutionNotes: nextNotes,
      photoPaths: nextPhotos,
      milestones: nextMilestones,
      deletedMilestoneIds: deletedMs.toList(),
      isOvercome: nextOvercome,
      isArchived: nextArchived,
      updatedAtMs: nowMs,
      titleUpdatedAtMs: titleChanged ? nowMs : existing.titleUpdatedAtMs,
      notesUpdatedAtMs: notesChanged ? nowMs : existing.notesUpdatedAtMs,
      photosUpdatedAtMs: photosChanged ? nowMs : existing.photosUpdatedAtMs,
      statusUpdatedAtMs: statusChanged ? nowMs : existing.statusUpdatedAtMs,
      overcomeAtMs: nextOvercome ? (existing.overcomeAtMs ?? nowMs) : null,
      archivedAtMs: nextArchived ? (existing.archivedAtMs ?? nowMs) : null,
      clearOvercomeAt: !nextOvercome,
      clearArchivedAt: !nextArchived,
    );
    await setSetting(
      '$_bottleneckPrefix$habitId:$bottleneckId',
      updated.toJsonString(),
    );
    if (nextOvercome || nextArchived) {
      final rawLastSelected =
          await getSetting('$_lastBottleneckPrefix$habitId');
      if (rawLastSelected == bottleneckId) {
        await setLastSelectedBottleneckId(habitId, null);
      }
      final pinned = await getPinnedBottleneckId(habitId);
      if (pinned == bottleneckId) {
        await setPinnedBottleneckId(habitId, null);
      }
    }
    return updated;
  }

  /// Returns all archived bottlenecks across every chat ordered newest-archived first.
  Future<List<ArchivedBottleneckEntry>> getArchivedBottlenecks() async {
    final topHabits = await getTopLevelHabits();
    final entries = <ArchivedBottleneckEntry>[];
    for (final habit in topHabits) {
      final bottlenecks = await getBottlenecksForHabit(habit.id);
      final archived = bottlenecks.where((b) => b.isArchived).toList();
      if (archived.isEmpty) continue;
      final minutesById = await getBottleneckMinutesForHabit(habit.id);
      for (final bn in archived) {
        entries.add(
          ArchivedBottleneckEntry(
            habit: habit,
            bottleneck: bn,
            dedicatedMinutes: minutesById[bn.id] ?? 0,
          ),
        );
      }
    }
    entries.sort((a, b) {
      final ta = a.bottleneck.archivedAtMs ?? a.bottleneck.updatedAtMs;
      final tb = b.bottleneck.archivedAtMs ?? b.bottleneck.updatedAtMs;
      return tb.compareTo(ta);
    });
    return entries;
  }

  static const String _sharedChatPrefix = 'shared_chat:';

  Future<SharedChatLink?> getSharedChatLink(String habitId) async {
    final raw = await getSetting('$_sharedChatPrefix$habitId');
    return SharedChatLink.tryParse(raw);
  }

  Future<Map<String, SharedChatLink>> getAllSharedChatLinks() async {
    final rows = await (select(settings)
          ..where((t) => t.key.like('$_sharedChatPrefix%')))
        .get();
    final map = <String, SharedChatLink>{};
    for (final row in rows) {
      final habitId = row.key.substring(_sharedChatPrefix.length);
      final parsed = SharedChatLink.tryParse(row.value);
      if (habitId.isNotEmpty && parsed != null) {
        map[habitId] = parsed;
      }
    }
    return map;
  }

  Future<void> saveSharedChatLink(String habitId, SharedChatLink link) async {
    await setSetting('$_sharedChatPrefix$habitId', link.toJsonString());
  }

  Future<void> deleteSharedChatLink(String habitId) async {
    await deleteSetting('$_sharedChatPrefix$habitId');
  }

  Future<String?> findLocalHabitIdForSharedSpace(String spaceId) async {
    final links = await getAllSharedChatLinks();
    for (final entry in links.entries) {
      if (entry.value.spaceId == spaceId) return entry.key;
    }
    return null;
  }

  Future<void> saveBottleneckRaw(BottleneckItem item) async {
    await setSetting(
      '$_bottleneckPrefix${item.habitId}:${item.id}',
      item.toJsonString(),
    );
  }

  Future<void> deleteBottleneck({
    required String habitId,
    required String bottleneckId,
  }) async {
    await deleteSetting('$_bottleneckPrefix$habitId:$bottleneckId');
    final rawLastSelected = await getSetting('$_lastBottleneckPrefix$habitId');
    if (rawLastSelected == bottleneckId) {
      await setLastSelectedBottleneckId(habitId, null);
    }
    final pinned = await getPinnedBottleneckId(habitId);
    if (pinned == bottleneckId) {
      await setPinnedBottleneckId(habitId, null);
    }
  }

  Future<BottleneckItem?> toggleBottleneckMilestone({
    required String habitId,
    required String bottleneckId,
    required String milestoneId,
    required bool completed,
    DateTime? now,
  }) async {
    final existing = await getBottleneckById(habitId, bottleneckId);
    if (existing == null) return null;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final updatedMilestones = existing.milestones.map((m) {
      if (m.id != milestoneId) return m;
      return m.copyWith(
        isCompleted: completed,
        notCompleted: false,
        completedAtMs: completed ? nowMs : null,
        updatedAtMs: nowMs,
        clearCompletedAt: !completed,
      );
    }).toList();
    return updateBottleneck(
      habitId: habitId,
      bottleneckId: bottleneckId,
      milestones: updatedMilestones,
      now: now,
    );
  }

  Future<BottleneckItem?> setBottleneckMilestoneNotCompleted({
    required String habitId,
    required String bottleneckId,
    required String milestoneId,
    required bool notCompleted,
    DateTime? now,
  }) async {
    final existing = await getBottleneckById(habitId, bottleneckId);
    if (existing == null) return null;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final updatedMilestones = existing.milestones.map((m) {
      if (m.id != milestoneId) return m;
      return m.copyWith(
        isCompleted: false,
        notCompleted: notCompleted,
        updatedAtMs: nowMs,
        clearCompletedAt: true,
      );
    }).toList();
    return updateBottleneck(
      habitId: habitId,
      bottleneckId: bottleneckId,
      milestones: updatedMilestones,
      now: now,
    );
  }

  /// Returns all today/overdue milestones across active bottlenecks, INCLUDING
  /// ones completed today (so Today's 3D deck turns them neutral gray in place),
  /// while excluding milestones moved to `notCompleted`.
  Future<List<UpcomingMilestoneEntry>> getTodayMilestones({
    DateTime? now,
  }) async {
    final localNow = (now ?? DateTime.now()).toLocal();
    final todayKey = HabitDateUtils.toLocalDateKey(localNow);
    final topHabits = await getTopLevelHabits();
    final entries = <UpcomingMilestoneEntry>[];

    for (final habit in topHabits) {
      final bottlenecks = await getBottlenecksForHabit(habit.id);
      for (final bn in bottlenecks) {
        if (!bn.isActive) continue;
        for (final m in bn.milestones) {
          if (m.notCompleted || m.dueDateKey.trim().isEmpty) continue;
          final days = m.daysUntilDue(now: localNow);
          if (days > 0) continue;
          if (m.isCompleted) {
            // Keep completed today's deadlines visible on the Today deck (turned gray)
            final completedToday = m.completedAtMs != null &&
                HabitDateUtils.toLocalDateKey(
                      DateTime.fromMillisecondsSinceEpoch(m.completedAtMs!),
                    ) ==
                    todayKey;
            if (!completedToday && days < 0) continue;
          }
          entries.add(
            UpcomingMilestoneEntry(
              habit: habit,
              bottleneck: bn,
              milestone: m,
              daysUntilDue: days,
            ),
          );
        }
      }
    }

    entries.sort((a, b) {
      // Active first, then completed (gray), then due date, then chat order
      if (a.milestone.isCompleted != b.milestone.isCompleted) {
        return a.milestone.isCompleted ? 1 : -1;
      }
      final cmp = a.milestone.dueDateKey.compareTo(b.milestone.dueDateKey);
      if (cmp != 0) return cmp;
      return a.habit.sortOrder.compareTo(b.habit.sortOrder);
    });
    return entries;
  }

  /// Returns all milestones explicitly moved to "Not completed" (left-swiped).
  Future<List<UpcomingMilestoneEntry>> getNotCompletedMilestones({
    DateTime? now,
  }) async {
    final localNow = (now ?? DateTime.now()).toLocal();
    final topHabits = await getTopLevelHabits();
    final entries = <UpcomingMilestoneEntry>[];

    for (final habit in topHabits) {
      final bottlenecks = await getBottlenecksForHabit(habit.id);
      for (final bn in bottlenecks) {
        if (!bn.isActive) continue;
        for (final m in bn.milestones) {
          if (!m.notCompleted || m.isCompleted || m.dueDateKey.trim().isEmpty) {
            continue;
          }
          entries.add(
            UpcomingMilestoneEntry(
              habit: habit,
              bottleneck: bn,
              milestone: m,
              daysUntilDue: m.daysUntilDue(now: localNow),
            ),
          );
        }
      }
    }

    entries.sort((a, b) => a.milestone.dueDateKey.compareTo(b.milestone.dueDateKey));
    return entries;
  }

  /// Returns all uncompleted milestones across all active (non-overcome)
  /// bottlenecks sorted chronologically (overdue first), excluding `notCompleted`.
  Future<List<UpcomingMilestoneEntry>> getUpcomingMilestones({
    DateTime? now,
  }) async {
    final localNow = (now ?? DateTime.now()).toLocal();
    final topHabits = await getTopLevelHabits();
    final entries = <UpcomingMilestoneEntry>[];

    for (final habit in topHabits) {
      final bottlenecks = await getBottlenecksForHabit(habit.id);
      for (final bn in bottlenecks) {
        if (!bn.isActive) continue;
        for (final m in bn.milestones) {
          if (m.isCompleted || m.notCompleted || m.dueDateKey.trim().isEmpty) {
            continue;
          }
          entries.add(
            UpcomingMilestoneEntry(
              habit: habit,
              bottleneck: bn,
              milestone: m,
              daysUntilDue: m.daysUntilDue(now: localNow),
            ),
          );
        }
      }
    }

    entries.sort((a, b) {
      final cmp = a.milestone.dueDateKey.compareTo(b.milestone.dueDateKey);
      if (cmp != 0) return cmp;
      return a.habit.sortOrder.compareTo(b.habit.sortOrder);
    });
    return entries;
  }

  Future<String?> getSessionBottleneckId(String sessionId) async {
    final id = await getSetting('$_sessionBottleneckPrefix$sessionId');
    if (id == null || id.isEmpty) return null;
    return id;
  }

  Future<String?> getSessionBottleneckNote(String sessionId) async {
    final note = await getSetting('$_sessionBottleneckNotePrefix$sessionId');
    if (note == null || note.trim().isEmpty) return null;
    return note.trim();
  }

  /// Saves (or clears, if empty) the note explicitly written on a Tracker focus session.
  /// Preserves the first-written timestamp so Completed entries stay in first-come-first-serve order.
  Future<void> setSessionBottleneckNote(
    String sessionId,
    String note, {
    int? timestampMs,
  }) async {
    final trimmed = note.trim();
    await setSetting('$_sessionBottleneckNotePrefix$sessionId', trimmed);
    if (trimmed.isEmpty) {
      await deleteSetting('$_sessionBottleneckNoteAtPrefix$sessionId');
      return;
    }
    final existingAt =
        await getSetting('$_sessionBottleneckNoteAtPrefix$sessionId');
    if (existingAt == null || existingAt.trim().isEmpty || timestampMs != null) {
      final ts = timestampMs ?? DateTime.now().millisecondsSinceEpoch;
      await setSetting(
        '$_sessionBottleneckNoteAtPrefix$sessionId',
        ts.toString(),
      );
    }
  }

  /// True when the user explicitly wrote/saved a tracker note on [sessionId]
  /// (as opposed to an automatic snapshot of the bottleneck's main notes).
  Future<bool> hasExplicitSessionNote(String sessionId) async {
    final raw = await getSetting('$_sessionBottleneckNoteAtPrefix$sessionId');
    return raw != null && raw.trim().isNotEmpty;
  }

  /// Returns all user-written Tracker block notes logged under [bottleneckId],
  /// ordered chronologically (first come, first serve).
  Future<List<BottleneckCompletedEntry>> getTrackerNotesForBottleneck(
    String habitId,
    String bottleneckId,
  ) async {
    final bn = await getBottleneckById(habitId, bottleneckId);
    if (bn == null) return const [];
    final habitSessions = await getSessionsForHabit(habitId);
    if (habitSessions.isEmpty) return const [];

    final linkRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckPrefix%')))
        .get();
    final linkMap = <String, String>{};
    for (final row in linkRows) {
      final sid = row.key.substring(_sessionBottleneckPrefix.length);
      if (row.value.isNotEmpty) linkMap[sid] = row.value;
    }

    final noteRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckNotePrefix%')))
        .get();
    final noteMap = <String, String>{};
    for (final row in noteRows) {
      final sid = row.key.substring(_sessionBottleneckNotePrefix.length);
      final v = row.value.trim();
      if (v.isNotEmpty) noteMap[sid] = v;
    }

    final noteAtRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckNoteAtPrefix%')))
        .get();
    final noteAtMap = <String, int>{};
    for (final row in noteAtRows) {
      final sid = row.key.substring(_sessionBottleneckNoteAtPrefix.length);
      final parsed = int.tryParse(row.value.trim());
      if (parsed != null && parsed > 0) noteAtMap[sid] = parsed;
    }

    final bnLowerTitle = bn.title.trim().toLowerCase();
    final bnCurrentNotes = bn.solutionNotes.trim();
    final entries = <BottleneckCompletedEntry>[];

    for (final s in habitSessions) {
      final linkedId = linkMap[s.id];
      final matchesBn = linkedId == bottleneckId ||
          (linkedId == null && s.title.trim().toLowerCase() == bnLowerTitle);
      if (!matchesBn) continue;

      final noteText = noteMap[s.id];
      if (noteText == null || noteText.isEmpty) continue;

      final explicitTs = noteAtMap[s.id];
      // Include if explicitly saved in Tracker, OR if pre-existing note differs from auto-snapshot.
      if (explicitTs == null && noteText == bnCurrentNotes) continue;

      entries.add(
        BottleneckCompletedEntry(
          id: 'tracker_${s.id}',
          kind: BottleneckCompletedKind.trackerNote,
          text: noteText,
          timestampMs: explicitTs ?? (s.endedAt ?? s.startedAt),
          durationMinutes: s.totalMinutes > 0 ? s.totalMinutes : null,
        ),
      );
    }

    entries.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return entries;
  }

  /// Resolves only notes explicitly written on focus blocks in [habitId].
  /// Focus blocks have NO note underneath them by default (they never inherit
  /// or fall back to the linked bottleneck's main notes).
  Future<Map<String, String>> getSessionNotesForHabit(String habitId) async {
    final habitSessions = await getSessionsForHabit(habitId);
    if (habitSessions.isEmpty) return const {};

    final bottlenecks = await getBottlenecksForHabit(habitId);
    final bnById = {for (final b in bottlenecks) b.id: b};
    final bnByLowerTitle = {
      for (final b in bottlenecks) b.title.trim().toLowerCase(): b,
    };

    final noteRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckNotePrefix%')))
        .get();
    final savedNotes = <String, String>{};
    for (final row in noteRows) {
      final sid = row.key.substring(_sessionBottleneckNotePrefix.length);
      if (row.value.trim().isNotEmpty) {
        savedNotes[sid] = row.value.trim();
      }
    }

    final noteAtRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckNoteAtPrefix%')))
        .get();
    final explicitTsIds = <String>{};
    for (final row in noteAtRows) {
      final sid = row.key.substring(_sessionBottleneckNoteAtPrefix.length);
      if (row.value.trim().isNotEmpty) explicitTsIds.add(sid);
    }

    final linkRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckPrefix%')))
        .get();
    final linkMap = <String, String>{};
    for (final row in linkRows) {
      final sid = row.key.substring(_sessionBottleneckPrefix.length);
      if (row.value.isNotEmpty) {
        linkMap[sid] = row.value;
      }
    }

    final result = <String, String>{};
    for (final s in habitSessions) {
      final direct = savedNotes[s.id];
      if (direct == null || direct.isEmpty) continue;
      if (explicitTsIds.contains(s.id)) {
        result[s.id] = direct;
        continue;
      }
      // Ignore legacy auto-snapshots that merely duplicated the bottleneck's main notes
      final linkedId = linkMap[s.id];
      final bn = (linkedId != null ? bnById[linkedId] : null) ??
          bnByLowerTitle[s.title.trim().toLowerCase()];
      final bnNotes = bn?.solutionNotes.trim() ?? '';
      if (bnNotes.isNotEmpty && direct == bnNotes) continue;
      result[s.id] = direct;
    }
    return result;
  }

  Future<String?> getLastSelectedBottleneckId(String habitId) async {
    final id = await getSetting('$_lastBottleneckPrefix$habitId');
    if (id == null || id.isEmpty) return null;
    // Validate that the bottleneck still exists and is active
    final b = await getBottleneckById(habitId, id);
    if (b == null || !b.isActive) return null;
    return b.id;
  }

  Future<BottleneckItem?> getDefaultBottleneckForHabit(String habitId) async {
    final id = await getLastSelectedBottleneckId(habitId);
    if (id == null) return null;
    return getBottleneckById(habitId, id);
  }

  Future<void> setLastSelectedBottleneckId(
    String habitId,
    String? bottleneckId,
  ) async {
    if (bottleneckId == null || bottleneckId.isEmpty) {
      await deleteSetting('$_lastBottleneckPrefix$habitId');
    } else {
      await setSetting('$_lastBottleneckPrefix$habitId', bottleneckId);
    }
  }

  /// Computes exact cumulative minutes dedicated to every bottleneck in [habitId]
  /// by joining live `sessions` rows with `session_bottleneck:<sessionId>` links.
  Future<Map<String, int>> getBottleneckMinutesForHabit(String habitId) async {
    final habitSessions = await getSessionsForHabit(habitId);
    if (habitSessions.isEmpty) return const {};

    final linkRows = await (select(settings)
          ..where((t) => t.key.like('$_sessionBottleneckPrefix%')))
        .get();
    final sessionToBottleneck = <String, String>{};
    for (final row in linkRows) {
      final sid = row.key.substring(_sessionBottleneckPrefix.length);
      if (row.value.isNotEmpty) {
        sessionToBottleneck[sid] = row.value;
      }
    }

    final totals = <String, int>{};
    for (final s in habitSessions) {
      final bId = sessionToBottleneck[s.id];
      if (bId != null) {
        totals[bId] = (totals[bId] ?? 0) + s.totalMinutes;
      }
    }
    return totals;
  }

  Future<int> getTotalMinutesForBottleneck(
    String habitId,
    String bottleneckId,
  ) async {
    final map = await getBottleneckMinutesForHabit(habitId);
    return map[bottleneckId] ?? 0;
  }

  // ---------------------------------------------------------------------------
  // COUNTED HABITS (REPS) & 22:00 DAILY ROLLUP
  // ---------------------------------------------------------------------------

  Future<RepLog> logReps({
    required String habitId,
    required int reps,
    DateTime? now,
  }) async {
    final dt = now ?? DateTime.now();
    final nowMs = dt.millisecondsSinceEpoch;
    final localDate = HabitDateUtils.toLocalDateKey(dt);
    final habit = (await getHabitById(habitId))!;
    final id = _uuid.v4();

    await into(repLogs).insert(
      RepLogsCompanion.insert(
        id: id,
        habitId: habitId,
        parentHabitId: Value(habit.parentId),
        reps: reps,
        loggedAt: nowMs,
        localDate: localDate,
      ),
    );

    return (await (select(repLogs)..where((r) => r.id.equals(id))).getSingle());
  }

  Future<List<RepLog>> getRepLogsForHabitOrGroup(String habitId) async {
    final habit = await getHabitById(habitId);
    if (habit != null && habit.isGroup) {
      return (select(repLogs)
            ..where(
              (r) =>
                  r.parentHabitId.equals(habitId) | r.habitId.equals(habitId),
            )
            ..orderBy([(r) => OrderingTerm.asc(r.loggedAt)]))
          .get();
    }
    return (select(repLogs)
          ..where((r) => r.habitId.equals(habitId))
          ..orderBy([(r) => OrderingTerm.asc(r.loggedAt)]))
        .get();
  }

  Stream<List<RepLog>> watchRepLogsForHabitOrGroup(String habitId) {
    return (select(repLogs)
          ..where(
            (r) => r.habitId.equals(habitId) | r.parentHabitId.equals(habitId),
          )
          ..orderBy([(r) => OrderingTerm.asc(r.loggedAt)]))
        .watch();
  }

  /// Prepares or updates idempotent all-day Google Calendar event links per exercise
  /// per date for dates eligible for the 22:00 sync:
  /// - Any past date (< today) that has rep logs not yet reflected in calendar_links
  /// - Today's date if [forceToday] is true or local time is >= 22:00
  Future<List<CalendarLink>> prepareDailyRepSyncLinks({
    DateTime? now,
    bool forceToday = false,
  }) async {
    final current = (now ?? DateTime.now()).toLocal();
    final todayKey = HabitDateUtils.toLocalDateKey(current);
    final includeToday = forceToday || current.hour >= 22;

    final allLogs = await (select(repLogs)
          ..orderBy([(r) => OrderingTerm.asc(r.loggedAt)]))
        .get();

    // Group by (habitId, localDate)
    final grouped = <String, List<RepLog>>{};
    for (final log in allLogs) {
      final isPastDate = log.localDate.compareTo(todayKey) < 0;
      final isEligibleToday = includeToday && log.localDate == todayKey;
      if (!isPastDate && !isEligibleToday) continue;

      final key = '${log.habitId}:${log.localDate}';
      grouped.putIfAbsent(key, () => []).add(log);
    }

    final touchedLinks = <CalendarLink>[];
    final habitsById = {for (final h in await getAllHabits()) h.id: h};

    for (final entry in grouped.entries) {
      final logs = entry.value;
      if (logs.isEmpty) continue;
      final sample = logs.first;
      final habit = habitsById[sample.habitId];
      if (habit == null) continue;
      final parentHabit =
          habit.parentId != null ? habitsById[habit.parentId!] : null;
      final colorId = parentHabit?.calendarColorId ?? habit.calendarColorId;

      final totalSets = logs.length;
      final totalReps = logs.fold<int>(0, (sum, l) => sum + l.reps);
      final title = '${habit.name}: $totalReps reps';

      final setLines = logs.map((l) {
        final t = HabitDateUtils.formatTimeShort(
          DateTime.fromMillisecondsSinceEpoch(l.loggedAt),
        );
        return '- $t: ${l.reps} reps';
      }).join('\n');

      final description = 'Exercise: ${habit.name}\n'
          'Date: ${sample.localDate}\n'
          'Sets:\n$setLines\n'
          'Total sets: $totalSets\n'
          'Total reps: $totalReps';

      final payload = {
        'title': title,
        'description': description,
        'localDate': sample.localDate,
        'colorId': colorId,
        'isAllDay': true,
        'totalSets': totalSets,
        'totalReps': totalReps,
      };
      final payloadStr = jsonEncode(payload);
      final linkId = 'rep_daily:${sample.habitId}:${sample.localDate}';

      final existing = await (select(calendarLinks)
            ..where((c) => c.id.equals(linkId)))
          .getSingleOrNull();

      if (existing == null) {
        await into(calendarLinks).insert(
          CalendarLinksCompanion.insert(
            id: linkId,
            entityType: 'counted_daily',
            entityId: '${sample.habitId}:${sample.localDate}',
            habitId: sample.habitId,
            localDate: sample.localDate,
            syncStatus: 'pending_create',
            payloadJson: payloadStr,
            updatedAt: current.millisecondsSinceEpoch,
          ),
        );
        final created = await (select(calendarLinks)
              ..where((c) => c.id.equals(linkId)))
            .getSingle();
        touchedLinks.add(created);
      } else if (existing.payloadJson != payloadStr) {
        final nextStatus = existing.googleEventId != null
            ? 'pending_update'
            : 'pending_create';
        await (update(calendarLinks)..where((c) => c.id.equals(linkId))).write(
          CalendarLinksCompanion(
            payloadJson: Value(payloadStr),
            syncStatus: Value(nextStatus),
            updatedAt: Value(current.millisecondsSinceEpoch),
          ),
        );
        final updated = await (select(calendarLinks)
              ..where((c) => c.id.equals(linkId)))
            .getSingle();
        touchedLinks.add(updated);
      } else if (existing.syncStatus != 'synced') {
        touchedLinks.add(existing);
      }
    }

    return touchedLinks;
  }

  // ---------------------------------------------------------------------------
  // CALENDAR LINKS QUEUE
  // ---------------------------------------------------------------------------

  Future<List<CalendarLink>> getPendingCalendarLinks() {
    return (select(calendarLinks)
          ..where((c) => c.syncStatus.isNotIn(const ['synced']))
          ..orderBy([(c) => OrderingTerm.asc(c.updatedAt)]))
        .get();
  }

  Future<List<CalendarLink>> getAllCalendarLinks() {
    return (select(calendarLinks)
          ..orderBy([(c) => OrderingTerm.asc(c.updatedAt)]))
        .get();
  }

  Future<CalendarLink?> getCalendarLinkById(String id) {
    return (select(calendarLinks)..where((c) => c.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> markCalendarLinkSynced({
    required String linkId,
    required String googleEventId,
    required String calendarId,
    DateTime? now,
  }) async {
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final link = await getCalendarLinkById(linkId);
    await (update(calendarLinks)..where((c) => c.id.equals(linkId))).write(
      CalendarLinksCompanion(
        googleEventId: Value(googleEventId),
        calendarId: Value(calendarId),
        syncStatus: const Value('synced'),
        lastSyncedAt: Value(nowMs),
        lastError: const Value(null),
        updatedAt: Value(nowMs),
      ),
    );
    if (link != null && link.entityType == 'timed_session') {
      await (update(sessions)..where((s) => s.id.equals(link.entityId))).write(
        SessionsCompanion(calendarEventId: Value(googleEventId)),
      );
    }
  }

  Future<void> markCalendarLinkFailed({
    required String linkId,
    required String error,
    DateTime? now,
  }) async {
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final existing = await getCalendarLinkById(linkId);
    final nextRetries = (existing?.retryCount ?? 0) + 1;
    await (update(calendarLinks)..where((c) => c.id.equals(linkId))).write(
      CalendarLinksCompanion(
        lastError: Value(error),
        retryCount: Value(nextRetries),
        syncStatus: nextRetries >= 5
            ? const Value('failed')
            : const Value.absent(),
        updatedAt: Value(nowMs),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STATS (DAILY, WEEKLY, MONTHLY, STREAKS)
  // ---------------------------------------------------------------------------

  Future<HabitStatsSummary> computeHabitStats(
    String habitId, {
    int? targetYear,
    int? targetMonth,
    int weekOffset = 0,
    DateTime? now,
  }) async {
    final current = (now ?? DateTime.now()).toLocal();
    final todayKey = HabitDateUtils.toLocalDateKey(current);
    final year = targetYear ?? current.year;
    final month = targetMonth ?? current.month;
    final monthPrefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';

    final habit = (await getHabitById(habitId))!;
    final isTimed = habit.type == 'timed';
    final weekReferenceDate = DateTime(
      current.year,
      current.month,
      current.day + (weekOffset * 7),
    );
    final weekKeys =
        HabitDateUtils.currentWeekDateKeys(referenceDate: weekReferenceDate);
    final weeklyMap = {for (final k in weekKeys) k: 0};
    final showedUpDates = <String>{};

    int todaySessionsOrSets = 0;
    int todayTotal = 0;
    int monthlyTotal = 0;
    final totalsByMonthKey = <String, int>{};
    final totalsByDateKey = <String, int>{};

    if (isTimed) {
      final blocks = await (select(sessionBlocks)
            ..where((b) => b.habitId.equals(habitId)))
          .get();
      final habitSessions = await (select(sessions)
            ..where((s) => s.habitId.equals(habitId)))
          .get();

      todaySessionsOrSets = habitSessions
          .where((s) =>
              s.localDate == todayKey &&
              (s.totalMinutes > 0 || !s.isStopwatch))
          .length;

      for (final b in blocks) {
        if (b.durationMinutes > 0 || b.completedAt != null) {
          showedUpDates.add(b.localDate);
        }
        if (b.localDate == todayKey) {
          todayTotal += b.durationMinutes;
        }
        if (weeklyMap.containsKey(b.localDate)) {
          weeklyMap[b.localDate] =
              (weeklyMap[b.localDate] ?? 0) + b.durationMinutes;
        }
        if (b.localDate.startsWith(monthPrefix)) {
          monthlyTotal += b.durationMinutes;
        }
        if (b.localDate.length >= 7) {
          final mk = b.localDate.substring(0, 7);
          totalsByMonthKey[mk] = (totalsByMonthKey[mk] ?? 0) + b.durationMinutes;
        }
        totalsByDateKey[b.localDate] =
            (totalsByDateKey[b.localDate] ?? 0) + b.durationMinutes;
      }
    } else {
      final logs = await getRepLogsForHabitOrGroup(habitId);
      for (final l in logs) {
        if (l.reps > 0) {
          showedUpDates.add(l.localDate);
        }
        if (l.localDate == todayKey) {
          todaySessionsOrSets++;
          todayTotal += l.reps;
        }
        if (weeklyMap.containsKey(l.localDate)) {
          weeklyMap[l.localDate] = (weeklyMap[l.localDate] ?? 0) + l.reps;
        }
        if (l.localDate.startsWith(monthPrefix)) {
          monthlyTotal += l.reps;
        }
        if (l.localDate.length >= 7) {
          final mk = l.localDate.substring(0, 7);
          totalsByMonthKey[mk] = (totalsByMonthKey[mk] ?? 0) + l.reps;
        }
        totalsByDateKey[l.localDate] =
            (totalsByDateKey[l.localDate] ?? 0) + l.reps;
      }
    }

    // Effective start date for this habit: earliest of its creation date and any logged date.
    // Prevents days before the user started using the app (or before a new habit like Gym
    // was created) from diluting weekly or monthly averages.
    String effectiveStartKey = habit.createdAt > 0
        ? HabitDateUtils.toLocalDateKey(
            DateTime.fromMillisecondsSinceEpoch(habit.createdAt),
          )
        : todayKey;
    for (final dateKey in showedUpDates) {
      if (dateKey.compareTo(effectiveStartKey) < 0) {
        effectiveStartKey = dateKey;
      }
    }

    final weeklyTotal = weeklyMap.values.fold<int>(0, (sum, v) => sum + v);
    final weeklyElapsedDays = weekKeys
        .where(
          (k) =>
              k.compareTo(effectiveStartKey) >= 0 &&
              k.compareTo(todayKey) <= 0,
        )
        .length;
    final weeklyAverage =
        weeklyElapsedDays > 0 ? weeklyTotal / weeklyElapsedDays : 0.0;

    int countElapsedDaysInMonth(int y, int m) {
      final totalDays = HabitDateUtils.daysInMonth(y, m);
      int count = 0;
      for (int day = 1; day <= totalDays; day++) {
        final key =
            '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
        if (key.compareTo(effectiveStartKey) >= 0 &&
            key.compareTo(todayKey) <= 0) {
          count++;
        }
      }
      return count;
    }

    final monthlyElapsedDays = countElapsedDaysInMonth(year, month);
    final monthlyAverage =
        monthlyElapsedDays > 0 ? monthlyTotal / monthlyElapsedDays : 0.0;

    // Build month-by-month progression from effectiveStartKey's month through current month (last 12 months max)
    const shortMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final startParts = effectiveStartKey.split('-');
    int curY = int.tryParse(startParts[0]) ?? current.year;
    int curM = int.tryParse(startParts[1]) ?? current.month;
    final progressionPoints = <MonthlyProgressionPoint>[];
    int cumulativeTotal = 0;
    int cumulativeElapsedDays = 0;

    while (curY < current.year || (curY == current.year && curM <= current.month)) {
      final mk =
          '${curY.toString().padLeft(4, '0')}-${curM.toString().padLeft(2, '0')}';
      final mTotal = totalsByMonthKey[mk] ?? 0;
      final mElapsed = countElapsedDaysInMonth(curY, curM);
      cumulativeTotal += mTotal;
      cumulativeElapsedDays += mElapsed;
      progressionPoints.add(
        MonthlyProgressionPoint(
          year: curY,
          month: curM,
          label: shortMonths[curM - 1],
          totalMinutesOrReps: mTotal,
          elapsedDays: mElapsed,
          average: mElapsed > 0 ? mTotal / mElapsed : 0.0,
          cumulativeAverage: cumulativeElapsedDays > 0
              ? cumulativeTotal / cumulativeElapsedDays
              : 0.0,
        ),
      );
      curM++;
      if (curM > 12) {
        curM = 1;
        curY++;
      }
    }
    final allTimeAverage = cumulativeElapsedDays > 0
        ? cumulativeTotal / cumulativeElapsedDays
        : 0.0;
    final cappedProgression = progressionPoints.length > 12
        ? progressionPoints.sublist(progressionPoints.length - 12)
        : progressionPoints;

    // Build week-by-week cumulative all-time progression from effectiveStartKey
    // through todayKey so every single week's ups and downs are plotted.
    final weeklyProgressionPoints = <WeeklyProgressionPoint>[];
    final startYear = int.tryParse(startParts[0]) ?? current.year;
    final startMonth = int.tryParse(startParts[1]) ?? current.month;
    final startDay = startParts.length >= 3
        ? (int.tryParse(startParts[2]) ?? current.day)
        : current.day;
    final startDate = DateTime(startYear, startMonth, startDay);
    final endDate = DateTime(current.year, current.month, current.day);

    if (!startDate.isAfter(endDate)) {
      DateTime weekMonday = DateTime(
        startDate.year,
        startDate.month,
        startDate.day - (startDate.weekday - 1),
      );
      final endWeekMonday = DateTime(
        endDate.year,
        endDate.month,
        endDate.day - (endDate.weekday - 1),
      );
      int weeklyCumTotal = 0;
      int weeklyCumElapsed = 0;

      while (!weekMonday.isAfter(endWeekMonday)) {
        int wTotal = 0;
        int wElapsed = 0;
        DateTime? firstActiveDate;
        String? firstActiveKey;
        String? lastActiveKey;

        for (int offset = 0; offset < 7; offset++) {
          final day = DateTime(
            weekMonday.year,
            weekMonday.month,
            weekMonday.day + offset,
          );
          final dk = HabitDateUtils.toLocalDateKey(day);
          if (dk.compareTo(effectiveStartKey) >= 0 &&
              dk.compareTo(todayKey) <= 0) {
            firstActiveDate ??= day;
            firstActiveKey ??= dk;
            lastActiveKey = dk;
            wElapsed++;
            wTotal += totalsByDateKey[dk] ?? 0;
          }
        }

        if (wElapsed > 0 && firstActiveDate != null) {
          weeklyCumTotal += wTotal;
          weeklyCumElapsed += wElapsed;
          weeklyProgressionPoints.add(
            WeeklyProgressionPoint(
              weekStartKey: firstActiveKey!,
              weekEndKey: lastActiveKey!,
              label:
                  '${shortMonths[firstActiveDate.month - 1]} ${firstActiveDate.day}',
              totalMinutesOrReps: wTotal,
              elapsedDays: wElapsed,
              weekAverage: wTotal / wElapsed,
              cumulativeAverage: weeklyCumTotal / weeklyCumElapsed,
            ),
          );
        }

        weekMonday = DateTime(
          weekMonday.year,
          weekMonday.month,
          weekMonday.day + 7,
        );
      }
    }

    final daysShowedUpInMonth =
        showedUpDates.where((d) => d.startsWith(monthPrefix)).length;
    final streaks =
        HabitDateUtils.computeStreaks(showedUpDates, now: current);

    return HabitStatsSummary(
      habitId: habitId,
      isTimed: isTimed,
      todaySessionsOrSets: todaySessionsOrSets,
      todayTotalMinutesOrReps: todayTotal,
      weeklyTotalsByDate: weeklyMap,
      weeklyTotalMinutesOrReps: weeklyTotal,
      weeklyElapsedDays: weeklyElapsedDays,
      weeklyAverage: weeklyAverage,
      showedUpDates: showedUpDates,
      daysShowedUpInMonth: daysShowedUpInMonth,
      monthlyTotalMinutesOrReps: monthlyTotal,
      monthlyElapsedDays: monthlyElapsedDays,
      monthlyAverage: monthlyAverage,
      allTimeTotalMinutesOrReps: cumulativeTotal,
      allTimeElapsedDays: cumulativeElapsedDays,
      allTimeAverage: allTimeAverage,
      monthlyProgression: cappedProgression,
      weeklyAllTimeProgression: weeklyProgressionPoints,
      currentStreak: streaks.currentStreak,
      longestStreak: streaks.longestStreak,
    );
  }
}

class DatabaseDowngradeException implements Exception {
  final int databaseVersion;
  final int appVersion;

  const DatabaseDowngradeException({
    required this.databaseVersion,
    required this.appVersion,
  });

  @override
  String toString() =>
      'Database schemaVersion ($databaseVersion) is newer than app schemaVersion ($appVersion). '
      'Please install the newer version of Habit Chats.';
}

class MigrationFailedException implements Exception {
  final int fromVersion;
  final int toVersion;
  final Object cause;
  final String? backupFilePath;

  const MigrationFailedException({
    required this.fromVersion,
    required this.toVersion,
    required this.cause,
    this.backupFilePath,
  });

  @override
  String toString() =>
      'Migration from v$fromVersion to v$toVersion failed: $cause';
}

class UpcomingMilestoneEntry {
  final Habit habit;
  final BottleneckItem bottleneck;
  final BottleneckMilestone milestone;
  final int daysUntilDue;

  const UpcomingMilestoneEntry({
    required this.habit,
    required this.bottleneck,
    required this.milestone,
    required this.daysUntilDue,
  });
}

class ArchivedBottleneckEntry {
  final Habit habit;
  final BottleneckItem bottleneck;
  final int dedicatedMinutes;

  const ArchivedBottleneckEntry({
    required this.habit,
    required this.bottleneck,
    required this.dedicatedMinutes,
  });
}
