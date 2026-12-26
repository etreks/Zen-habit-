import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  NotificationService._();

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(initSettings);

      final androidPlugin =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();

      _initialized = true;
    } catch (_) {
      // Safe fallback in unit/widget test environments without platform channels
    }
  }

  int _notificationIdForSession(String sessionId) =>
      sessionId.hashCode.abs() % 100000;

  int _ongoingIdForSession(String sessionId) =>
      100000 + (sessionId.hashCode.abs() % 100000);

  /// Shows a persistent, lock-screen-visible ongoing countdown notification
  /// using Android's native chronometer so it ticks every second even when locked.
  Future<void> showOngoingCountdownNotification({
    required String sessionId,
    required String habitName,
    required String sessionTitle,
    required DateTime targetEndAt,
  }) async {
    await initialize();
    if (!_initialized) return;

    try {
      final remainingMs = targetEndAt.millisecondsSinceEpoch -
          DateTime.now().millisecondsSinceEpoch;
      if (remainingMs <= 0) return;

      final androidDetails = AndroidNotificationDetails(
        'habit_chats_ongoing',
        'Ongoing Sessions',
        channelDescription:
            'Live countdown timer for active habit sessions, visible on the lock screen.',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        silent: true,
        onlyAlertOnce: true,
        showWhen: true,
        when: targetEndAt.millisecondsSinceEpoch,
        usesChronometer: true,
        chronometerCountDown: true,
        visibility: NotificationVisibility.public,
        timeoutAfter: remainingMs,
      );

      await _plugin.show(
        _ongoingIdForSession(sessionId),
        '$habitName · $sessionTitle',
        'Focused block in progress',
        NotificationDetails(android: androidDetails),
      );
    } catch (_) {}
  }

  /// Shows a persistent, lock-screen-visible ongoing stopwatch notification
  /// counting up from [startedAt].
  Future<void> showOngoingStopwatchNotification({
    required String sessionId,
    required String habitName,
    required String sessionTitle,
    required DateTime startedAt,
  }) async {
    await initialize();
    if (!_initialized) return;

    try {
      final androidDetails = AndroidNotificationDetails(
        'habit_chats_ongoing',
        'Ongoing Sessions',
        channelDescription:
            'Live countdown timer for active habit sessions, visible on the lock screen.',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        silent: true,
        onlyAlertOnce: true,
        showWhen: true,
        when: startedAt.millisecondsSinceEpoch,
        usesChronometer: true,
        chronometerCountDown: false,
        visibility: NotificationVisibility.public,
      );

      await _plugin.show(
        _ongoingIdForSession(sessionId),
        '$habitName · $sessionTitle',
        'Stopwatch running',
        NotificationDetails(android: androidDetails),
      );
    } catch (_) {}
  }

  Future<void> cancelOngoingNotification(String sessionId) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(_ongoingIdForSession(sessionId));
    } catch (_) {}
  }

  Future<void> scheduleBlockEndNotification({
    required String sessionId,
    required String habitName,
    required String sessionTitle,
    required DateTime targetEndAt,
    required int totalSessionMinutes,
  }) async {
    await initialize();
    if (!_initialized) return;

    try {
      final scheduledDate = tz.TZDateTime.from(targetEndAt.toUtc(), tz.UTC);
      if (scheduledDate.isBefore(tz.TZDateTime.now(tz.UTC))) {
        return;
      }

      final androidDetails = AndroidNotificationDetails(
        'habit_chats_timers_haptic',
        'Timed Sessions (Haptic)',
        channelDescription:
            'Gentle haptic vibration when a timed habit block finishes (no alarm sound).',
        importance: Importance.high,
        priority: Priority.high,
        playSound: false,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 180, 100, 180, 100, 260]),
        visibility: NotificationVisibility.public,
      );

      await _plugin.zonedSchedule(
        _notificationIdForSession(sessionId),
        '$habitName block complete ($totalSessionMinutes min)',
        'Tap to keep going (+10 / +20 / +30 / +40 / Stopwatch) or finish "$sessionTitle".',
        scheduledDate,
        NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {}
  }

  Future<void> cancelSessionNotification(String sessionId) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(_notificationIdForSession(sessionId));
      await _plugin.cancel(_ongoingIdForSession(sessionId));
    } catch (_) {}
  }
}
