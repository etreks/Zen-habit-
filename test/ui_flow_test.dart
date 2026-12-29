import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/main.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';

import 'acceptance_test.dart';

void main() {
  tearDown(() {
    AppBrand.current = AppVariant.zen;
    AppTheme.setThemeMode(ThemeMode.dark);
  });

  testWidgets(
    'Zen v3.0.0: HH:MM hr, brutalistic toggle + deadlines, Obsession Wrapped, Settings',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Ship v3.0',
        solutionNotes: '[ ] Test builds\nClean brutalist layout',
        milestones: [
          BottleneckMilestone(
            id: 'ms1',
            dueDateKey: '2026-12-31',
            note: 'Finalize release',
          ),
        ],
      );
      final gateway = FakeCalendarGateway();

      final initResult = DatabaseInitResult(
        status: DatabaseStatus.ready,
        database: db,
        dbFilePath: ':memory:',
        targetSchemaVersion: 1,
      );

      await tester.pumpWidget(
        HabitChatsApp(
          initialResult: initResult,
          calendarGateway: gateway,
        ),
      );
      await tester.pumpAndSettle();

      // Home header, approaching deadline strip & particle/wave glyph
      expect(find.byKey(const Key('zen_title_wordmark')), findsOneWidget);
      expect(
        (tester.widget<Text>(find.byKey(const Key('zen_total_hours_label'))))
            .data,
        '00:00 hr',
      );
      expect(find.byKey(const Key('home_upcoming_deadlines_strip')),
          findsOneWidget);
      expect(find.byKey(const Key('home_particle_wave_glyph')), findsOneWidget);

      // Start a 20m block in Deep Work -> verify Wrapped Overview | Obsession tabs
      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('preset_20')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start_timed_session_button')));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        (tester.widget<Text>(find.byKey(const Key('zen_total_hours_label'))))
            .data,
        '00:20 hr',
      );

      await tester.tap(find.byKey(const Key('home_wrapped_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wrapped_weekly_score_card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_tab_obsession')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wrapped_obsession_card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_close_button')));
      await tester.pumpAndSettle();

      // Settings shows Zen 3.0.0 & Daily focus target
      await tester.tap(find.byKey(const Key('home_settings_button')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_app_version_tile')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Zen 3.0.5'), findsOneWidget);
      expect(find.byKey(const Key('settings_daily_target_tile')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'Now v3.0.0: warm off-white editorial header, mini-player & breathing orb hero (narrow 360px)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AppBrand.current = AppVariant.now;
      AppTheme.setThemeMode(ThemeMode.light);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      await db.startTimedSession(
        habitId: 'deep_work',
        title: 'Write Essay',
        durationMinutes: 25,
        isStopwatch: false,
      );

      final initResult = DatabaseInitResult(
        status: DatabaseStatus.ready,
        database: db,
        dbFilePath: ':memory:',
        targetSchemaVersion: 1,
      );

      await tester.pumpWidget(
        HabitChatsApp(
          initialResult: initResult,
          calendarGateway: FakeCalendarGateway(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Header renders Now + tagline + persistent Spotify-style mini-player without overflow
      expect(find.byKey(const Key('now_title_wordmark')), findsOneWidget);
      expect(find.text('Live life where it happens'), findsOneWidget);
      expect(find.byKey(const Key('now_mini_player')), findsOneWidget);

      // Tap mini-player -> opens Now Playing breathing orb hero inside chat
      await tester.tap(find.byKey(const Key('now_mini_player')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('now_playing_hero')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'ChatEditorSheet v3.0.5: secondary eyebrow, locked occupied colors, custom goal, obsession card',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.light);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final starterHabits = await db.getTopLevelHabits();
      final occupiedColorId = starterHabits.first.calendarColorId;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                key: const Key('open_editor'),
                onPressed: () => showChatEditorSheet(context: ctx, db: db),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open_editor')));
      await tester.pumpAndSettle();

      // Secondary eyebrow + primary display title
      expect(find.text('NEW CHAT'), findsOneWidget);

      // Occupied color is unchooseable (onTap == null)
      final occupiedGesture = tester.widget<GestureDetector>(
        find.byKey(Key('chat_color_$occupiedColorId')),
      );
      expect(occupiedGesture.onTap, isNull);

      // Custom goal accepts manual input (75 min -> = 1H 15M)
      await tester.tap(find.byKey(const Key('chat_goal_custom')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('chat_goal_custom_input')),
        '75',
      );
      await tester.pumpAndSettle();
      expect(find.text('= 1H 15M'), findsOneWidget);

      // Name + dedicated Obsession toggle + save
      await tester.enterText(
        find.byKey(const Key('chat_editor_name_input')),
        'Chess',
      );
      final obsessionFinder = find.byKey(const Key('chat_obsession_toggle'));
      await tester.ensureVisible(obsessionFinder);
      await tester.tap(obsessionFinder);
      await tester.pumpAndSettle();
      expect(find.text('Primary obsession'), findsOneWidget);

      final saveFinder = find.byKey(const Key('chat_editor_save_button'));
      await tester.ensureVisible(saveFinder);
      await tester.pumpAndSettle();
      await tester.tap(saveFinder);
      await tester.pumpAndSettle();

      final chess = (await db.getTopLevelHabits())
          .firstWhere((h) => h.name == 'Chess');
      expect(chess.goal, 75);
      expect(await db.getObsessionHabitId(), chess.id);
      expect(chess.calendarColorId, isNot(occupiedColorId));

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );
}
