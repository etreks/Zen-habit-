import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';

import 'generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('Drift Step-by-Step Schema Migrations (SchemaVerifier)', () {
    test('Upgrade v1 -> v2 preserves all rows, totals, and monthly view', () async {
      final schema = await verifier.schemaAt(1);

      // Populate v1 database with real rows using a v1 AppDatabase instance
      final dbV1 = AppDatabase(
        NativeDatabase.opened(
          schema.rawDatabase,
          closeUnderlyingOnClose: false,
        ),
        targetSchemaVersion: 1,
      );
      await dbV1.seedDefaultHabitsIfNeeded();

      // Customize Study habit name & color to verify upgrades never overwrite user edits
      await dbV1.updateHabitDetails(
        id: DefaultHabits.deepWorkId,
        name: 'Deep Study',
        calendarColorId: '3',
      );

      final day1 = DateTime(2026, 11, 10, 9, 0);
      final day2 = DateTime(2026, 11, 11, 14, 30);

      final s1 = await dbV1.startTimedSession(
        habitId: DefaultHabits.deepWorkId,
        title: 'Algorithms Practice',
        durationMinutes: 20,
        isStopwatch: false,
        now: day1,
      );
      await dbV1.closeSession(s1.id);

      final s2 = await dbV1.startTimedSession(
        habitId: DefaultHabits.deepWorkId,
        title: 'Systems Paper',
        durationMinutes: 30,
        isStopwatch: false,
        now: day2,
      );
      await dbV1.closeSession(s2.id);

      // Log Gym sessions on day1 and day2
      final g1 = await dbV1.startTimedSession(
        habitId: DefaultHabits.workoutId,
        title: 'Gym Session',
        durationMinutes: 90,
        isStopwatch: false,
        now: day1,
      );
      await dbV1.closeSession(g1.id);
      final g2 = await dbV1.startTimedSession(
        habitId: DefaultHabits.workoutId,
        title: 'Gym Session',
        durationMinutes: 90,
        isStopwatch: false,
        now: day2,
      );
      await dbV1.closeSession(g2.id);

      final statsBeforeStudy = await dbV1.computeHabitStats(
        DefaultHabits.deepWorkId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      final statsBeforeGym = await dbV1.computeHabitStats(
        DefaultHabits.workoutId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      await dbV1.close();

      // Now open a fresh connection as v2 and run SchemaVerifier migration & validation
      final dbV2 = AppDatabase(schema.newConnection(), targetSchemaVersion: 2);
      await verifier.migrateAndValidate(dbV2, 2);

      // Verify all rows survived
      final studyHabitAfter = await dbV2.getHabitById(DefaultHabits.deepWorkId);
      expect(studyHabitAfter!.name, 'Deep Study');
      expect(studyHabitAfter.calendarColorId, '3');

      final sessionsAfter =
          await dbV2.getSessionsForHabit(DefaultHabits.deepWorkId);
      expect(sessionsAfter.map((e) => e.id).toList(), [s1.id, s2.id]);

      final gymAfter = await dbV2.getSessionsForHabit(DefaultHabits.workoutId);
      expect(gymAfter.map((e) => e.id).toList(), [g1.id, g2.id]);

      // Verify totals and monthly view are identical after migration
      final statsAfterStudy = await dbV2.computeHabitStats(
        DefaultHabits.deepWorkId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      expect(
        statsAfterStudy.todayTotalMinutesOrReps,
        statsBeforeStudy.todayTotalMinutesOrReps,
      );
      expect(statsAfterStudy.showedUpDates, statsBeforeStudy.showedUpDates);
      expect(
        statsAfterStudy.daysShowedUpInMonth,
        statsBeforeStudy.daysShowedUpInMonth,
      );
      expect(statsAfterStudy.currentStreak, statsBeforeStudy.currentStreak);
      expect(statsAfterStudy.longestStreak, statsBeforeStudy.longestStreak);

      final statsAfterGym = await dbV2.computeHabitStats(
        DefaultHabits.workoutId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      expect(
        statsAfterGym.todayTotalMinutesOrReps,
        statsBeforeGym.todayTotalMinutesOrReps,
      );
      expect(statsAfterGym.showedUpDates, statsBeforeGym.showedUpDates);
      expect(
        statsAfterGym.daysShowedUpInMonth,
        statsBeforeGym.daysShowedUpInMonth,
      );

      await dbV2.close();
    });

    test('Upgrade v2 -> v3 preserves all rows, totals, and monthly view', () async {
      final schema = await verifier.schemaAt(2);

      final dbV2 = AppDatabase(
        NativeDatabase.opened(
          schema.rawDatabase,
          closeUnderlyingOnClose: false,
        ),
        targetSchemaVersion: 2,
      );
      await dbV2.seedDefaultHabitsIfNeeded();

      final day1 = DateTime(2026, 11, 15, 10, 0);
      final day2 = DateTime(2026, 11, 16, 18, 0);

      final readingSession = await dbV2.startTimedSession(
        habitId: DefaultHabits.readingId,
        title: 'Dune',
        durationMinutes: 40,
        isStopwatch: false,
        now: day1,
      );
      await dbV2.closeSession(readingSession.id);

      final gym1 = await dbV2.startTimedSession(
        habitId: DefaultHabits.workoutId,
        title: 'Gym Session',
        durationMinutes: 90,
        isStopwatch: false,
        now: day1,
      );
      await dbV2.closeSession(gym1.id);
      final gym2 = await dbV2.startTimedSession(
        habitId: DefaultHabits.workoutId,
        title: 'Gym Session',
        durationMinutes: 90,
        isStopwatch: false,
        now: day2,
      );
      await dbV2.closeSession(gym2.id);

      final statsBeforeReading = await dbV2.computeHabitStats(
        DefaultHabits.readingId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      final statsBeforeGym = await dbV2.computeHabitStats(
        DefaultHabits.workoutId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      final linksBefore = await dbV2.getAllCalendarLinks();
      await dbV2.close();

      // Upgrade v2 -> v3 and validate schema
      final dbV3 = AppDatabase(schema.newConnection(), targetSchemaVersion: 3);
      await verifier.migrateAndValidate(dbV3, 3);

      final linksAfter = await dbV3.getAllCalendarLinks();
      expect(
        linksAfter.map((l) => l.id).toList(),
        linksBefore.map((l) => l.id).toList(),
      );
      for (final link in linksAfter) {
        expect(link.retryCount, 0);
      }

      final statsAfterReading = await dbV3.computeHabitStats(
        DefaultHabits.readingId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      expect(statsAfterReading.showedUpDates, statsBeforeReading.showedUpDates);
      expect(
        statsAfterReading.daysShowedUpInMonth,
        statsBeforeReading.daysShowedUpInMonth,
      );

      final statsAfterGym = await dbV3.computeHabitStats(
        DefaultHabits.workoutId,
        targetYear: 2026,
        targetMonth: 11,
        now: day2,
      );
      expect(
        statsAfterGym.todayTotalMinutesOrReps,
        statsBeforeGym.todayTotalMinutesOrReps,
      );
      expect(statsAfterGym.showedUpDates, statsBeforeGym.showedUpDates);
      expect(statsAfterGym.currentStreak, 2);
      expect(statsAfterGym.longestStreak, 2);

      await dbV3.close();
    });

    test('Multi-step upgrade v1 -> v3 runs stepByStep cleanly', () async {
      final schema = await verifier.schemaAt(1);

      final dbV1 = AppDatabase(
        NativeDatabase.opened(
          schema.rawDatabase,
          closeUnderlyingOnClose: false,
        ),
        targetSchemaVersion: 1,
      );
      await dbV1.seedDefaultHabitsIfNeeded();
      final now = DateTime(2026, 11, 17, 9, 0);
      final s = await dbV1.startTimedSession(
        habitId: DefaultHabits.deepWorkId,
        title: 'Calculus',
        durationMinutes: 10,
        isStopwatch: false,
        now: now,
      );
      await dbV1.startTimedSession(
        habitId: DefaultHabits.workoutId,
        title: 'Gym Session',
        durationMinutes: 90,
        isStopwatch: false,
        now: now,
      );
      await dbV1.close();

      final dbV3 = AppDatabase(schema.newConnection(), targetSchemaVersion: 3);
      await verifier.migrateAndValidate(dbV3, 3);

      final sessions = await dbV3.getSessionsForHabit(DefaultHabits.deepWorkId);
      expect(sessions.single.id, s.id);
      expect(sessions.single.title, 'Calculus');
      await dbV3.close();
    });
  });
}
