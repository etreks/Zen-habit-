import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/app_update_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/screens/bottleneck_page_screen.dart';
import 'package:habit_chats/ui/screens/deadlines_screen.dart';
import 'package:habit_chats/ui/screens/habit_chat_screen.dart';
import 'package:habit_chats/ui/screens/settings_screen.dart';
import 'package:habit_chats/ui/screens/weekly_wrapped_screen.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';
import 'package:habit_chats/ui/widgets/share_image_picker_sheet.dart';
import 'package:habit_chats/ui/widgets/shared_invite_sheet.dart';
import 'package:habit_chats/ui/widgets/update_dialog.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

class HabitChatRowPreview {
  final Habit habit;
  final String lastActivityPreview;
  final String? lastActivityTimeLabel;
  final String todayTotalBadge;
  final int todayTotal;
  final int activeBottleneckCount;
  final bool hasRunningTimer;
  final bool isObsession;
  final bool isMaintenanceMet;
  final bool isShared;
  final Session? activeSession;
  final List<BottleneckItem> activeBottlenecks;

  const HabitChatRowPreview({
    required this.habit,
    required this.lastActivityPreview,
    required this.lastActivityTimeLabel,
    required this.todayTotalBadge,
    required this.todayTotal,
    required this.activeBottleneckCount,
    required this.hasRunningTimer,
    this.isObsession = false,
    this.isMaintenanceMet = false,
    this.isShared = false,
    this.activeSession,
    this.activeBottlenecks = const [],
  });
}

class HomeScreen extends StatefulWidget {
  final AppDatabase db;
  final GoogleCalendarService calendarService;

  const HomeScreen({
    super.key,
    required this.db,
    required this.calendarService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<HabitChatRowPreview> _rows = [];
  int _todayTotalMinutes = 0;
  List<UpcomingMilestoneEntry> _todayMilestones = const [];
  String? _obsessionHabitId;
  AppUpdateInfo? _availableUpdate;
  bool _dismissedUpdateBanner = false;
  bool _loading = true;

  // Floating bottom focus dock state
  String? _dockHabitId;
  String? _dockBottleneckId;
  int _dockDurationMin = 20; // 0 = Stopwatch
  Timer? _clockTicker;
  Timer? _periodicTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  late final ZenAccountService _accountService;
  late final AppUpdateService _updateService;

  @override
  void initState() {
    super.initState();
    _accountService = ZenAccountService(db: widget.db);
    _updateService = AppUpdateService();
    WidgetsBinding.instance.addObserver(this);
    _refreshAndSync();
    unawaited(_checkForUpdatesSilently());
    ZenWidgetService.setOnWidgetAction(_handleWidgetAction);
    NotificationService.instance.setOnTimerNotificationAction(
      _handleTimerNotificationAction,
    );
    NotificationService.instance.setOnAppLaunchEvent(_handleAppLaunchEvent);
    unawaited(NotificationService.instance.scheduleBackgroundUpdateChecks());
    unawaited(_checkPendingWidgetLaunch());
    unawaited(_checkPendingTimerNotificationLaunch());
    unawaited(_checkPendingAppLaunchEvent());

    _periodicTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _onPeriodicCheck();
    });
    _clockTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final hasActive = _rows.any(
        (r) =>
            r.activeSession != null &&
            (r.activeSession!.status == 'running' ||
                r.activeSession!.status == 'awaiting_keep_going'),
      );
      if (hasActive) {
        setState(() {});
      }
    });

    try {
      _connectivitySub =
          Connectivity().onConnectivityChanged.listen((results) {
        final hasConnection = results.any((r) => r != ConnectivityResult.none);
        if (hasConnection) {
          unawaited(widget.calendarService.syncAll());
          unawaited(_syncAccountSilently());
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    ZenWidgetService.setOnWidgetAction(null);
    NotificationService.instance.setOnTimerNotificationAction(null);
    NotificationService.instance.setOnAppLaunchEvent(null);
    WidgetsBinding.instance.removeObserver(this);
    _periodicTimer?.cancel();
    _clockTicker?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> _checkPendingAppLaunchEvent() async {
    final ev =
        await NotificationService.instance.consumePendingAppLaunchEvent();
    if (ev != null && mounted) {
      await _handleAppLaunchEvent(ev);
    }
  }

  Future<void> _handleAppLaunchEvent(AppLaunchEvent event) async {
    if (!mounted) return;
    if (event.type == 'open_update') {
      final info = _availableUpdate ?? await _updateService.checkForUpdate();
      if (info != null && mounted) {
        setState(() => _availableUpdate = info);
        await showAppUpdateSheet(
          context: context,
          info: info,
          updateService: _updateService,
        );
      }
      return;
    }
    if (event.type == 'open_deadlines') {
      await _openDeadlinesScreen();
      return;
    }
    if (event.type == 'share_images' && event.photoPaths.isNotEmpty) {
      final saved = await showShareImageToBottleneckSheet(
        context: context,
        db: widget.db,
        photoPaths: event.photoPaths,
        initialHabitId: event.habitId,
      );
      if (saved != null && mounted) {
        await _loadChatRows();
        if (!mounted) return;
        final count = event.photoPaths.length;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added ${count == 1 ? 'image' : '$count images'} to "${saved.bottleneck.title}".',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    if (event.type == 'open_invite') {
      final joinedHabitId = await showJoinSharedChatSheet(
        context: context,
        db: widget.db,
        initialTokenOrUrl: event.value,
      );
      if (joinedHabitId != null && mounted) {
        await _loadChatRows();
        if (!mounted) return;
        await Navigator.of(context).push(
          CupertinoPageRoute(
            builder: (_) => HabitChatScreen(
              db: widget.db,
              calendarService: widget.calendarService,
              habitId: joinedHabitId,
            ),
          ),
        );
        await _loadChatRows();
      }
    }
  }

  Future<void> _checkPendingTimerNotificationLaunch() async {
    final action = await NotificationService.instance
        .consumePendingTimerNotificationAction();
    if (action != null && mounted) {
      await _handleTimerNotificationAction(action);
    }
  }

  Future<void> _handleTimerNotificationAction(
    TimerNotificationAction action,
  ) async {
    await widget.db.reconcileExpiredTimedSessions();
    final habit = await widget.db.getHabitById(action.habitId);
    if (habit == null) return;

    if (action.action == 'keep_going' && action.additionalMinutes != null) {
      final mins = action.additionalMinutes!;
      final currentActive =
          await widget.db.getActiveOrKeepGoingSession(habit.id);
      if (currentActive == null || currentActive.status != 'running') {
        Session session;
        final existingSessions = await widget.db.getSessionsForHabit(habit.id);
        final targetSession = action.sessionId != null
            ? existingSessions
                .where((s) => s.id == action.sessionId)
                .firstOrNull
            : null;

        if (targetSession != null &&
            targetSession.status == 'awaiting_keep_going') {
          final res = await widget.db.keepGoingSession(
            sessionId: targetSession.id,
            additionalMinutes: mins,
          );
          session = res.session;
        } else {
          final lastBottleneckId =
              await widget.db.getLastSelectedBottleneckId(habit.id);
          session = await widget.db.startTimedSession(
            habitId: habit.id,
            title: habit.defaultSessionTitle,
            durationMinutes: mins,
            isStopwatch: false,
            bottleneckId: lastBottleneckId,
          );
        }

        if (session.activeBlockEndAt != null) {
          final targetEnd =
              DateTime.fromMillisecondsSinceEpoch(session.activeBlockEndAt!);
          await NotificationService.instance.showOngoingCountdownNotification(
            sessionId: session.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: session.title,
            targetEndAt: targetEnd,
          );
          await NotificationService.instance.scheduleBlockEndNotification(
            sessionId: session.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: session.title,
            targetEndAt: targetEnd,
            totalSessionMinutes: session.totalMinutes,
            blockMinutes: mins,
          );
        }

        unawaited(widget.calendarService.syncAll());
        unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      }
    }

    await _loadChatRows();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => HabitChatScreen(
          db: widget.db,
          calendarService: widget.calendarService,
          habitId: habit.id,
        ),
      ),
    );
    await _loadChatRows();
    await ZenWidgetService.syncFromDatabase(widget.db);
  }

  Future<void> _checkPendingWidgetLaunch() async {
    final action = await ZenWidgetService.consumePendingWidgetAction();
    if (action != null && mounted) {
      await _handleWidgetAction(action);
    }
  }

  Future<void> _handleWidgetAction(ZenWidgetAction action) async {
    await widget.db.reconcileExpiredTimedSessions();
    final habit = await widget.db.getHabitById(action.habitId);
    if (habit == null) return;

    if (action.action == 'start' &&
        action.presetMinutes != null &&
        habit.type == 'timed') {
      final existingActive =
          await widget.db.getActiveOrKeepGoingSession(habit.id);
      if (existingActive == null) {
        final presetMinutes = action.presetMinutes!;
        final isStopwatch =
            presetMinutes == DefaultHabits.stopwatchPresetValue;
        final durationMinutes = isStopwatch ? 0 : presetMinutes;
        final defaultBottleneckId =
            await widget.db.getLastSelectedBottleneckId(habit.id);
        final session = await widget.db.startTimedSession(
          habitId: habit.id,
          title: habit.defaultSessionTitle,
          durationMinutes: durationMinutes,
          isStopwatch: isStopwatch,
          bottleneckId: defaultBottleneckId,
        );

        if (!isStopwatch && session.activeBlockEndAt != null) {
          final targetEnd =
              DateTime.fromMillisecondsSinceEpoch(session.activeBlockEndAt!);
          await NotificationService.instance.showOngoingCountdownNotification(
            sessionId: session.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: session.title,
            targetEndAt: targetEnd,
          );
          await NotificationService.instance.scheduleBlockEndNotification(
            sessionId: session.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: session.title,
            targetEndAt: targetEnd,
            totalSessionMinutes: session.totalMinutes,
            blockMinutes: durationMinutes,
          );
        } else if (isStopwatch) {
          await NotificationService.instance.showOngoingStopwatchNotification(
            sessionId: session.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: session.title,
            startedAt: DateTime.fromMillisecondsSinceEpoch(session.startedAt),
          );
        }
        unawaited(widget.calendarService.syncAll());
      }
    }

    await _loadChatRows();
    await ZenWidgetService.syncFromDatabase(widget.db);

    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => HabitChatScreen(
          db: widget.db,
          calendarService: widget.calendarService,
          habitId: habit.id,
        ),
      ),
    );
    await _loadChatRows();
    await ZenWidgetService.syncFromDatabase(widget.db);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAndSync();
      unawaited(_checkForUpdatesSilently());
    }
  }

  Future<void> _onPeriodicCheck() async {
    await widget.db.reconcileExpiredTimedSessions();
    final now = DateTime.now();
    if (now.hour >= 22) {
      unawaited(widget.calendarService.syncAll(now: now));
    }
    await _loadChatRows();
  }

  Future<void> _syncAccountSilently() async {
    final res = await _accountService.syncNow();
    if (res.synced && mounted) {
      await _loadChatRows();
    }
  }

  Future<void> _checkForUpdatesSilently() async {
    final info = await _updateService.checkForUpdate();
    if (info != null && mounted) {
      setState(() => _availableUpdate = info);
      final lastNotified =
          await widget.db.getSetting('last_notified_update_version');
      if (lastNotified == null ||
          AppUpdateService.compareVersions(info.version, lastNotified) > 0) {
        await widget.db.setSetting('last_notified_update_version', info.version);
        await NotificationService.instance.showAppUpdateNotification(
          version: info.version,
          notes: info.releaseNotes,
        );
      }
    }
  }

  Future<void> _refreshAndSync() async {
    await widget.db.reconcileExpiredTimedSessions();
    unawaited(widget.calendarService.syncAll());
    await _loadChatRows();
    await _restoreOngoingTimerNotifications();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _openCreateChatSheet() async {
    final res = await showChatEditorSheet(context: context, db: widget.db);
    if (res != null && (res.saved || res.deleted)) {
      await _loadChatRows();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_syncAccountSilently());
    }
  }

  Future<void> _openEditChatSheet(Habit habit) async {
    final res = await showChatEditorSheet(
      context: context,
      db: widget.db,
      existingHabit: habit,
    );
    if (res != null && (res.saved || res.deleted)) {
      await _loadChatRows();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_syncAccountSilently());
    }
  }

  Future<void> _openChatActionsSheet(Habit habit) async {
    final isObsession = _obsessionHabitId == habit.id;
    final isTop = _rows.isNotEmpty && _rows.first.habit.id == habit.id;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.24),
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.systemBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 34,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: const Color(0x2009090B),
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    habit.name,
                    style: AppTheme.editorialItalic.copyWith(fontSize: 23),
                  ),
                  const SizedBox(height: 12),
                  if (!isTop)
                    _SheetActionTile(
                      key: const Key('chat_action_move_top'),
                      label: 'Move to top',
                      onTap: () => Navigator.of(ctx).pop('top'),
                    ),
                  _SheetActionTile(
                    key: const Key('chat_action_toggle_obsession'),
                    label: isObsession ? 'Unpin' : 'Pin',
                    onTap: () => Navigator.of(ctx).pop('obsession'),
                  ),
                  _SheetActionTile(
                    key: const Key('chat_action_edit'),
                    label: 'Edit',
                    onTap: () => Navigator.of(ctx).pop('edit'),
                  ),
                  _SheetActionTile(
                    key: const Key('chat_action_invite'),
                    label: 'Invite',
                    onTap: () => Navigator.of(ctx).pop('invite'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (action == 'top') {
      HapticFeedback.selectionClick();
      await widget.db.moveHabitToTop(habit.id);
      await _loadChatRows();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_syncAccountSilently());
    } else if (action == 'obsession') {
      HapticFeedback.selectionClick();
      await widget.db.setObsessionHabitId(isObsession ? null : habit.id);
      await _loadChatRows();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_syncAccountSilently());
    } else if (action == 'edit') {
      await _openEditChatSheet(habit);
    } else if (action == 'invite' && mounted) {
      final allBns = await widget.db.getBottlenecksForHabit(habit.id);
      if (!mounted) return;
      await showCreateSharedInviteSheet(
        context: context,
        db: widget.db,
        habit: habit,
        activeBottlenecks: allBns.where((b) => b.isActive).toList(),
        allHabitBottlenecks: allBns,
      );
      await _loadChatRows();
    }
  }

  Future<void> _restoreOngoingTimerNotifications() async {
    final topHabits = await widget.db.getTopLevelHabits();
    for (final habit in topHabits) {
      if (habit.type != 'timed') continue;
      final active = await widget.db.getActiveOrKeepGoingSession(habit.id);
      if (active != null && active.status == 'running') {
        if (!active.isStopwatch && active.activeBlockEndAt != null) {
          await NotificationService.instance.showOngoingCountdownNotification(
            sessionId: active.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: active.title,
            targetEndAt: DateTime.fromMillisecondsSinceEpoch(
              active.activeBlockEndAt!,
            ),
          );
        } else if (active.isStopwatch) {
          await NotificationService.instance.showOngoingStopwatchNotification(
            sessionId: active.id,
            habitId: habit.id,
            habitName: habit.name,
            sessionTitle: active.title,
            startedAt: DateTime.fromMillisecondsSinceEpoch(active.startedAt),
          );
        }
      }
    }
  }

  Future<void> _loadChatRows() async {
    final topHabits = await widget.db.getTopLevelHabits();
    final allHabits = await widget.db.getAllHabits();
    final sharedLinks = await widget.db.getAllSharedChatLinks();
    final obsessionId = await widget.db.getObsessionHabitId();
    final habitsById = {for (final h in allHabits) h.id: h};
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());

    final previews = <HabitChatRowPreview>[];
    int todayTotalMinutes = 0;

    for (final habit in topHabits) {
      final bottlenecks = await widget.db.getBottlenecksForHabit(habit.id);
      final activeBottlenecks = bottlenecks.where((b) => b.isActive).toList();

      if (habit.type == 'timed') {
        final sessions = await widget.db.getSessionsForHabit(habit.id);
        final todayTotal = sessions
            .where((s) => s.localDate == todayKey)
            .fold<int>(0, (sum, s) => sum + s.totalMinutes);
        todayTotalMinutes += todayTotal;
        final active = await widget.db.getActiveOrKeepGoingSession(habit.id);

        String lastPreview = activeBottlenecks.isNotEmpty
            ? activeBottlenecks.first.title
            : habit.purpose;
        String? lastTime;
        if (sessions.isNotEmpty) {
          final last = sessions.last;
          lastTime = HabitDateUtils.formatTimeShort(
            DateTime.fromMillisecondsSinceEpoch(last.startedAt),
          );
          if (last.status == 'running') {
            lastPreview = last.title;
          } else if (last.status == 'awaiting_keep_going') {
            lastPreview = '${last.title} · keep going?';
          } else if (last.localDate == todayKey) {
            lastPreview =
                '${last.title} · ${_formatDurationCompact(last.totalMinutes)}';
          } else if (activeBottlenecks.isNotEmpty) {
            lastPreview = activeBottlenecks.first.title;
          }
        }

        final isObs = obsessionId == habit.id;
        previews.add(
          HabitChatRowPreview(
            habit: habit,
            lastActivityPreview: lastPreview,
            lastActivityTimeLabel: lastTime,
            todayTotalBadge: _formatDurationCompact(todayTotal),
            todayTotal: todayTotal,
            activeBottleneckCount: activeBottlenecks.length,
            hasRunningTimer: active != null && active.status == 'running',
            isObsession: isObs,
            isMaintenanceMet:
                !isObs && habit.goal > 0 && todayTotal >= habit.goal,
            isShared: sharedLinks.containsKey(habit.id),
            activeSession: active,
            activeBottlenecks: activeBottlenecks,
          ),
        );
      } else {
        final logs = await widget.db.getRepLogsForHabitOrGroup(habit.id);
        final todayTotal = logs
            .where((r) => r.localDate == todayKey)
            .fold<int>(0, (sum, r) => sum + r.reps);

        String lastPreview = habit.purpose;
        String? lastTime;
        if (logs.isNotEmpty) {
          final last = logs.last;
          final subName = habitsById[last.habitId]?.name ?? habit.name;
          lastTime = HabitDateUtils.formatTimeShort(
            DateTime.fromMillisecondsSinceEpoch(last.loggedAt),
          );
          lastPreview = '$subName · +${last.reps} reps';
        }

        final isObs = obsessionId == habit.id;
        previews.add(
          HabitChatRowPreview(
            habit: habit,
            lastActivityPreview: lastPreview,
            lastActivityTimeLabel: lastTime,
            todayTotalBadge: '$todayTotal reps',
            todayTotal: todayTotal,
            activeBottleneckCount: activeBottlenecks.length,
            hasRunningTimer: false,
            isObsession: isObs,
            isMaintenanceMet:
                !isObs && habit.goal > 0 && todayTotal >= habit.goal,
            activeBottlenecks: activeBottlenecks,
          ),
        );
      }
    }

    // Keep pinned chat first
    if (obsessionId != null && obsessionId.isNotEmpty) {
      final obsIdx = previews.indexWhere((r) => r.habit.id == obsessionId);
      if (obsIdx > 0) {
        final obs = previews.removeAt(obsIdx);
        previews.insert(0, obs);
      }
    }

    final todayMilestones = await widget.db.getTodayMilestones();

    // Ensure dock selection points to a valid timed chat & bottleneck
    String? nextDockHabit = _dockHabitId;
    String? nextDockBn = _dockBottleneckId;
    final timedRows = previews.where((r) => r.habit.type == 'timed').toList();
    if (timedRows.isNotEmpty) {
      final found = timedRows.where((r) => r.habit.id == nextDockHabit).firstOrNull;
      final targetRow = found ?? timedRows.first;
      nextDockHabit = targetRow.habit.id;
      final hasBn = nextDockBn != null &&
          targetRow.activeBottlenecks.any((b) => b.id == nextDockBn);
      if (!hasBn) {
        final lastBn =
            await widget.db.getLastSelectedBottleneckId(targetRow.habit.id);
        nextDockBn = lastBn ?? targetRow.activeBottlenecks.firstOrNull?.id;
      }
    }

    if (mounted) {
      setState(() {
        _rows = previews;
        _todayTotalMinutes = todayTotalMinutes;
        _todayMilestones = todayMilestones;
        _obsessionHabitId = obsessionId;
        _dockHabitId = nextDockHabit;
        _dockBottleneckId = nextDockBn;
        _loading = false;
      });
    }
  }

  String _formatTotalHours(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    final h = (safe ~/ 60).toString().padLeft(2, '0');
    final m = (safe % 60).toString().padLeft(2, '0');
    return '$h:$m HR';
  }

  String _formatDurationCompact(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }

  Future<void> _openDeadlinesScreen() async {
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => DeadlinesScreen(
          db: widget.db,
          calendarService: widget.calendarService,
          onChanged: () async {
            await _loadChatRows();
            unawaited(_syncAccountSilently());
          },
        ),
      ),
    );
    await _loadChatRows();
  }

  Future<void> _openFloatingWrapped() async {
    HapticFeedback.selectionClick();
    await showFloatingWrappedOverlay(context: context, db: widget.db);
    await _loadChatRows();
  }

  Future<void> _toggleTodayDeadline(
    UpcomingMilestoneEntry entry,
    bool completed,
  ) async {
    final updated = await widget.db.toggleBottleneckMilestone(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
      milestoneId: entry.milestone.id,
      completed: completed,
    );
    final shared = await widget.db.getSharedChatLink(entry.habit.id);
    if (updated != null && shared != null) {
      unawaited(
        _accountService.pushSharedBottleneckEdit(
          habitId: entry.habit.id,
          bottleneck: updated,
        ),
      );
    }
    final freshToday = await widget.db.getTodayMilestones();
    if (mounted) {
      setState(() => _todayMilestones = freshToday);
    }
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _markTodayDeadlineNotCompleted(
    UpcomingMilestoneEntry entry,
  ) async {
    final updated = await widget.db.setBottleneckMilestoneNotCompleted(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
      milestoneId: entry.milestone.id,
      notCompleted: true,
    );
    final shared = await widget.db.getSharedChatLink(entry.habit.id);
    if (updated != null && shared != null) {
      unawaited(
        _accountService.pushSharedBottleneckEdit(
          habitId: entry.habit.id,
          bottleneck: updated,
        ),
      );
    }
    final freshToday = await widget.db.getTodayMilestones();
    if (mounted) {
      setState(() => _todayMilestones = freshToday);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Moved to Not completed'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: Colors.white,
            onPressed: () async {
              await widget.db.setBottleneckMilestoneNotCompleted(
                habitId: entry.habit.id,
                bottleneckId: entry.bottleneck.id,
                milestoneId: entry.milestone.id,
                notCompleted: false,
              );
              final restored = await widget.db.getTodayMilestones();
              if (mounted) setState(() => _todayMilestones = restored);
            },
          ),
        ),
      );
    }
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _rescheduleTodayDeadline(UpcomingMilestoneEntry entry) async {
    final now = DateTime.now();
    DateTime current;
    try {
      current = HabitDateUtils.parseLocalDateKey(entry.milestone.dueDateKey);
    } catch (_) {
      current = now;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (ctx, child) => Theme(data: AppTheme.currentTheme, child: child!),
    );
    if (picked == null || !mounted) return;
    final newKey = HabitDateUtils.toLocalDateKey(picked);
    if (newKey == entry.milestone.dueDateKey) return;
    final updatedMs = entry.bottleneck.milestones
        .map(
          (m) => m.id == entry.milestone.id
              ? m.copyWith(
                  dueDateKey: newKey,
                  updatedAtMs: DateTime.now().millisecondsSinceEpoch,
                )
              : m,
        )
        .toList();
    final updated = await widget.db.updateBottleneck(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
      milestones: updatedMs,
    );
    final shared = await widget.db.getSharedChatLink(entry.habit.id);
    if (updated != null && shared != null) {
      unawaited(
        _accountService.pushSharedBottleneckEdit(
          habitId: entry.habit.id,
          bottleneck: updated,
        ),
      );
    }
    await _loadChatRows();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _openDeadlineBottleneck(UpcomingMilestoneEntry entry) async {
    final accent = GoogleCalendarColors.byId(entry.habit.calendarColorId).color;
    final sharedLink = await widget.db.getSharedChatLink(entry.habit.id);
    final trackerNotes = await widget.db.getTrackerNotesForBottleneck(
      entry.habit.id,
      entry.bottleneck.id,
    );
    if (!mounted) return;
    final res = await Navigator.of(context).push<BottleneckPageResult>(
      CupertinoPageRoute(
        builder: (_) => BottleneckPageScreen(
          habitName: entry.habit.name,
          accentColor: accent,
          existing: entry.bottleneck,
          canArchive: !(sharedLink?.isMember ?? false),
          completedTrackerNotes: trackerNotes,
          onPollRemote: sharedLink == null
              ? null
              : () async {
                  await _accountService.pullSharedSpaceNow(entry.habit.id);
                  return widget.db.getBottleneckById(
                    entry.habit.id,
                    entry.bottleneck.id,
                  );
                },
          onAutoSave: (title, solutionNotes, photoPaths, milestones) async {
            final cleanTitle = title.trim();
            if (cleanTitle.isEmpty) return;
            final updated = await widget.db.updateBottleneck(
              habitId: entry.habit.id,
              bottleneckId: entry.bottleneck.id,
              title: cleanTitle,
              solutionNotes: solutionNotes,
              photoPaths: photoPaths,
              milestones: milestones,
            );
            if (updated != null && sharedLink != null) {
              unawaited(
                _accountService.pushSharedBottleneckEdit(
                  habitId: entry.habit.id,
                  bottleneck: updated,
                ),
              );
            }
            unawaited(_syncAccountSilently());
          },
        ),
      ),
    );
    if (res != null && !res.discardChanges) {
      BottleneckItem? updated;
      if (res.archived) {
        updated = await widget.db.updateBottleneck(
          habitId: entry.habit.id,
          bottleneckId: entry.bottleneck.id,
          isArchived: true,
        );
      } else if (res.setOvercome != null) {
        updated = await widget.db.updateBottleneck(
          habitId: entry.habit.id,
          bottleneckId: entry.bottleneck.id,
          isOvercome: res.setOvercome!,
        );
      } else if (!res.alreadySaved && res.title.trim().isNotEmpty) {
        updated = await widget.db.updateBottleneck(
          habitId: entry.habit.id,
          bottleneckId: entry.bottleneck.id,
          title: res.title.trim(),
          solutionNotes: res.solutionNotes,
          photoPaths: res.photoPaths,
          milestones: res.milestones,
        );
      }
      if (updated != null && sharedLink != null) {
        unawaited(
          _accountService.pushSharedBottleneckEdit(
            habitId: entry.habit.id,
            bottleneck: updated,
          ),
        );
      }
    }
    await _loadChatRows();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _openDockBottleneckPicker() async {
    HapticFeedback.selectionClick();
    final timedRows = _rows.where((r) => r.habit.type == 'timed').toList();
    if (timedRows.isEmpty) return;

    final picked = await showModalBottomSheet<({String habitId, String? bnId})>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.24),
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.systemBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.65,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 34,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: const Color(0x2009090B),
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Choose bottleneck',
                      style: AppTheme.editorialItalic.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          for (final row in timedRows) ...[
                            if (row.activeBottlenecks.isEmpty)
                              _PickerRow(
                                color: GoogleCalendarColors.byId(
                                  row.habit.calendarColorId,
                                ).color,
                                title: row.habit.name,
                                selected: _dockHabitId == row.habit.id &&
                                    _dockBottleneckId == null,
                                onTap: () => Navigator.of(ctx).pop((
                                  habitId: row.habit.id,
                                  bnId: null,
                                )),
                              )
                            else
                              for (final bn in row.activeBottlenecks)
                                _PickerRow(
                                  color: GoogleCalendarColors.byId(
                                    row.habit.calendarColorId,
                                  ).color,
                                  title: bn.title,
                                  subtitle: row.habit.name,
                                  selected: _dockHabitId == row.habit.id &&
                                      _dockBottleneckId == bn.id,
                                  onTap: () => Navigator.of(ctx).pop((
                                    habitId: row.habit.id,
                                    bnId: bn.id,
                                  )),
                                ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _dockHabitId = picked.habitId;
        _dockBottleneckId = picked.bnId;
      });
      await widget.db
          .setLastSelectedBottleneckId(picked.habitId, picked.bnId);
    }
  }

  Future<void> _startFromDock() async {
    final targetRow = _rows
            .where((r) => r.habit.id == _dockHabitId && r.habit.type == 'timed')
            .firstOrNull ??
        _rows.where((r) => r.habit.type == 'timed').firstOrNull;
    if (targetRow == null) {
      await _openCreateChatSheet();
      return;
    }

    HapticFeedback.mediumImpact();
    final isStopwatch = _dockDurationMin == 0;
    final durMins = isStopwatch ? 0 : _dockDurationMin;
    final bn = targetRow.activeBottlenecks
        .where((b) => b.id == _dockBottleneckId)
        .firstOrNull;
    final sessionTitle = bn?.title ?? targetRow.habit.defaultSessionTitle;

    final session = await widget.db.startTimedSession(
      habitId: targetRow.habit.id,
      title: sessionTitle,
      durationMinutes: durMins,
      isStopwatch: isStopwatch,
      bottleneckId: bn?.id,
    );

    if (!isStopwatch && session.activeBlockEndAt != null) {
      final targetEnd =
          DateTime.fromMillisecondsSinceEpoch(session.activeBlockEndAt!);
      await NotificationService.instance.showOngoingCountdownNotification(
        sessionId: session.id,
        habitId: targetRow.habit.id,
        habitName: targetRow.habit.name,
        sessionTitle: session.title,
        targetEndAt: targetEnd,
      );
      await NotificationService.instance.scheduleBlockEndNotification(
        sessionId: session.id,
        habitId: targetRow.habit.id,
        habitName: targetRow.habit.name,
        sessionTitle: session.title,
        targetEndAt: targetEnd,
        totalSessionMinutes: session.totalMinutes,
        blockMinutes: durMins,
      );
    } else if (isStopwatch) {
      await NotificationService.instance.showOngoingStopwatchNotification(
        sessionId: session.id,
        habitId: targetRow.habit.id,
        habitName: targetRow.habit.name,
        sessionTitle: session.title,
        startedAt: DateTime.fromMillisecondsSinceEpoch(session.startedAt),
      );
    }

    await _loadChatRows();
    unawaited(widget.calendarService.syncAll());
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _plus10ActiveSession(HabitChatRowPreview activeRow) async {
    final session = activeRow.activeSession;
    if (session == null || session.isStopwatch) return;
    HapticFeedback.selectionClick();
    final res = await widget.db.keepGoingSession(
      sessionId: session.id,
      additionalMinutes: 10,
    );
    if (res.session.activeBlockEndAt != null) {
      final targetEnd =
          DateTime.fromMillisecondsSinceEpoch(res.session.activeBlockEndAt!);
      await NotificationService.instance.showOngoingCountdownNotification(
        sessionId: res.session.id,
        habitId: activeRow.habit.id,
        habitName: activeRow.habit.name,
        sessionTitle: res.session.title,
        targetEndAt: targetEnd,
      );
      await NotificationService.instance.scheduleBlockEndNotification(
        sessionId: res.session.id,
        habitId: activeRow.habit.id,
        habitName: activeRow.habit.name,
        sessionTitle: res.session.title,
        targetEndAt: targetEnd,
        totalSessionMinutes: res.session.totalMinutes,
        blockMinutes: 10,
      );
    }
    await _loadChatRows();
    unawaited(widget.calendarService.syncAll());
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  Future<void> _finishActiveSession(HabitChatRowPreview activeRow) async {
    final session = activeRow.activeSession;
    if (session == null) return;
    HapticFeedback.mediumImpact();
    await NotificationService.instance.cancelSessionNotification(session.id);
    if (session.status == 'awaiting_keep_going') {
      await widget.db.closeSession(session.id);
    } else if (session.isStopwatch) {
      await widget.db.finishStopwatchSession(sessionId: session.id);
    } else {
      await widget.db.stopTimedSessionEarly(sessionId: session.id);
    }
    await _loadChatRows();
    unawaited(widget.calendarService.syncAll());
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_syncAccountSilently());
  }

  ({String clock, double progress}) _computeActiveClock(Session s) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (s.isStopwatch) {
      final sec = math.max(0, (nowMs - s.startedAt) ~/ 1000);
      final mm = (sec ~/ 60).toString().padLeft(2, '0');
      final ss = (sec % 60).toString().padLeft(2, '0');
      return (clock: '$mm:$ss', progress: 0.0);
    }
    if (s.status == 'awaiting_keep_going' || s.activeBlockEndAt == null) {
      return (clock: '00:00', progress: 1.0);
    }
    final remSec = math.max(0, ((s.activeBlockEndAt! - nowMs) / 1000).ceil());
    final mm = (remSec ~/ 60).toString().padLeft(2, '0');
    final ss = (remSec % 60).toString().padLeft(2, '0');
    final totalSec = math.max(60, s.totalMinutes * 60);
    final elapsed = math.max(0, totalSec - remSec);
    return (clock: '$mm:$ss', progress: (elapsed / totalSec).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final activeRow = _rows
        .where(
          (r) =>
              r.activeSession != null &&
              (r.activeSession!.status == 'running' ||
                  r.activeSession!.status == 'awaiting_keep_going'),
        )
        .firstOrNull;

    final dockRow = _rows
            .where((r) => r.habit.id == _dockHabitId && r.habit.type == 'timed')
            .firstOrNull ??
        _rows.where((r) => r.habit.type == 'timed').firstOrNull;
    final dockBn = dockRow?.activeBottlenecks
        .where((b) => b.id == _dockBottleneckId)
        .firstOrNull;
    final dockColor = activeRow != null
        ? GoogleCalendarColors.byId(activeRow.habit.calendarColorId).color
        : (dockRow != null
            ? GoogleCalendarColors.byId(dockRow.habit.calendarColorId).color
            : GoogleCalendarColors.v5Palette.first.color);

    final activeClock = activeRow?.activeSession != null
        ? _computeActiveClock(activeRow!.activeSession!)
        : null;

    final maxToday = _rows.fold<int>(
      60,
      (m, r) => r.todayTotal > m ? r.todayTotal : m,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: _loading
            ? const Center(child: CupertinoActivityIndicator(radius: 13))
            : Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: _refreshAndSync,
                    color: AppTheme.labelPrimary,
                    backgroundColor: AppTheme.systemBackground,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        // 1. Minimal Galerie Chroma Header: ZEN wordmark + optical-middle HH:MM HR + Settings sliders icon
                        SliverToBoxAdapter(
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Semantics(
                                    header: true,
                                    label: 'Zen',
                                    child: ColorFiltered(
                                      key: const Key('zen_title_wordmark'),
                                      colorFilter: const ColorFilter.mode(
                                        Color(0xFF09090B),
                                        BlendMode.srcIn,
                                      ),
                                      child: Image.asset(
                                        'assets/images/zen_wordmark.png',
                                        height: 22,
                                        fit: BoxFit.contain,
                                        filterQuality: FilterQuality.high,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  // Today's hours optically centered at middle height of ZEN (+2px nudge), opens Floating Wrap-Up!
                                  Expanded(
                                    child: GestureDetector(
                                      key: const Key('home_wrapped_button'),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _openFloatingWrapped,
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          _formatTotalHours(_todayTotalMinutes),
                                          key: const Key(
                                            'zen_total_hours_label',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.kicker.copyWith(
                                            fontSize: 12.5,
                                            height: 1.0,
                                            letterSpacing: 1.1,
                                            color: AppTheme.labelSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  ChromaPillButton(
                                    key: const Key('home_settings_button'),
                                    iconOnly: true,
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        CupertinoPageRoute(
                                          builder: (_) => SettingsScreen(
                                            db: widget.db,
                                            calendarService:
                                                widget.calendarService,
                                          ),
                                        ),
                                      );
                                      await _refreshAndSync();
                                    },
                                    child: const ChromaSlidersIcon(size: 17),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Update banner if a new release is available
                        if (_availableUpdate != null && !_dismissedUpdateBanner)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                              child: Container(
                                key: const Key('home_update_banner'),
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  10,
                                  12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.pillFill,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${AppBrand.appName} ${_availableUpdate!.version} ready',
                                            style: AppTheme.headline.copyWith(
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Tap to update without losing data',
                                            style: AppTheme.caption1,
                                          ),
                                        ],
                                      ),
                                    ),
                                    ChromaPillButton(
                                      key: const Key('home_update_now_button'),
                                      solid: true,
                                      onTap: () => showAppUpdateSheet(
                                        context: context,
                                        info: _availableUpdate!,
                                        updateService: _updateService,
                                      ),
                                      child: const Text('Update'),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => setState(
                                        () => _dismissedUpdateBanner = true,
                                      ),
                                      icon: const Icon(
                                        CupertinoIcons.xmark,
                                        size: 14,
                                        color: Color(0xFF767676),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // 2. Today's 3D Interactive Deadline Cards Deck (only Today/Overdue!)
                        if (_todayMilestones.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 2, 24, 34),
                              child: ChromaDeadlineDeck(
                                key: const Key('home_upcoming_deadlines_strip'),
                                entries: _todayMilestones,
                                onToggleComplete: _toggleTodayDeadline,
                                onMarkNotCompleted:
                                    _markTodayDeadlineNotCompleted,
                                onOpen: _openDeadlineBottleneck,
                                onReschedule: _rescheduleTodayDeadline,
                                onTapEmpty: _openDeadlinesScreen,
                              ),
                            ),
                          ),

                        // 3. Alternating Left/Right Proportional Solid Chat Squares (Zero rank numbers!)
                        if (_rows.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('No chats yet', style: AppTheme.title3),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tap + below to create your first focus chat.',
                                    style: AppTheme.subheadline,
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 180),
                            sliver: SliverList.separated(
                              itemCount: _rows.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 26),
                              itemBuilder: (context, idx) {
                                final row = _rows[idx];
                                final col = GoogleCalendarColors.byId(
                                  row.habit.calendarColorId,
                                );
                                final pct = row.habit.goal > 0
                                    ? ((row.todayTotal / row.habit.goal) * 100)
                                        .clamp(0, 100)
                                        .round()
                                    : 0;
                                final ratio = row.todayTotal > 0
                                    ? (row.todayTotal / maxToday)
                                        .clamp(0.0, 1.0)
                                    : 0.0;
                                final sqSize =
                                    (26.0 + math.pow(ratio, 0.72) * 52.0);
                                final isAlt = idx % 2 == 1;

                                return _ChromaGalleryChatItem(
                                  key: Key('habit_row_${row.habit.id}'),
                                  row: row,
                                  colorSpec: col,
                                  squareSize: sqSize,
                                  pct: pct,
                                  goalLabel: row.habit.type == 'timed'
                                      ? _formatDurationCompact(row.habit.goal)
                                      : '${row.habit.goal} reps',
                                  isRightAligned: isAlt,
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      CupertinoPageRoute(
                                        builder: (_) => HabitChatScreen(
                                          db: widget.db,
                                          calendarService:
                                              widget.calendarService,
                                          habitId: row.habit.id,
                                        ),
                                      ),
                                    );
                                    await _loadChatRows();
                                  },
                                  onLongPress: () =>
                                      _openChatActionsSheet(row.habit),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 4. Pinned Floating Frosted Capsule Bar / Running Bottom Time-Measure Dock
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ChromaFloatingBottomDock(
                      bottleneckLabel:
                          dockBn?.title ?? dockRow?.habit.name ?? 'Focus',
                      chatColor: dockColor,
                      selectedMinutes: _dockDurationMin,
                      showPlusButton: true,
                      onPickBottleneck: _openDockBottleneckPicker,
                      onStart: _startFromDock,
                      onSelectDuration: (mins) {
                        HapticFeedback.selectionClick();
                        setState(() => _dockDurationMin = mins);
                      },
                      onAddChat: _openCreateChatSheet,
                      isRunning: activeRow != null && activeClock != null,
                      isStopwatch: activeRow?.activeSession?.isStopwatch ?? false,
                      isAwaitingKeepGoing:
                          activeRow?.activeSession?.status ==
                              'awaiting_keep_going',
                      runningLabel: activeRow?.activeSession?.title ??
                          activeRow?.habit.name ??
                          '',
                      runningClockText: activeClock?.clock ?? '00:00',
                      progressFraction: activeClock?.progress ?? 0.0,
                      onTapRunning: activeRow == null
                          ? null
                          : () async {
                              await Navigator.of(context).push(
                                CupertinoPageRoute(
                                  builder: (_) => HabitChatScreen(
                                    db: widget.db,
                                    calendarService: widget.calendarService,
                                    habitId: activeRow.habit.id,
                                  ),
                                ),
                              );
                              await _loadChatRows();
                            },
                      onPlus10: activeRow == null
                          ? null
                          : () => _plus10ActiveSession(activeRow),
                      onFinish: activeRow == null
                          ? null
                          : () => _finishActiveSession(activeRow),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ChromaGalleryChatItem extends StatelessWidget {
  final HabitChatRowPreview row;
  final GoogleCalendarColor colorSpec;
  final double squareSize;
  final int pct;
  final String goalLabel;
  final bool isRightAligned;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ChromaGalleryChatItem({
    super.key,
    required this.row,
    required this.colorSpec,
    required this.squareSize,
    required this.pct,
    required this.goalLabel,
    required this.isRightAligned,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final square = AnimatedContainer(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      width: squareSize,
      height: squareSize,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: colorSpec.color,
        borderRadius: BorderRadius.circular(2),
        boxShadow: [
          BoxShadow(
            color: colorSpec.color.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      alignment: Alignment.bottomRight,
      child: squareSize >= 40
          ? Text(
              '$pct%',
              style: AppTheme.kicker.copyWith(
                fontSize: 9.5,
                height: 1.0,
                color: colorSpec.ink.withValues(alpha: 0.90),
              ),
            )
          : null,
    );

    final copy = Expanded(
      child: Column(
        crossAxisAlignment:
            isRightAligned ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: isRightAligned
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: [
              if (row.hasRunningTimer)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(right: 7),
                  decoration: const BoxDecoration(
                    color: AppTheme.chromaGreen,
                    shape: BoxShape.circle,
                  ),
                ),
              Flexible(
                child: Text(
                  row.habit.name,
                  textAlign: isRightAligned ? TextAlign.right : TextAlign.left,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.title2.copyWith(
                    fontSize: 22,
                    height: 1.15,
                  ),
                ),
              ),
              if (row.isShared)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    CupertinoIcons.person_2,
                    size: 13.5,
                    color: AppTheme.labelSecondary,
                  ),
                ),
              if (row.isObsession)
                Padding(
                  key: Key('obsession_star_${row.habit.id}'),
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    CupertinoIcons.pin_fill,
                    size: 12.5,
                    color: AppTheme.labelSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: row.todayTotalBadge.toUpperCase()),
                TextSpan(
                  text: ' · ${goalLabel.toUpperCase()}',
                  style: TextStyle(
                    color: AppTheme.labelSecondary.withValues(alpha: 0.50),
                  ),
                ),
              ],
            ),
            textAlign: isRightAligned ? TextAlign.right : TextAlign.left,
            style: AppTheme.kicker.copyWith(
              fontSize: 10.2,
              color: AppTheme.labelSecondary,
            ),
          ),
        ],
      ),
    );

    return ZenPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      pressedScale: 0.985,
      child: Padding(
        padding: EdgeInsets.only(left: isRightAligned ? 16 : 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: isRightAligned
              ? [copy, const SizedBox(width: 18), square]
              : [square, const SizedBox(width: 18), copy],
        ),
      ),
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _SheetActionTile({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
        child: Text(
          label,
          style: AppTheme.reading,
        ),
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  final Color color;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _PickerRow({
    required this.color,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.reading.copyWith(fontSize: 16),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.kicker.copyWith(fontSize: 9.5),
                    ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                CupertinoIcons.checkmark,
                size: 16,
                color: Color(0xFF09090B),
              ),
          ],
        ),
      ),
    );
  }
}
