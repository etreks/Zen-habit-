import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/services/app_update_service.dart';
import 'package:habit_chats/data/services/export_import_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeCalendarGateway implements CalendarRemoteGateway {
  bool authenticated = true;
  String email = 'friend@example.com';
  int _nextCalId = 1;
  int _nextEventId = 100;

  final List<RemoteCalendarInfo> calendars = [];
  final Map<String, CalendarEventSpec> eventsById = {};

  @override
  Future<bool> get isAuthenticated async => authenticated;

  @override
  Future<String?> get signedInEmail async => authenticated ? email : null;

  @override
  Future<String?> signInInteractive() async {
    authenticated = true;
    return email;
  }

  @override
  Future<bool> trySilentSignIn() async => authenticated;

  @override
  Future<void> signOut() async {
    authenticated = false;
  }

  @override
  Future<List<RemoteCalendarInfo>> listCalendars() async {
    return List.unmodifiable(calendars);
  }

  @override
  Future<RemoteCalendarInfo> createCalendar(String summary) async {
    final cal = RemoteCalendarInfo(
      id: 'cal_${_nextCalId++}',
      summary: summary,
    );
    calendars.add(cal);
    return cal;
  }

  @override
  Future<String> createEvent(
    String calendarId,
    CalendarEventSpec spec,
  ) async {
    final id = 'evt_${_nextEventId++}';
    eventsById[id] = spec;
    return id;
  }

  @override
  Future<void> updateEvent(
    String calendarId,
    String eventId,
    CalendarEventSpec spec,
  ) async {
    eventsById[eventId] = spec;
  }

  @override
  Future<void> deleteEvent(String calendarId, String eventId) async {
    eventsById.remove(eventId);
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Zen (Generalized) — Core Acceptance Tests', () {
    test(
      '1. Fresh DB seeds 4 universal starter chats and never re-adds deleted ones',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.seedDefaultHabitsIfNeeded();

        final initial = await db.getTopLevelHabits();
        expect(initial.map((h) => h.name).toList(), [
          'Deep Work',
          'Workout',
          'Build',
          'Reading',
        ]);

        // Delete one starter chat and re-call seed -> must NOT resurrect it
        await db.deleteCustomHabit(DefaultHabits.workoutId);
        await db.seedDefaultHabitsIfNeeded();
        final afterDelete = await db.getTopLevelHabits();
        expect(afterDelete.map((h) => h.name).toList(), [
          'Deep Work',
          'Build',
          'Reading',
        ]);

        await db.close();
      },
    );

    test(
      '2. Custom chat creation, editing, single-fixed-block timer, and cascading delete',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.seedDefaultHabitsIfNeeded();

        final piano = await db.createCustomHabit(
          name: 'Piano',
          calendarColorId: '6',
          goal: 45,
          presets: DefaultHabits.presetsForStyle(
            ChatTimerStyle.fixed,
            goal: 45,
          ),
        );
        expect(piano.name, 'Piano');
        expect(piano.goal, 45);
        expect(
          DefaultHabits.isSingleFixedBlock(
            DefaultHabits.decodePresets(piano.presetsJson),
          ),
          isTrue,
        );

        // Start a 45m fixed block -> completes directly without awaiting_keep_going
        final startTime = DateTime(2026, 12, 19, 10, 0);
        final session = await db.startTimedSession(
          habitId: piano.id,
          title: 'Chopin Nocturne',
          durationMinutes: 45,
          isStopwatch: false,
          now: startTime,
        );
        await db.reconcileExpiredTimedSessions(
          now: startTime.add(const Duration(minutes: 45, seconds: 5)),
        );
        final updated = (await db.getSessionsForHabit(piano.id)).single;
        expect(updated.id, session.id);
        expect(updated.status, 'completed');

        // Delete custom chat -> cascades sessions & bottlenecks cleanly
        await db.createBottleneck(
          habitId: piano.id,
          title: 'Left hand arpeggios',
        );
        await db.deleteCustomHabit(piano.id);
        expect(await db.getHabitById(piano.id), isNull);
        expect(await db.getSessionsForHabit(piano.id), isEmpty);
        expect(await db.getBottlenecksForHabit(piano.id), isEmpty);

        await db.close();
      },
    );

    test(
      '3. Flexible timed session + Keep Going extends session and Calendar event',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.seedDefaultHabitsIfNeeded();
        final gateway = FakeCalendarGateway();
        final calService = GoogleCalendarService(db: db, gateway: gateway);

        final startTime = DateTime(2026, 12, 19, 9, 0);
        final session = await db.startTimedSession(
          habitId: DefaultHabits.deepWorkId,
          title: 'System Design',
          durationMinutes: 20,
          isStopwatch: false,
          now: startTime,
        );
        await calService.syncAll(now: startTime);
        expect(gateway.eventsById.length, 1);
        expect(gateway.eventsById.values.single.title, 'System Design');

        // Reconcile after 20m -> awaiting_keep_going
        final blockEnd = startTime.add(const Duration(minutes: 20, seconds: 5));
        await db.reconcileExpiredTimedSessions(now: blockEnd);
        final awaiting = (await db.getSessionsForHabit(
          DefaultHabits.deepWorkId,
        ))
            .single;
        expect(awaiting.status, 'awaiting_keep_going');

        // Tap Keep Going +10 within 2 minutes -> extends same event
        final keepRes = await db.keepGoingSession(
          sessionId: session.id,
          additionalMinutes: 10,
          now: blockEnd.add(const Duration(seconds: 20)),
        );
        expect(keepRes.extendedExistingEvent, isTrue);
        expect(keepRes.session.totalMinutes, 30);

        await calService.syncAll(now: blockEnd.add(const Duration(seconds: 25)));
        expect(gateway.eventsById.length, 1);
        final ev = gateway.eventsById.values.single;
        expect(
          ev.endEpochMs! - ev.startEpochMs!,
          const Duration(minutes: 30, seconds: 25).inMilliseconds,
        );

        await db.close();
      },
    );

    test(
      '4. Bottlenecks accumulate time, pin last default, archive Overcome, and survive JSON backup',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.seedDefaultHabitsIfNeeded();

        final bn = await db.createBottleneck(
          habitId: DefaultHabits.readingId,
          title: 'The Design of Everyday Things',
          solutionNotes: 'Read 15 pages before sleep.',
          photoPaths: const ['/tmp/book_note.jpg'],
        );

        final s = await db.startTimedSession(
          habitId: DefaultHabits.readingId,
          title: bn.title,
          durationMinutes: 30,
          isStopwatch: false,
          bottleneckId: bn.id,
        );
        await db.closeSession(s.id);

        expect(
          await db.getLastSelectedBottleneckId(DefaultHabits.readingId),
          bn.id,
        );
        final minsMap =
            await db.getBottleneckMinutesForHabit(DefaultHabits.readingId);
        expect(minsMap[bn.id], 30);

        await db.updateBottleneck(
          habitId: DefaultHabits.readingId,
          bottleneckId: bn.id,
          isOvercome: true,
        );

        // JSON Export -> fresh DB -> Import
        final exported = await ExportImportService.exportToJson(db);
        final db2 = AppDatabase(NativeDatabase.memory());
        await ExportImportService.importFromJson(db2, exported);

        final restoredBns =
            await db2.getBottlenecksForHabit(DefaultHabits.readingId);
        expect(restoredBns.length, 1);
        expect(restoredBns.single.title, 'The Design of Everyday Things');
        expect(restoredBns.single.isOvercome, isTrue);
        expect(restoredBns.single.photoPaths, ['/tmp/book_note.jpg']);

        await db.close();
        await db2.close();
      },
    );

    test(
      '5. All-time weekly progression tracks every week chronologically',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.seedDefaultHabitsIfNeeded();

        final now = DateTime.now();
        final twoWeeksAgo = now.subtract(const Duration(days: 14));
        final oneWeekAgo = now.subtract(const Duration(days: 7));

        final s1 = await db.startTimedSession(
          habitId: DefaultHabits.deepWorkId,
          title: 'Week 1',
          durationMinutes: 60,
          isStopwatch: false,
          now: twoWeeksAgo,
        );
        await db.closeSession(s1.id);

        final s2 = await db.startTimedSession(
          habitId: DefaultHabits.deepWorkId,
          title: 'Week 2',
          durationMinutes: 120,
          isStopwatch: false,
          now: oneWeekAgo,
        );
        await db.closeSession(s2.id);

        final stats = await db.computeHabitStats(DefaultHabits.deepWorkId);
        expect(stats.weeklyAllTimeProgression.length, greaterThanOrEqualTo(3));

        await db.close();
      },
    );

    test(
      '6. Personal Zen JSON import replaces starter chats cleanly and strips personal sync keys',
      () async {
        // Simulate personal Zen DB with ONLY its own chat ("Study"), bottleneck, session, and personal cloud sync token
        final personalDb = AppDatabase(NativeDatabase.memory());
        await personalDb.seedDefaultHabitsIfNeeded();
        for (final h in await personalDb.getTopLevelHabits()) {
          await personalDb.deleteCustomHabit(h.id);
        }
        final study = await personalDb.createCustomHabit(
          name: 'Study',
          calendarColorId: '9',
          goal: 40,
          presets: DefaultHabits.flexiblePresets,
        );
        final bn = await personalDb.createBottleneck(
          habitId: study.id,
          title: 'Deep Learning Exam',
          solutionNotes: 'Past papers',
        );
        final session = await personalDb.startTimedSession(
          habitId: study.id,
          title: bn.title,
          durationMinutes: 45,
          isStopwatch: false,
          bottleneckId: bn.id,
        );
        await personalDb.closeSession(session.id);
        await personalDb.setSetting('zen_cloud_sync_token', 'secret_personal');
        await personalDb.setSetting('google_account_email', 'personal@gmail.com');

        final exported = await ExportImportService.exportToJson(personalDb);

        // Fresh Zen (Generalized) DB already seeded with 4 starter chats
        final genDb = AppDatabase(NativeDatabase.memory());
        await genDb.seedDefaultHabitsIfNeeded();
        expect((await genDb.getTopLevelHabits()).length, 4);

        // Import with replaceExisting + stripPersonalSyncSettings
        await ExportImportService.importFromJson(
          genDb,
          exported,
          replaceExisting: true,
          stripPersonalSyncSettings: true,
        );

        final migratedHabits = await genDb.getTopLevelHabits();
        expect(migratedHabits.map((h) => h.name).toList(), ['Study']);
        expect((await genDb.getSessionsForHabit(study.id)).single.totalMinutes, 45);
        expect(
          (await genDb.getBottlenecksForHabit(study.id)).single.title,
          'Deep Learning Exam',
        );
        expect(await genDb.getSetting('zen_cloud_sync_token'), isNull);
        expect(await genDb.getSetting('google_account_email'), isNull);

        // Ensure starter chats do NOT reappear on re-seed
        await genDb.seedDefaultHabitsIfNeeded();
        expect((await genDb.getTopLevelHabits()).length, 1);

        await personalDb.close();
        await genDb.close();
      },
    );

    test(
      '7. AppUpdateService compares semver & parses GitHub Release APK assets cleanly',
      () async {
        expect(AppUpdateService.compareVersions('1.2.0', '1.1.0'), greaterThan(0));
        expect(AppUpdateService.compareVersions('1.1.0', '1.1.0'), 0);
        expect(AppUpdateService.compareVersions('1.0.9', '1.1.0'), lessThan(0));

        final mockClient = MockClient((req) async {
          if (req.url.host == 'api.github.com') {
            return http.Response(
              jsonEncode({
                'tag_name': 'v1.2.0',
                'body': 'Smoother stats & bug fixes',
                'assets': [
                  {
                    'name': 'Zen(Generalized).apk',
                    'browser_download_url':
                        'https://github.com/etreks/Zen-habit-/releases/download/v1.2.0/Zen(Generalized).apk',
                  }
                ],
              }),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final updater = AppUpdateService(client: mockClient);
        final update = await updater.checkForUpdate(
          installedVersionOverride: '1.1.0',
        );
        expect(update, isNotNull);
        expect(update!.version, '1.2.0');
        expect(update.source, 'github');
        expect(update.downloadUrl, endsWith('.apk'));
      },
    );

    test(
      '8. ZenAccountService auth, two-way merge sync, direct feedback, and per-week Zen Score Wrapped',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.seedDefaultHabitsIfNeeded();
        final piano = await db.createCustomHabit(
          name: 'Piano',
          calendarColorId: '6',
          goal: 30,
          presets: DefaultHabits.flexiblePresets,
        );
        final bnPrev = await db.createBottleneck(
          habitId: DefaultHabits.deepWorkId,
          title: 'System Design',
        );
        final bnCurr = await db.createBottleneck(
          habitId: piano.id,
          title: 'Chopin Nocturne',
        );

        final refNow = DateTime(2026, 12, 28, 18, 0); // Monday
        final prevWeekDt = DateTime(2026, 12, 22, 9, 30); // Previous Tuesday morning
        final currWeekDt = DateTime(2026, 12, 28, 15, 0); // Current Monday afternoon

        final sPrev = await db.startTimedSession(
          habitId: DefaultHabits.deepWorkId,
          title: bnPrev.title,
          durationMinutes: 90,
          isStopwatch: false,
          bottleneckId: bnPrev.id,
          now: prevWeekDt,
        );
        await db.closeSession(sPrev.id);

        final sCurr = await db.startTimedSession(
          habitId: piano.id,
          title: bnCurr.title,
          durationMinutes: 60,
          isStopwatch: false,
          bottleneckId: bnCurr.id,
          now: currWeekDt,
        );
        await db.closeSession(sCurr.id);

        // Per-week Zen Score Wrapped separates each week's graph, #1 bottleneck, and average day
        final history = await WeeklyWrappedService.buildHistory(
          db,
          now: refNow,
        );
        expect(history.weeks.length, 2);

        final week1 = history.weeks[0];
        expect(week1.totalMinutes, 90);
        expect(week1.topBottleneck?.title, 'System Design');
        expect(week1.topBottleneck?.minutes, 90);
        expect(week1.periodAverages.first.id, 'morning');
        expect(week1.periodAverages.first.totalMinutes, 90);

        final week2 = history.weeks[1];
        expect(week2.totalMinutes, 60);
        expect(week2.topBottleneck?.title, 'Chopin Nocturne');
        expect(week2.topBottleneck?.minutes, 60);
        expect(week2.hourlyAverage[15].totalMinutes, 60);
        expect(week2.periodAverages[1].id, 'afternoon');
        expect(week2.periodAverages[1].totalMinutes, 60);

        // Mock backend auth + sync + feedback
        final mockClient = MockClient((req) async {
          if (req.url.path == '/api/auth/signup') {
            return http.Response(
              jsonEncode({
                'token': 'jwt_test_token',
                'user': {'id': 'u_1', 'email': 'friend@example.com'},
              }),
              201,
            );
          }
          if (req.url.path == '/api/sync') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final habits = List<dynamic>.from(body['habits'] as List<dynamic>);
            habits.add({
              'id': 'web_writing',
              'name': 'Writing',
              'type': 'timed',
              'purpose': 'Daily essay',
              'goal': 30,
              'goalUnit': 'min',
              'defaultSessionTitle': 'Writing',
              'calendarColorId': '7',
              'presetsJson': '[10,20,30,40,-1]',
              'sortOrder': 6,
              'createdAt': DateTime.now().millisecondsSinceEpoch,
              'isArchived': false,
            });
            return http.Response(
              jsonEncode({
                'ok': true,
                'data': {...body, 'habits': habits},
              }),
              200,
            );
          }
          if (req.url.path == '/api/feedback') {
            return http.Response(jsonEncode({'ok': true, 'id': 'fb_1'}), 201);
          }
          return http.Response('Not found', 404);
        });

        final account = ZenAccountService(
          db: db,
          baseUrl: 'https://zen-focus-app.netlify.app',
          client: mockClient,
        );
        final authRes = await account.signUp(
          email: 'friend@example.com',
          password: 'password123',
        );
        expect(authRes.ok, isTrue);

        final syncRes = await account.syncNow();
        expect(syncRes.synced, isTrue);
        expect(await db.getHabitById('web_writing'), isNotNull);

        final fbRes = await account.submitFeedback(
          category: 'Feature idea',
          message: 'Love the clean UI!',
        );
        expect(fbRes.sent, isTrue);

        await db.close();
      },
    );
  });
}
