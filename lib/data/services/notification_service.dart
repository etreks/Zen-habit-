import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

class TimerNotificationAction {
  final String action; // 'keep_going' | 'open_habit'
  final String? sessionId;
  final String habitId;
  final int? additionalMinutes;

  const TimerNotificationAction({
    required this.action,
    this.sessionId,
    required this.habitId,
    this.additionalMinutes,
  });

  static TimerNotificationAction? fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return null;
    final action = map['action'] as String?;
    final habitId = map['habitId'] as String?;
    if (action == null || habitId == null || habitId.isEmpty) return null;
    return TimerNotificationAction(
      action: action,
      sessionId: map['sessionId'] as String?,
      habitId: habitId,
      additionalMinutes: (map['additionalMinutes'] as num?)?.toInt(),
    );
  }
}

class AppLaunchEvent {
  final String type; // 'open_update' | 'open_invite' | 'share_images'
  final String? value;
  final String? habitId;
  final List<String> photoPaths;

  const AppLaunchEvent({
    required this.type,
    this.value,
    this.habitId,
    this.photoPaths = const [],
  });

  static AppLaunchEvent? fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return null;
    final type = map['type'] as String?;
    if (type == null || type.isEmpty) return null;
    final rawPaths = map['photoPaths'];
    final paths = rawPaths is List
        ? rawPaths
            .whereType<String>()
            .where((p) => p.trim().isNotEmpty)
            .toList(growable: false)
        : const <String>[];
    return AppLaunchEvent(
      type: type,
      value: map['value'] as String?,
      habitId: map['habitId'] as String?,
      photoPaths: paths,
    );
  }
}

class NotificationService {
  static final NotificationService instance = NotificationService._();

  static const MethodChannel _timerChannel =
      MethodChannel('com.zen.generalized/timer_notifications');
  static const MethodChannel _appEventsChannel =
      MethodChannel('com.zen.generalized/app_events');

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _handlerRegistered = false;
  bool _appEventsRegistered = false;
  Future<void> Function(TimerNotificationAction action)? _onTimerAction;
  Future<void> Function(AppLaunchEvent event)? _onAppEvent;

  NotificationService._();

  static bool get _isAndroidNative => !kIsWeb && Platform.isAndroid;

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

  void setOnTimerNotificationAction(
    Future<void> Function(TimerNotificationAction action)? callback,
  ) {
    _onTimerAction = callback;
    if (!_handlerRegistered) {
      _handlerRegistered = true;
      _timerChannel.setMethodCallHandler((call) async {
        if (call.method == 'timerNotificationAction') {
          final parsed = TimerNotificationAction.fromMap(
            call.arguments as Map<dynamic, dynamic>?,
          );
          if (parsed != null && _onTimerAction != null) {
            await _onTimerAction!(parsed);
          }
        }
      });
    }
  }

  Future<TimerNotificationAction?> consumePendingTimerNotificationAction() async {
    if (!_isAndroidNative) return null;
    try {
      final raw = await _timerChannel
          .invokeMethod<Map<dynamic, dynamic>>('getPendingTimerNotificationAction')
          .timeout(const Duration(seconds: 3));
      return TimerNotificationAction.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  int _notificationIdForSession(String sessionId) =>
      sessionId.hashCode.abs() % 100000;

  int _ongoingIdForSession(String sessionId) =>
      100000 + (sessionId.hashCode.abs() % 100000);

  /// Shows a minimalistic, lock-screen-visible ongoing countdown notification
  /// with a BIG bold live Chronometer as the primary text (no tiny header timer).
  Future<void> showOngoingCountdownNotification({
    required String sessionId,
    String habitId = 'deep_work',
    required String habitName,
    required String sessionTitle,
    required DateTime targetEndAt,
  }) async {
    await initialize();
    if (!_isAndroidNative) return;

    final remainingMs = targetEndAt.millisecondsSinceEpoch -
        DateTime.now().millisecondsSinceEpoch;
    if (remainingMs <= 0) return;

    try {
      await _timerChannel.invokeMethod<void>('showOngoingTimerNotification', {
        'sessionId': sessionId,
        'habitId': habitId,
        'habitName': habitName,
        'sessionTitle': sessionTitle,
        'isCountDown': true,
        'referenceEpochMs': targetEndAt.millisecondsSinceEpoch,
        'ongoingNotifId': _ongoingIdForSession(sessionId),
      }).timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  /// Shows a minimalistic ongoing stopwatch notification (only when the user
  /// explicitly starts a manual Stopwatch session) with a BIG bold live timer.
  Future<void> showOngoingStopwatchNotification({
    required String sessionId,
    String habitId = 'deep_work',
    required String habitName,
    required String sessionTitle,
    required DateTime startedAt,
  }) async {
    await initialize();
    if (!_isAndroidNative) return;

    try {
      await _timerChannel.invokeMethod<void>('showOngoingTimerNotification', {
        'sessionId': sessionId,
        'habitId': habitId,
        'habitName': habitName,
        'sessionTitle': sessionTitle,
        'isCountDown': false,
        'referenceEpochMs': startedAt.millisecondsSinceEpoch,
        'ongoingNotifId': _ongoingIdForSession(sessionId),
      }).timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  Future<void> cancelOngoingNotification(String sessionId) async {
    if (_initialized) {
      try {
        await _plugin.cancel(_ongoingIdForSession(sessionId));
      } catch (_) {}
    }
  }

  /// Schedules a minimalistic haptic block-end notification via native Android
  /// `BlockEndReceiver` with 1-tap Keep Going action buttons (`+10m`, `+20m`, `+30m`).
  Future<void> scheduleBlockEndNotification({
    required String sessionId,
    required String habitId,
    required String habitName,
    required String sessionTitle,
    required DateTime targetEndAt,
    required int totalSessionMinutes,
    required int blockMinutes,
  }) async {
    await initialize();
    if (!_isAndroidNative) return;
    if (targetEndAt.isBefore(DateTime.now())) return;

    try {
      await _timerChannel.invokeMethod<void>('scheduleBlockEndAlarm', {
        'sessionId': sessionId,
        'habitId': habitId,
        'habitName': habitName,
        'sessionTitle': sessionTitle,
        'targetEndAtMs': targetEndAt.millisecondsSinceEpoch,
        'totalMinutes': totalSessionMinutes,
        'blockMinutes': blockMinutes,
        'ongoingNotifId': _ongoingIdForSession(sessionId),
      }).timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  Future<void> cancelSessionNotification(String sessionId) async {
    if (_initialized) {
      try {
        await _plugin.cancel(_notificationIdForSession(sessionId));
        await _plugin.cancel(_ongoingIdForSession(sessionId));
      } catch (_) {}
    }
    if (_isAndroidNative) {
      try {
        await _timerChannel.invokeMethod<void>('cancelBlockEndAlarm', {
          'sessionId': sessionId,
          'ongoingNotifId': _ongoingIdForSession(sessionId),
        }).timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
  }

  void setOnAppLaunchEvent(
    Future<void> Function(AppLaunchEvent event)? callback,
  ) {
    _onAppEvent = callback;
    if (!_appEventsRegistered) {
      _appEventsRegistered = true;
      _appEventsChannel.setMethodCallHandler((call) async {
        if (call.method == 'appEvent') {
          final parsed = AppLaunchEvent.fromMap(
            call.arguments as Map<dynamic, dynamic>?,
          );
          if (parsed != null && _onAppEvent != null) {
            await _onAppEvent!(parsed);
          }
        }
      });
    }
  }

  Future<AppLaunchEvent?> consumePendingAppLaunchEvent() async {
    if (!_isAndroidNative) return null;
    try {
      final raw = await _appEventsChannel
          .invokeMethod<Map<dynamic, dynamic>>('getPendingAppEvent')
          .timeout(const Duration(seconds: 3));
      return AppLaunchEvent.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  /// Displays a crisp native Android notification whenever a new Zen update is
  /// published (tapping it opens Zen straight into the in-app Update sheet).
  Future<void> showAppUpdateNotification({
    required String version,
    required String notes,
  }) async {
    await initialize();
    if (!_isAndroidNative) return;
    try {
      await _appEventsChannel.invokeMethod<void>('showUpdateNotification', {
        'version': version,
        'notes': notes,
      }).timeout(const Duration(seconds: 3));
    } catch (_) {
      try {
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            'zen_app_updates',
            'Zen App Updates',
            channelDescription: 'Notifies you when a new Zen update is ready',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );
        await _plugin.show(
          9501,
          'Zen v$version is available',
          'Tap to download and install the latest update.',
          details,
        );
      } catch (_) {}
    }
  }

  /// Schedules lightweight background Android checks for new Zen releases so
  /// you get notified even when the app isn't open.
  Future<void> scheduleBackgroundUpdateChecks() async {
    if (!_isAndroidNative) return;
    try {
      await _appEventsChannel
          .invokeMethod<void>('scheduleUpdateChecks')
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  /// Triggers the crisp native 3-pulse hardware haptic buzz on Android (deduplicated
  /// with `BlockEndReceiver` so foreground + alarm never double-buzz).
  Future<void> triggerBlockEndHaptic() async {
    if (!_isAndroidNative) return;
    try {
      await _timerChannel
          .invokeMethod<void>('triggerBlockEndHaptic')
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }
}
