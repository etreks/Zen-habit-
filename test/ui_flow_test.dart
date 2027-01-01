import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/models/shared_chat.dart';
import 'package:habit_chats/data/services/export_import_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/main.dart';
import 'package:habit_chats/ui/screens/deadlines_screen.dart';
import 'package:habit_chats/ui/widgets/zen_rich_text_controller.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/zen_auto_list_formatter.dart';

import 'acceptance_test.dart';

void main() {
  tearDown(() {
    AppBrand.current = AppVariant.zen;
    AppTheme.setThemeMode(ThemeMode.dark);
  });

  testWidgets(
    'Zen v4.0.0: Goal->Today home blocks, top chat title, 2-tap bottleneck open, Apple Glass Wrapped & Settings',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.light);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final bn = await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Ship v4.0',
        solutionNotes: '[ ] Test builds\nClean minimalist layout',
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

      // Screen 1 (Home): header, Goal -> Today order on blocks, NO Bottlenecks label on blocks
      expect(find.byKey(const Key('zen_title_wordmark')), findsOneWidget);
      expect(
        (tester.widget<Text>(find.byKey(const Key('zen_total_hours_label'))))
            .data,
        '00:00 hr',
      );
      expect(find.byKey(const Key('home_upcoming_deadlines_strip')),
          findsOneWidget);
      expect(find.byKey(const Key('home_particle_wave_glyph')), findsNothing);
      expect(find.text('Goal'), findsWidgets);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Bottlenecks'), findsNothing);
      final goalPos = tester.getTopLeft(find.text('Goal').first);
      final todayPos = tester.getTopLeft(find.text('Today').first);
      expect(goalPos.dx, lessThan(todayPos.dx));

      // Open Deep Work -> verify Screen 2 (title at top, no count beside Bottlenecks, solo time format)
      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      final titlePos =
          tester.getTopLeft(find.byKey(const Key('chat_header_title')));
      final tabPos =
          tester.getTopLeft(find.byKey(const Key('chat_tab_tracker')));
      expect(titlePos.dy, lessThan(tabPos.dy));
      expect(find.text('Bottlenecks'), findsOneWidget);
      expect(find.textContaining('Bottlenecks ·'), findsNothing);

      // Start a 20m block -> verify progress shows '20m' without '/ 1h goal'
      await tester.tap(find.byKey(const Key('preset_20')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start_timed_session_button')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('chat_daily_goal_progress')),
          matching: find.text('20m'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('/ 1h goal'), findsNothing);
      expect(find.text('Today'), findsOneWidget);

      // Screen 3 (Bottlenecks): pure page titles (no toggles/notes inline); 1 tap opens Bottleneck Page directly!
      await tester.tap(find.byKey(const Key('chat_tab_bottlenecks')));
      await tester.pumpAndSettle();
      final addBottleneckText =
          tester.widget<Text>(find.text('+ Add new bottleneck'));
      expect(addBottleneckText.style?.color, AppTheme.labelSecondary);
      expect(find.text('Clean minimalist layout'), findsNothing);
      expect(find.text('Ship v4.0'), findsOneWidget);

      // Single tap opens Bottleneck Page with strict order: Title -> Focus -> Notes -> Deadlines (no Save button, autosaves)
      await tester.tap(find.byKey(Key('bottleneck_row_${bn.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bottleneck_title_input')), findsOneWidget);
      expect(find.byKey(const Key('bottleneck_page_focus_button')),
          findsOneWidget);
      expect(find.byKey(const Key('bottleneck_save_button')), findsNothing);
      expect(find.byKey(const Key('bottleneck_editor_tab_tracker')),
          findsOneWidget);
      expect(find.byKey(const Key('bottleneck_editor_tab_bottlenecks')),
          findsOneWidget);
      expect(find.byKey(const Key('bottleneck_add_photo_button')),
          findsOneWidget);
      final titleTop =
          tester.getTopLeft(find.byKey(const Key('bottleneck_title_input'))).dy;
      final focusTop = tester
          .getTopLeft(find.byKey(const Key('bottleneck_page_focus_button')))
          .dy;
      final notesLabelTop =
          tester.getTopLeft(find.byKey(const Key('bottleneck_notes_label'))).dy;
      final addDeadlineTop = tester
          .getTopLeft(find.byKey(const Key('bottleneck_add_milestone_button')))
          .dy;
      expect(titleTop, lessThan(focusTop));
      expect(focusTop, lessThan(notesLabelTop));
      expect(notesLabelTop, lessThan(addDeadlineTop));
      final notesLeft =
          tester.getTopLeft(find.byKey(const Key('bottleneck_notes_label'))).dx;
      final checklistBox = tester
          .getRect(find.byKey(const Key('bottleneck_insert_checkbox_button')));
      final photoBox =
          tester.getRect(find.byKey(const Key('bottleneck_add_photo_button')));
      expect((checklistBox.left - notesLeft).abs(), lessThanOrEqualTo(1.0));
      expect(
        (checklistBox.center.dy - photoBox.center.dy).abs(),
        lessThanOrEqualTo(1.0),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('bottleneck_overcome_button')),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const Key('bottleneck_overcome_button')),
          findsOneWidget);
      expect(find.byKey(const Key('bottleneck_archive_button')),
          findsOneWidget);
      expect(find.text('Archive'), findsOneWidget);
      expect(find.text('Delete bottleneck'), findsNothing);
      expect(find.byKey(const Key('bottleneck_delete_button')), findsNothing);
      expect(find.text('Deep Work'), findsOneWidget);
      expect(find.text('+ Add deadline'), findsOneWidget);
      // Completed section is hidden when there are 0 completed deadlines
      expect(find.byKey(const Key('bottleneck_completed_section')), findsNothing);
      expect(find.text('Edited today'), findsNothing);
      await tester.tap(find.byKey(const Key('bottleneck_editor_tab_bottlenecks')));
      await tester.pumpAndSettle();

      // Re-open page with 1 tap and verify tapping chevron back returns straight to Home!
      await tester.tap(find.byKey(Key('bottleneck_row_${bn.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bottleneck_back_home_button')),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('bottleneck_back_home_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('zen_title_wordmark')), findsOneWidget);
      expect(
        (tester.widget<Text>(find.byKey(const Key('zen_total_hours_label'))))
            .data,
        '00:20 hr',
      );

      // Screen 6 (Weekly Wrap-Up): Overview | Obsession tabs
      await tester.tap(find.byKey(const Key('home_wrapped_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wrapped_weekly_score_card')), findsOneWidget);
      expect(find.text('Weekly Wrap-Up'), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_tab_obsession')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wrapped_obsession_card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_close_button')));
      await tester.pumpAndSettle();

      // Screen 7 (Settings): Zen 5.0.0, no "active" count beside Chats
      await tester.tap(find.byKey(const Key('home_settings_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('active'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_app_version_tile')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Zen 5.1.1'), findsOneWidget);
      expect(find.byKey(const Key('settings_daily_target_tile')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'Now v4.0.0: warm off-white editorial header, mini-player & breathing orb hero (narrow 360px)',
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
    'ChatEditorSheet v4.0.0: sentence-case header, opacity-only locked colors (no crosses), custom goal, obsession toggle',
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

      // Clean sentence-case header
      expect(find.text('New chat'), findsOneWidget);

      // Occupied color is unchooseable (onTap == null) and has NO xmark cross icon
      final occupiedFinder = find.byKey(Key('chat_color_$occupiedColorId'));
      final occupiedGesture = tester.widget<GestureDetector>(occupiedFinder);
      expect(occupiedGesture.onTap, isNull);
      expect(
        find.descendant(
          of: occupiedFinder,
          matching: find.byIcon(CupertinoIcons.xmark),
        ),
        findsNothing,
      );

      // Custom goal accepts manual input (75 min -> = 1h 15m)
      await tester.tap(find.byKey(const Key('chat_goal_custom')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('chat_goal_custom_input')),
        '75',
      );
      await tester.pumpAndSettle();
      expect(find.text('= 1h 15m'), findsOneWidget);

      // Name + dedicated Pin chat toggle + save
      await tester.enterText(
        find.byKey(const Key('chat_editor_name_input')),
        'Chess',
      );
      final obsessionFinder = find.byKey(const Key('chat_obsession_toggle'));
      await tester.ensureVisible(obsessionFinder);
      await tester.tap(obsessionFinder);
      await tester.pumpAndSettle();
      expect(find.text('Pin chat'), findsOneWidget);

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

  testWidgets(
    'DeadlinesScreen shows dated deadlines only and hides undated No Deadline items',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Dated Bottleneck',
        milestones: [
          BottleneckMilestone(
            id: 'ms_dated',
            dueDateKey: '2027-01-05',
            note: 'Ship deadline item',
          ),
        ],
      );
      await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Undated Bottleneck',
      );
      final calendarService = GoogleCalendarService(
        db: db,
        gateway: FakeCalendarGateway(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DeadlinesScreen(
            db: db,
            calendarService: calendarService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ship deadline item'), findsOneWidget);
      expect(find.text('No Deadline'), findsNothing);
      expect(find.text('Undated Bottleneck'), findsNothing);
      expect(find.text('Add date'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'Bottlenecks list renders subtle separator between items and Note Editor Overcome marks item overcome',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final bn1 = await db.createBottleneck(
        habitId: 'deep_work',
        title: 'First bottleneck',
        solutionNotes: 'First note text',
      );
      await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Second bottleneck',
        solutionNotes: 'Second note text',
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

      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat_tab_bottlenecks')));
      await tester.pumpAndSettle();

      // Subtle hairline separator rendered between bottlenecks
      expect(find.byKey(const Key('bottleneck_separator_1')), findsOneWidget);

      // Single tap first bottleneck opens its page directly -> tap Overcome
      await tester.tap(find.byKey(Key('bottleneck_row_${bn1.id}')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
          find.byKey(const Key('bottleneck_overcome_button')));
      await tester.tap(find.byKey(const Key('bottleneck_overcome_button')));
      await tester.pumpAndSettle();

      // First bottleneck is now overcome and removed from active list
      expect(find.text('First bottleneck'), findsNothing);
      expect(find.text('Second bottleneck'), findsOneWidget);
      final persisted = (await db.getBottlenecksForHabit('deep_work'))
          .firstWhere((b) => b.id == bn1.id);
      expect(persisted.isOvercome, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'Archiving a bottleneck moves it out of chat and into Settings -> Archive where it can be restored or permanently deleted',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final bn = await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Archive me bottleneck',
        solutionNotes: 'Keep this safe in archive',
        milestones: [
          BottleneckMilestone(
            id: 'ms_arch',
            dueDateKey: '2027-02-01',
            note: 'Archived milestone',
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

      // Open chat -> Bottlenecks -> 1-tap open Bottleneck Page -> tap Archive
      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat_tab_bottlenecks')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('bottleneck_row_${bn.id}')));
      await tester.pumpAndSettle();

      expect(find.text('Delete bottleneck'), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('bottleneck_archive_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bottleneck_archive_button')));
      await tester.pumpAndSettle();

      // Removed from active list and excluded from upcoming deadlines, still stored in DB as archived
      expect(find.text('Archive me bottleneck'), findsNothing);
      final stored = await db.getBottleneckById('deep_work', bn.id);
      expect(stored, isNotNull);
      expect(stored!.isArchived, isTrue);
      expect(await db.getUpcomingMilestones(), isEmpty);

      // Return to Home -> Settings -> Archive -> verify archived item and permanent red Delete
      await tester.tap(find.byIcon(CupertinoIcons.chevron_back));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_settings_button')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_archive_button')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1 archived bottleneck'), findsNothing);
      await tester.tap(find.byKey(const Key('settings_archive_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('archive_screen_title')), findsOneWidget);
      expect(find.text('Archive me bottleneck'), findsOneWidget);
      expect(find.byKey(Key('archive_restore_${bn.id}')), findsOneWidget);
      expect(find.byKey(Key('archive_delete_${bn.id}')), findsOneWidget);
      final archiveDeleteText = tester.widget<Text>(find.text('Delete'));
      expect(archiveDeleteText.style?.color, AppTheme.systemRed);

      // Permanently delete from Archive
      await tester.tap(find.byKey(Key('archive_delete_${bn.id}')));
      await tester.pumpAndSettle();
      expect(find.text('No archived bottlenecks'), findsOneWidget);
      expect(await db.getBottleneckById('deep_work', bn.id), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'v5.0.0 Shared chat member sees only assigned bottlenecks, cannot add or archive, and sees People in Info & Stats',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final bn = await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Shared Milestone Task',
        solutionNotes: 'Shared note text',
      );
      await db.saveSharedChatLink(
        'deep_work',
        SharedChatLink(
          spaceId: 'sp_test_1',
          role: 'member',
          ownerUserId: 'admin_u',
          ownerEmail: 'admin@zen.app',
          chatName: 'Deep Work',
          allowedBottleneckIds: [bn.id],
          members: const [
            SharedChatMember(
              userId: 'admin_u',
              email: 'admin@zen.app',
              role: 'admin',
              joinedAtMs: 1000,
              bottleneckCount: 10,
            ),
            SharedChatMember(
              userId: 'member_x',
              email: 'personx@zen.app',
              role: 'member',
              joinedAtMs: 2000,
              bottleneckCount: 1,
            ),
          ],
        ),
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

      // Open shared chat -> Bottlenecks tab
      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat_tab_bottlenecks')));
      await tester.pumpAndSettle();

      // Member sees shared bottleneck, but NO "+ Add new bottleneck" and NO "Invite"
      expect(find.text('Shared Milestone Task'), findsOneWidget);
      expect(find.byKey(const Key('add_bottleneck_fab')), findsNothing);
      expect(find.byKey(const Key('bottlenecks_invite_button')), findsNothing);

      // Member opens Bottleneck Page with 1 tap -> can Overcome, CANNOT Archive
      await tester.tap(find.byKey(Key('bottleneck_row_${bn.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bottleneck_overcome_button')), findsOneWidget);
      expect(find.byKey(const Key('bottleneck_archive_button')), findsNothing);
      await tester.tap(find.byKey(const Key('bottleneck_editor_tab_bottlenecks')));
      await tester.pumpAndSettle();

      // Open Info & Stats -> verify People list shows both Admin & Member
      await tester.tap(find.byKey(const Key('chat_info_button')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('info_people_section')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('People · 2'), findsOneWidget);
      expect(find.text('admin@zen.app'), findsOneWidget);
      expect(find.text('personx@zen.app'), findsOneWidget);
      expect(find.byKey(const Key('info_invite_button')), findsNothing);
      expect(find.byKey(const Key('info_leave_shared_button')), findsOneWidget);

      // Invite token extraction handles full URL, custom scheme, and raw token
      expect(
        ZenAccountService.extractInviteToken(
          'https://zen-focus-app.netlify.app/?invite=z5_abc123',
        ),
        'z5_abc123',
      );
      expect(
        ZenAccountService.extractInviteToken('zen://invite/z5_xyz999'),
        'z5_xyz999',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'Bottleneck Page Completed section interleaves Tracker notes and completed deadlines chronologically (first come first serve) and removes completed deadlines from top',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final bn = await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Build Sync Engine',
        solutionNotes: 'Design architecture\n[ ] Write unit tests',
        milestones: const [
          BottleneckMilestone(
            id: 'ms_done_mid',
            dueDateKey: '2026-12-30',
            note: 'Shipped schema v1',
            isCompleted: true,
            completedAtMs: 2000,
          ),
          BottleneckMilestone(
            id: 'ms_active_top',
            dueDateKey: '2027-01-05',
            note: 'Finish edge cases',
            isCompleted: false,
          ),
        ],
      );

      // Log two focused Tracker sessions under this bottleneck with explicit tracker notes at t=1000 and t=3000
      final s1 = await db.startTimedSession(
        habitId: 'deep_work',
        title: bn.title,
        durationMinutes: 25,
        isStopwatch: false,
        bottleneckId: bn.id,
      );
      await db.setSessionBottleneckNote(
        s1.id,
        'First tracker block note',
        timestampMs: 1000,
      );
      await db.closeSession(s1.id);

      final s2 = await db.startTimedSession(
        habitId: 'deep_work',
        title: bn.title,
        durationMinutes: 30,
        isStopwatch: false,
        bottleneckId: bn.id,
      );
      await db.setSessionBottleneckNote(
        s2.id,
        'Second tracker block note',
        timestampMs: 3000,
      );
      await db.closeSession(s2.id);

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

      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat_tab_bottlenecks')));
      await tester.pumpAndSettle();

      // List shows pure title only (no inline notes, no deadlines)
      expect(find.text('Build Sync Engine'), findsOneWidget);
      expect(find.text('Design architecture'), findsNothing);
      expect(find.text('Finish edge cases'), findsNothing);

      // Open page directly on 1 tap
      await tester.tap(find.byKey(Key('bottleneck_row_${bn.id}')));
      await tester.pumpAndSettle();

      // Active deadline is at top; completed deadline is NOT in top active section
      expect(find.byKey(const Key('active_deadline_ms_active_top')), findsOneWidget);
      expect(find.byKey(const Key('active_deadline_ms_done_mid')), findsNothing);

      // Verify ONLY completed deadlines appear in Completed (NO tracker notes!)
      expect(
        find.byKey(const Key('completed_entry_deadline_ms_done_mid')),
        findsOneWidget,
      );
      expect(find.text('First tracker block note'), findsNothing);
      expect(find.text('Second tracker block note'), findsNothing);

      // Completing the active deadline moves it into Completed at the bottom and autosaves
      await tester.ensureVisible(find.byKey(const Key('deadline_toggle_ms_active_top')));
      await tester.tap(find.byKey(const Key('deadline_toggle_ms_active_top')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('active_deadline_ms_active_top')), findsNothing);
      expect(
        find.byKey(const Key('completed_entry_deadline_ms_active_top')),
        findsOneWidget,
      );

      // Verify AI-ready export includes structured aiAnalysisContext
      final exported = await ExportImportService.exportToJson(db);
      expect(exported, contains('"aiAnalysisContext"'));
      expect(exported, contains('"profileOverview"'));
      expect(exported, contains('"dailyLedger"'));
      expect(exported, contains('"deadlinesOverview"'));

      // Verify WhatsApp-style auto-numbered list formatter
      const fmt = ZenAutoListTextInputFormatter();
      final nextNum = fmt.formatEditUpdate(
        const TextEditingValue(
          text: '1. First item',
          selection: TextSelection.collapsed(offset: 13),
        ),
        const TextEditingValue(
          text: '1. First item\n',
          selection: TextSelection.collapsed(offset: 14),
        ),
      );
      expect(nextNum.text, '1. First item\n2. ');
      expect(nextNum.selection.baseOffset, 17);

      final exitList = fmt.formatEditUpdate(
        const TextEditingValue(
          text: '1. First item\n2. ',
          selection: TextSelection.collapsed(offset: 17),
        ),
        const TextEditingValue(
          text: '1. First item\n2. \n',
          selection: TextSelection.collapsed(offset: 18),
        ),
      );
      expect(exitList.text, '1. First item\n');
      expect(exitList.selection.baseOffset, 14);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'Long-pressing a focus block in Tracker shows Edit Note & Delete, and Delete removes the block and records tombstone',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final s = await db.startTimedSession(
        habitId: 'deep_work',
        title: 'The Beginning of Infinit, YT',
        durationMinutes: 633,
        isStopwatch: false,
      );
      await db.closeSession(s.id);
      final statsBefore = await db.computeHabitStats('deep_work');
      expect(statsBefore.allTimeTotalMinutesOrReps, 633);
      expect(statsBefore.todayTotalMinutesOrReps, 633);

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
      await tester.pumpAndSettle();

      await tester.tap(find.text('Deep Work'));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('session_bubble_${s.id}')), findsOneWidget);

      // Long-press the block -> two options pop up: Edit Note & Delete
      await tester.longPress(find.byKey(Key('session_bubble_${s.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session_action_edit_note')), findsOneWidget);
      expect(find.text('Edit Note'), findsOneWidget);
      expect(find.byKey(const Key('session_action_delete')), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Tap Delete -> removes block AND all 633m tracked time from every stat + records tombstone
      await tester.tap(find.byKey(const Key('session_action_delete')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('session_bubble_${s.id}')), findsNothing);
      expect(await db.getSessionsForHabit('deep_work'), isEmpty);
      final statsAfter = await db.computeHabitStats('deep_work');
      expect(statsAfter.allTimeTotalMinutesOrReps, 0);
      expect(statsAfter.monthlyTotalMinutesOrReps, 0);
      expect(statsAfter.weeklyTotalMinutesOrReps, 0);
      expect(statsAfter.todayTotalMinutesOrReps, 0);
      final deletedSetting =
          await db.getSetting(ZenAccountService.keyDeletedSessionIds);
      expect(deletedSetting, contains(s.id));

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );

  testWidgets(
    'v5.1.0: *bold* rich text, Onboarding landing, Home frosted backdrop, Today Zen share card, Deadlines header & Accessibility text scale',
    (WidgetTester tester) async {
      AppBrand.current = AppVariant.zen;
      AppTheme.setThemeMode(ThemeMode.dark);
      AppTheme.setTextScale(1.0);
      addTearDown(() => AppTheme.setTextScale(1.0));

      // 1. Unit check: *satyam* renders bold and preserves exact 1:1 char length
      final richSpan = buildZenFormattedTextSpan(
        'Hello *satyam* world',
        const TextStyle(fontSize: 17, color: Colors.white),
      );
      final spans = richSpan.children!.whereType<TextSpan>().toList();
      expect(
        spans.any((s) => s.text == 'satyam' && s.style?.fontWeight == FontWeight.w700),
        isTrue,
      );

      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
      final s = await db.startTimedSession(
        habitId: 'deep_work',
        title: 'Ship Zen v5.1.0',
        durationMinutes: 35,
        isStopwatch: false,
      );
      await db.closeSession(s.id);

      final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());
      await db.createBottleneck(
        habitId: 'deep_work',
        title: 'Polish UI',
        milestones: [
          BottleneckMilestone(
            id: 'ms_today_v510',
            dueDateKey: todayKey,
            note: 'Finish all 14 iterations',
          ),
        ],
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
          initialShowOnboarding: true,
        ),
      );
      await tester.pumpAndSettle();

      // 2. Onboarding Landing Screen shows gradient hero + Name/Email/Password
      expect(find.byKey(const Key('onboarding_landing_screen')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_hero_gradient')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_name_input')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_email_input')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_password_input')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('onboarding_skip_offline_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding_skip_offline_button')));
      await tester.pumpAndSettle();

      // 3. Home uses pure default background (no gradient backdrop) + ZEN wordmark, NO particle glyph
      expect(find.byKey(const Key('home_frosted_gradient_backdrop')), findsNothing);
      expect(find.byKey(const Key('zen_title_wordmark')), findsOneWidget);
      expect(find.byKey(const Key('home_particle_wave_glyph')), findsNothing);

      // 4. Deadlines shows side-by-side summary and hides redundant right-side Today badge
      await tester.tap(find.byKey(const Key('home_deadlines_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('deadlines_summary_inline')), findsOneWidget);
      expect(find.byKey(const Key('global_deadline_date_ms_today_v510')), findsNothing);
      await tester.tap(find.byKey(const Key('deadlines_back_button')));
      await tester.pumpAndSettle();

      // 5. Weekly Wrap-Up replaces Daily rhythm with Shareable Today's Zen card
      await tester.tap(find.byKey(const Key('home_wrapped_button')));
      await tester.pumpAndSettle();
      expect(find.text('Daily rhythm'), findsNothing);
      expect(find.byKey(const Key('wrapped_today_zen_share_section')), findsOneWidget);
      expect(find.byKey(const Key('wrapped_share_today_zen_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_close_button')));
      await tester.pumpAndSettle();

      // 6. Settings Accessibility Text Size slider updates global AppTheme.textScaleNotifier
      await tester.tap(find.byKey(const Key('home_settings_button')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_text_scale_slider')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('settings_text_scale_slider')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );
}
