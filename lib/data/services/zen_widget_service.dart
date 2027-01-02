import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';

class ZenWidgetAction {
  final String action; // 'start' or 'open'
  final String habitId;
  final int? presetMinutes;

  const ZenWidgetAction({
    required this.action,
    required this.habitId,
    this.presetMinutes,
  });

  static ZenWidgetAction? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final action = raw['action'] as String?;
    final habitId = raw['habitId'] as String?;
    if (action == null || habitId == null || habitId.isEmpty) return null;
    final preset = (raw['presetMinutes'] as num?)?.toInt();
    return ZenWidgetAction(
      action: action,
      habitId: habitId,
      presetMinutes: preset,
    );
  }
}

/// Bridges Flutter with the native chat-selectable Zen Android Home Screen Widget.
/// Safe no-op in unit/widget tests or non-Android platforms.
class ZenWidgetService {
  static const MethodChannel _channel =
      MethodChannel('com.zen.generalized/zen_widget');

  static bool _handlerRegistered = false;
  static Future<void> Function(ZenWidgetAction action)? _onWidgetAction;

  /// Registers a listener for warm widget taps (when app is already open/backgrounded).
  static void setOnWidgetAction(
    Future<void> Function(ZenWidgetAction action)? callback,
  ) {
    _onWidgetAction = callback;
    if (!_handlerRegistered) {
      _handlerRegistered = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'widgetAction') {
          final parsed = ZenWidgetAction.fromMap(call.arguments);
          if (parsed != null && _onWidgetAction != null) {
            await _onWidgetAction!(parsed);
          }
        }
      });
    }
  }

  /// Requests Android OS to pin a live Zen widget onto the phone home screen.
  static Future<bool> requestPinWidget(String widgetType) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'requestPinWidget',
        widgetType,
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Checks if the app was cold-launched by tapping any chat's Zen home screen widget.
  static Future<ZenWidgetAction?> consumePendingWidgetAction() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('getPendingWidgetAction');
      return ZenWidgetAction.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  static List<int> _parsePresets(String presetsJson) {
    try {
      final list = jsonDecode(presetsJson) as List<dynamic>;
      return list.map((e) => (e as num).toInt()).toList();
    } catch (_) {
      return const [10, 20, 30, 40, -1];
    }
  }

  /// Pushes the latest list of timed chats, their exact Google Calendar colors,
  /// today totals, running status, default bottleneck titles, and Light/Dark theme
  /// to all native Zen home screen widgets.
  static Future<void> syncFromDatabase(AppDatabase db) async {
    try {
      final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());
      final topHabits = await db.getTopLevelHabits();
      final obsessionId = await db.getObsessionHabitId();
      final timedHabits = topHabits.where((h) => h.type == 'timed').toList();
      if (obsessionId != null && obsessionId.isNotEmpty) {
        final idx = timedHabits.indexWhere((h) => h.id == obsessionId);
        if (idx > 0) {
          final obs = timedHabits.removeAt(idx);
          timedHabits.insert(0, obs);
        }
      }

      final chatSnapshots = <Map<String, dynamic>>[];
      int todayTotalAllMinutes = 0;
      for (final habit in timedHabits) {
        final sessions = await db.getSessionsForHabit(habit.id);
        final todayTotal = sessions
            .where((s) => s.localDate == todayKey)
            .fold<int>(0, (sum, s) => sum + s.totalMinutes);
        todayTotalAllMinutes += todayTotal;
        final active = await db.getActiveOrKeepGoingSession(habit.id);
        final defaultBottleneck =
            await db.getDefaultBottleneckForHabit(habit.id);
        final color = GoogleCalendarColors.byId(habit.calendarColorId).color;
        final colorHex =
            '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

        final isRunning = active != null && active.status == 'running';
        chatSnapshots.add({
          'id': habit.id,
          'name': habit.name,
          'colorHex': colorHex,
          'goalMinutes': habit.goal,
          'presets': _parsePresets(habit.presetsJson),
          'todayMinutes': todayTotal,
          'dateKey': todayKey,
          'defaultBottleneckTitle': defaultBottleneck?.title,
          'isRunning': isRunning,
          'runningTitle': isRunning ? active.title : null,
          'activeBlockEndAtMs':
              isRunning && !active.isStopwatch ? active.activeBlockEndAt : null,
        });
      }

      final dailyTargetMinutes = await db.getDailyZenTargetMinutes();
      final upcoming = await db.getUpcomingMilestones();
      final deadlineSnapshots = upcoming.take(5).map((u) {
        final color = GoogleCalendarColors.byId(u.habit.calendarColorId).color;
        final colorHex =
            '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
        return {
          'id': u.milestone.id,
          'label': u.milestone.displayLabel,
          'bottleneckTitle': u.bottleneck.title,
          'habitName': u.habit.name,
          'colorHex': colorHex,
          'dueDateKey': u.milestone.dueDateKey,
          'daysUntilDue': u.daysUntilDue,
        };
      }).toList();

      await _channel.invokeMethod<void>('updateZenWidgets', {
        'chatsJson': jsonEncode(chatSnapshots),
        'isDark': AppTheme.isDark,
        'todayTotalMinutes': todayTotalAllMinutes,
        'dailyTargetMinutes': dailyTargetMinutes,
        'deadlinesJson': jsonEncode(deadlineSnapshots),
        'dateKey': todayKey,
      });
    } catch (_) {
      // Safe no-op in tests or unsupported platforms
    }
  }
}
