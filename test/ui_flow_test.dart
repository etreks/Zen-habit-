import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/main.dart';

import 'acceptance_test.dart';

void main() {
  testWidgets(
    'Zen (Generalized) v2.7.0: HH:MM hr, custom chat bio, per-week Zen Score Wrapped, Account/Updates/Feedback Settings',
    (WidgetTester tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultHabitsIfNeeded();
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

      // 1. Verify Home shows ZEN wordmark, 00:00 hr time format, Wrapped button, and 4 starter chats
      expect(find.byKey(const Key('zen_title_wordmark')), findsOneWidget);
      expect(
        (tester.widget<Text>(find.byKey(const Key('zen_total_hours_label'))))
            .data,
        '00:00 hr',
      );
      expect(find.byKey(const Key('home_wrapped_button')), findsOneWidget);
      expect(find.byKey(const Key('home_add_chat_fab')), findsOneWidget);

      // 2. Tap Wrapped nested-circles button before logging -> graceful empty screen & close cleanly
      await tester.tap(find.byKey(const Key('home_wrapped_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wrapped_close_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_close_button')));
      await tester.pumpAndSettle();

      // 3. Create custom chat "Dj" with custom bio & verify "Single fixed block" is removed
      await tester.tap(find.byKey(const Key('home_add_chat_fab')));
      await tester.pumpAndSettle();
      expect(find.text('Single fixed block'), findsNothing);
      expect(find.text('Short blocks + Stopwatch'), findsOneWidget);
      expect(find.text('Deep blocks + Stopwatch'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('chat_editor_name_input')),
        'Dj',
      );
      await tester.enterText(
        find.byKey(const Key('chat_editor_bio_input')),
        'Practice mixing & transitions.',
      );
      await tester.tap(find.byKey(const Key('chat_goal_30')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat_editor_save_button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Dj'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Dj'), findsOneWidget);
      expect(find.text('Practice mixing & transitions.'), findsOneWidget);

      // 4. Open "Dj", start a 20m block -> Home shows "00:20 hr" and hides "running"
      await tester.tap(find.text('Dj'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('preset_20')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start_timed_session_button')));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('running'), findsNothing);
      expect(
        (tester.widget<Text>(find.byKey(const Key('zen_total_hours_label'))))
            .data,
        '00:20 hr',
      );

      // 4b. Now with tracked time, per-week Zen Score Wrapped renders weekly score graph, #1 bottleneck & average day!
      await tester.tap(find.byKey(const Key('home_wrapped_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wrapped_scroll_view')), findsOneWidget);
      expect(find.byKey(const Key('wrapped_weekly_score_card')), findsOneWidget);
      expect(find.byKey(const Key('wrapped_top_bottleneck_card')), findsOneWidget);
      expect(find.byKey(const Key('wrapped_average_day_card')), findsOneWidget);
      expect(find.byKey(const Key('wrapped_week_total_score')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wrapped_close_button')));
      await tester.pumpAndSettle();

      // 5. Open Settings -> verify Account & Sync, Google Calendar, Chats, Backup & restore, About
      await tester.tap(find.byKey(const Key('home_settings_button')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsWidgets);
      expect(find.text('Account & Sync'), findsOneWidget);
      expect(find.byKey(const Key('settings_account_button')), findsOneWidget);
      expect(find.text('Google Calendar'), findsOneWidget);
      expect(find.text('Database schema'), findsNothing);

      // Tap Account button -> opens clean Auth sheet (Create account / Sign in / Email code)
      await tester.tap(find.byKey(const Key('settings_account_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth_email_input')), findsOneWidget);
      expect(find.byKey(const Key('auth_password_input')), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Connect calendar via FakeCalendarGateway
      await tester.ensureVisible(
        find.byKey(const Key('connect_calendar_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('connect_calendar_button')));
      await tester.pumpAndSettle();
      expect(find.text('friend@example.com'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Chats'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chats'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Backup & restore'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('export_json_button')), findsOneWidget);
      expect(find.byKey(const Key('import_json_button')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_send_feedback_button')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Zen 2.7.0'), findsOneWidget);
      expect(
        find.byKey(const Key('settings_check_updates_button')),
        findsOneWidget,
      );

      // Tap Send feedback -> opens clean direct feedback sheet with email + message
      await tester.ensureVisible(
        find.byKey(const Key('settings_send_feedback_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_send_feedback_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feedback_email_input')), findsOneWidget);
      expect(find.byKey(const Key('feedback_message_input')), findsOneWidget);
      expect(find.byKey(const Key('feedback_send_button')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );
}
