import 'dart:async';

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
import 'package:habit_chats/data/services/concentration_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/screens/deadlines_screen.dart';
import 'package:habit_chats/ui/screens/habit_chat_screen.dart';
import 'package:habit_chats/ui/screens/settings_screen.dart';
import 'package:habit_chats/ui/screens/weekly_wrapped_screen.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/now_playing_orb.dart';
import 'package:habit_chats/ui/widgets/particle_wave_glyph.dart';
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
  final Session? activeSession;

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
    this.activeSession,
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
  bool _hasUnreadWrapped = false;
  DailyConcentrationSnapshot? _concentration;
  List<UpcomingMilestoneEntry> _upcomingMilestones = const [];
  String? _obsessionHabitId;
  AppUpdateInfo? _availableUpdate;
  bool _dismissedUpdateBanner = false;
  bool _loading = true;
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
    unawaited(_checkPendingWidgetLaunch());
    unawaited(_checkPendingTimerNotificationLaunch());

    _periodicTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _onPeriodicCheck();
    });

    try {
      _connectivitySub =
          Connectivity().onConnectivityChanged.listen((results) {
        final hasConnection =
            results.any((r) => r != ConnectivityResult.none);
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
    WidgetsBinding.instance.removeObserver(this);
    _periodicTimer?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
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
        // Automatically start under this chat's last-chosen default bottleneck!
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
    if (res.synced && (res.mergedChats > 0 || res.mergedSessions > 0) && mounted) {
      await _loadChatRows();
    }
  }

  Future<void> _checkForUpdatesSilently() async {
    final info = await _updateService.checkForUpdate();
    if (info != null && mounted) {
      setState(() => _availableUpdate = info);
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
      barrierColor: Colors.black.withValues(alpha: 0.36),
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.systemBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 34,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: AppTheme.quaternarySystemFill,
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    habit.name,
                    style: AppBrand.isNow
                        ? AppTheme.editorialItalic.copyWith(fontSize: 22)
                        : AppTheme.title2.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 14),
                  if (!isTop) ...[
                    _SheetActionTile(
                      key: const Key('chat_action_move_top'),
                      icon: CupertinoIcons.arrow_up_to_line,
                      label: 'Move to top',
                      onTap: () => Navigator.of(ctx).pop('top'),
                    ),
                    const SizedBox(height: 4),
                  ],
                  _SheetActionTile(
                    key: const Key('chat_action_toggle_obsession'),
                    icon: isObsession
                        ? CupertinoIcons.pin_slash
                        : CupertinoIcons.pin_fill,
                    label: isObsession ? 'Unpin chat' : 'Pin chat',
                    onTap: () => Navigator.of(ctx).pop('obsession'),
                  ),
                  const SizedBox(height: 4),
                  _SheetActionTile(
                    key: const Key('chat_action_edit'),
                    icon: CupertinoIcons.pencil,
                    label: 'Edit chat',
                    onTap: () => Navigator.of(ctx).pop('edit'),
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
      unawaited(_syncAccountSilently());
    } else if (action == 'edit') {
      await _openEditChatSheet(habit);
    }
  }

  Future<void> _openConcentrationSheet() async {
    final snap = _concentration;
    if (snap == null) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.36),
      builder: (ctx) {
        final stateLabel = snap.focusState == FocusState.particle
            ? 'Particle — concentrated'
            : (snap.focusState == FocusState.wave
                ? 'Wave — scattered'
                : 'No focus yet today');
        return ZenGlassContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          blurSigma: 26,
          topBorderOnly: true,
          showShadow: true,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ParticleWaveGlyph(
                        state: snap.focusState,
                        color: AppBrand.isNow
                            ? AppTheme.nowOrange
                            : AppTheme.labelPrimary,
                        width: 24,
                        height: 16,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        stateLabel,
                        style: AppBrand.isNow
                            ? AppTheme.editorialItalic.copyWith(fontSize: 22)
                            : AppTheme.title3,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatTotalHours(snap.todayTotalMinutes),
                              style: AppTheme.title2.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'of ${_formatDurationCompact(snap.dailyTargetMinutes)} target',
                              style: AppTheme.caption1,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatDurationCompact(
                                snap.longestObsessionStretchMinutes,
                              ),
                              style: AppTheme.title2.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              snap.obsessionHabitName != null
                                  ? 'Deepest · ${snap.obsessionHabitName}'
                                  : 'Deepest stretch',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.caption1,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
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
    final obsessionId = await widget.db.getObsessionHabitId();
    final habitsById = {for (final h in allHabits) h.id: h};
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());

    final previews = <HabitChatRowPreview>[];
    int todayTotalMinutes = 0;

    for (final habit in topHabits) {
      final bottlenecks = await widget.db.getBottlenecksForHabit(habit.id);
      final activeBottlenecks =
          bottlenecks.where((b) => !b.isOvercome).toList();

      if (habit.type == 'timed') {
        final sessions = await widget.db.getSessionsForHabit(habit.id);
        final todayTotal = sessions
            .where((s) => s.localDate == todayKey)
            .fold<int>(0, (sum, s) => sum + s.totalMinutes);
        todayTotalMinutes += todayTotal;
        final active =
            await widget.db.getActiveOrKeepGoingSession(habit.id);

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
            lastPreview = '${last.title} · ${_formatDurationCompact(last.totalMinutes)}';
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
            isMaintenanceMet: !isObs && habit.goal > 0 && todayTotal >= habit.goal,
            activeSession: active,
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
          ),
        );
      }
    }

    final hasUnreadWrapped =
        await WeeklyWrappedService.hasUnreadWeeklyUpdate(widget.db);
    final concentration = await ConcentrationService.computeToday(widget.db);
    final upcoming = await widget.db.getUpcomingMilestones();

    if (mounted) {
      setState(() {
        _rows = previews;
        _todayTotalMinutes = todayTotalMinutes;
        _hasUnreadWrapped = hasUnreadWrapped;
        _concentration = concentration;
        _upcomingMilestones = upcoming;
        _obsessionHabitId = obsessionId;
        _loading = false;
      });
    }
  }

  String _formatTotalHours(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    final h = (safe ~/ 60).toString().padLeft(2, '0');
    final m = (safe % 60).toString().padLeft(2, '0');
    return '$h:$m hr';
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

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isDark = AppTheme.isDark;
    final activeRow = _rows
        .where((r) =>
            r.activeSession != null &&
            (r.activeSession!.status == 'running' ||
                r.activeSession!.status == 'awaiting_keep_going'))
        .firstOrNull;
    final showMiniPlayer = AppBrand.isNow && activeRow != null && !_loading;

    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      floatingActionButton: _loading
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: showMiniPlayer ? 74 : 4),
              child: ZenPressable(
                key: const Key('home_add_chat_fab'),
                onTap: _openCreateChatSheet,
                pressedScale: 0.92,
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppBrand.isNow
                        ? AppTheme.nowOrange
                        : AppTheme.labelPrimary,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.42 : 0.16,
                        ),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Icon(
                    CupertinoIcons.add,
                    size: 22,
                    color: AppBrand.isNow
                        ? AppTheme.nowCream
                        : AppTheme.systemBackground,
                  ),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 13))
          : Stack(
              children: [
                RefreshIndicator(
                  onRefresh: _refreshAndSync,
                  color: AppTheme.labelPrimary,
                  backgroundColor: AppTheme.secondarySystemBackground,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                // Subtle Apple Glass top header
                SliverToBoxAdapter(
                  child: ZenGlassContainer(
                    borderRadius: BorderRadius.zero,
                    blurSigma: 22,
                    borderColor: Colors.transparent,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          16,
                          20,
                          AppBrand.isNow ? 16 : 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: AppBrand.isNow
                                      ? Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Text(
                                              'Now',
                                              key: const Key('now_title_wordmark'),
                                              style: AppTheme.editorialItalic
                                                  .copyWith(fontSize: 34),
                                            ),
                                            const SizedBox(width: 9),
                                            Container(
                                              width: 1.5,
                                              height: 20,
                                              color: AppTheme.labelPrimary,
                                            ),
                                            const SizedBox(width: 9),
                                            Flexible(
                                              child: Text(
                                                AppBrand.tagline,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTheme.caption2.copyWith(
                                                  fontSize: 11.5,
                                                  color: AppTheme.labelSecondary,
                                                  letterSpacing: -0.1,
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Semantics(
                                              label: 'Zen',
                                              header: true,
                                              child: Image.asset(
                                                'assets/images/zen_wordmark.png',
                                                key: const Key(
                                                  'zen_title_wordmark',
                                                ),
                                                height: 28,
                                                fit: BoxFit.contain,
                                                alignment: Alignment.centerLeft,
                                                filterQuality:
                                                    FilterQuality.high,
                                                color: AppTheme.labelPrimary,
                                                colorBlendMode: BlendMode.srcIn,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Flexible(
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 2,
                                                ),
                                                child: Text(
                                                  _formatTotalHours(
                                                    _todayTotalMinutes,
                                                  ),
                                                  key: const Key(
                                                    'zen_total_hours_label',
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTheme.caption1
                                                      .copyWith(
                                                    fontSize: 13,
                                                    color:
                                                        AppTheme.labelSecondary,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (_concentration != null) ...[
                                              const SizedBox(width: 8),
                                              GestureDetector(
                                                key: const Key(
                                                  'home_particle_wave_glyph',
                                                ),
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onTap: _openConcentrationSheet,
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 3,
                                                  ),
                                                  child: ParticleWaveGlyph(
                                                    state: _concentration!
                                                        .focusState,
                                                    color: _concentration!
                                                                .focusState ==
                                                            FocusState.particle
                                                        ? AppTheme.labelPrimary
                                                        : AppTheme
                                                            .labelSecondary,
                                                    width: 18,
                                                    height: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                ),
                                const SizedBox(width: 10),
                                // Weekly Wrap-Up nested-circles (uncircled, Row 8 pure B&W)
                                Semantics(
                                  button: true,
                                  label: _hasUnreadWrapped
                                      ? 'Open Weekly Wrap-Up (new week ready)'
                                      : 'Open Weekly Wrap-Up',
                                  child: ZenPressable(
                                    key: const Key('home_wrapped_button'),
                                    pressedScale: 0.88,
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => WeeklyWrappedScreen(
                                            db: widget.db,
                                          ),
                                        ),
                                      );
                                      await _loadChatRows();
                                    },
                                    child: SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Center(
                                            child: CustomPaint(
                                              size: const Size(18, 18),
                                              painter:
                                                  _NestedCirclesIconPainter(
                                                color: AppTheme.labelPrimary,
                                              ),
                                            ),
                                          ),
                                          if (_hasUnreadWrapped)
                                            Positioned(
                                              right: 3,
                                              top: 3,
                                              child: Container(
                                                key: const Key(
                                                  'home_wrapped_unread_dot',
                                                ),
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: AppTheme.systemGreen,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: AppTheme
                                                        .systemBackground,
                                                    width: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Deadlines page button (replaces light/dark toggle)
                                Semantics(
                                  button: true,
                                  label: 'Open Deadlines',
                                  child: ZenPressable(
                                    key: const Key('home_deadlines_button'),
                                    pressedScale: 0.88,
                                    onTap: _openDeadlinesScreen,
                                    child: SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Center(
                                            child: Icon(
                                              CupertinoIcons.calendar,
                                              size: 18,
                                              color: AppTheme.labelPrimary,
                                            ),
                                          ),
                                          if (_upcomingMilestones.any(
                                            (m) => m.daysUntilDue <= 0,
                                          ))
                                            Positioned(
                                              right: 3,
                                              top: 3,
                                              child: Container(
                                                key: const Key(
                                                  'home_deadlines_due_dot',
                                                ),
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: _upcomingMilestones
                                                          .any(
                                                    (m) => m.daysUntilDue < 0,
                                                  )
                                                      ? AppTheme.systemRed
                                                      : AppTheme.labelPrimary,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: AppTheme
                                                        .systemBackground,
                                                    width: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Settings sliders (uncircled)
                                ZenPressable(
                                  key: const Key('home_settings_button'),
                                  pressedScale: 0.88,
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => SettingsScreen(
                                          db: widget.db,
                                          calendarService:
                                              widget.calendarService,
                                        ),
                                      ),
                                    );
                                    await _refreshAndSync();
                                  },
                                  child: SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: Icon(
                                      CupertinoIcons.slider_horizontal_3,
                                      size: 18,
                                      color: AppTheme.labelPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (AppBrand.isNow) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    _formatTotalHours(_todayTotalMinutes),
                                    key: const Key('zen_total_hours_label'),
                                    style: AppTheme.caption1.copyWith(
                                      fontSize: 13,
                                      color: AppTheme.labelSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (_concentration != null) ...[
                                    const SizedBox(width: 10),
                                    GestureDetector(
                                      key: const Key(
                                        'home_particle_wave_glyph',
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _openConcentrationSheet,
                                      child: ParticleWaveGlyph(
                                        state: _concentration!.focusState,
                                        color: _concentration!.focusState ==
                                                FocusState.particle
                                            ? AppTheme.nowOrange
                                            : AppTheme.labelTertiary,
                                        width: 20,
                                        height: 13,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Frameless Swiss deadline line (aligned with header, no clunky gray box)
                if (_upcomingMilestones.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                      child: ZenPressable(
                        key: const Key('home_upcoming_deadlines_strip'),
                        pressedScale: 0.985,
                        onTap: _openDeadlinesScreen,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _upcomingMilestones.first.daysUntilDue <
                                          0
                                      ? AppTheme.systemRed
                                      : GoogleCalendarColors.byId(
                                          _upcomingMilestones
                                              .first.habit.calendarColorId,
                                        ).color,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Up next  ',
                                        style: AppTheme.caption1.copyWith(
                                          fontSize: 12.5,
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                      TextSpan(
                                        text: _upcomingMilestones
                                                .first.milestone.note
                                                .trim()
                                                .isNotEmpty
                                            ? _upcomingMilestones
                                                .first.milestone.note
                                                .trim()
                                            : _upcomingMilestones
                                                .first.bottleneck.title,
                                        style: AppTheme.caption1.copyWith(
                                          fontSize: 13,
                                          fontFamily: AppTheme.headingFont,
                                          fontWeight: FontWeight.w500,
                                          color: AppTheme.labelPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                BottleneckMilestone.formatDaysLabel(
                                  _upcomingMilestones.first.daysUntilDue,
                                ),
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 12,
                                  fontFamily: AppTheme.headingFont,
                                  color:
                                      _upcomingMilestones.first.daysUntilDue < 0
                                          ? AppTheme.systemRed
                                          : (_upcomingMilestones
                                                      .first.daysUntilDue ==
                                                  0
                                              ? AppTheme.labelPrimary
                                              : AppTheme.labelSecondary),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (_upcomingMilestones.length > 1) ...[
                                const SizedBox(width: 5),
                                Text(
                                  '+${_upcomingMilestones.length - 1}',
                                  style: AppTheme.caption2.copyWith(
                                    color: AppTheme.labelSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(width: 4),
                              Icon(
                                CupertinoIcons.chevron_right,
                                size: 12,
                                color: AppTheme.labelSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Subtle Apple Glass update banner when a newer release is available
                if (_availableUpdate != null && !_dismissedUpdateBanner)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: ZenGlassContainer(
                        key: const Key('home_update_banner'),
                        borderRadius: BorderRadius.circular(18),
                        blurSigma: 20,
                        showShadow: true,
                        padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${AppBrand.appName} ${_availableUpdate!.version} available',
                                    style: AppTheme.headline.copyWith(
                                      fontSize: 14,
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
                            FilledButton(
                              key: const Key('home_update_now_button'),
                              onPressed: () => showAppUpdateSheet(
                                context: context,
                                info: _availableUpdate!,
                                updateService: _updateService,
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.labelPrimary,
                                foregroundColor: AppTheme.systemBackground,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Update',
                                style: AppTheme.caption1.copyWith(
                                  fontWeight: FontWeight.w400,
                                  color: AppTheme.systemBackground,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => setState(
                                () => _dismissedUpdateBanner = true,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  CupertinoIcons.xmark,
                                  size: 14,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Empty state or Responsive Solid Color Blocks (Zen) / Editorial Rows (Now)
                if (_rows.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'No chats yet',
                              style: AppTheme.headline,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tap + to create your first focus chat.',
                              textAlign: TextAlign.center,
                              style: AppTheme.subheadline,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (AppBrand.isNow)
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final row = _rows[index];
                        final calendarColor = GoogleCalendarColors.byId(
                          row.habit.calendarColorId,
                        ).color;
                        final isLast = index == _rows.length - 1;

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ZenChatRow(
                              key: Key('habit_row_${row.habit.id}'),
                              row: row,
                              calendarColor: calendarColor,
                              onTap: () async {
                                await Navigator.of(context).push(
                                  CupertinoPageRoute(
                                    builder: (_) => HabitChatScreen(
                                      db: widget.db,
                                      calendarService: widget.calendarService,
                                      habitId: row.habit.id,
                                    ),
                                  ),
                                );
                                await _loadChatRows();
                              },
                              onLongPress: () =>
                                  _openChatActionsSheet(row.habit),
                            ),
                            if (!isLast)
                              Divider(
                                height: 0.75,
                                thickness: 0.75,
                                indent: 74,
                                endIndent: 20,
                                color: AppTheme.separator,
                              ),
                          ],
                        );
                      },
                      childCount: _rows.length,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final cols = width >= 960
                              ? 3
                              : (width >= 600 ? 2 : 1);
                          const gap = 12.0;
                          final itemWidth =
                              (width - (gap * (cols - 1))) / cols;

                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (int i = 0; i < _rows.length; i++)
                                SizedBox(
                                  width: itemWidth,
                                  child: ZenFadeSlideIn(
                                    index: i,
                                    child: _ZenColorBlockCard(
                                      key: Key('habit_row_${_rows[i].habit.id}'),
                                      row: _rows[i],
                                      blockColor: _blockFillColor(
                                        _rows[i].habit.calendarColorId,
                                        GoogleCalendarColors.byId(
                                          _rows[i].habit.calendarColorId,
                                        ).color,
                                      ),
                                      goalLabel: _rows[i].habit.type == 'timed'
                                          ? _formatDurationCompact(
                                              _rows[i].habit.goal,
                                            )
                                          : '${_rows[i].habit.goal} reps',
                                      onTap: () async {
                                        await Navigator.of(context).push(
                                          CupertinoPageRoute(
                                            builder: (_) => HabitChatScreen(
                                              db: widget.db,
                                              calendarService:
                                                  widget.calendarService,
                                              habitId: _rows[i].habit.id,
                                            ),
                                          ),
                                        );
                                        await _loadChatRows();
                                      },
                                      onLongPress: () =>
                                          _openChatActionsSheet(_rows[i].habit),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 120),
                ),
              ],
            ),
            ),
            if (showMiniPlayer)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: NowMiniPlayerBar(
                    trackTitle: activeRow.activeSession!.title,
                    artistName: activeRow.habit.name,
                    chatColor: GoogleCalendarColors.byId(
                      activeRow.habit.calendarColorId,
                    ).color,
                    timeLabel: activeRow.todayTotalBadge,
                    isRunning: activeRow.hasRunningTimer,
                    onTap: () async {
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
                  ),
                ),
              ),
          ],
        ),
    );
  }
  static Color _blockFillColor(String colorId, Color fallback) => fallback;
}

/// Solid Color-Field Editorial Chat Block for Zen v4.0.0 (Row 8 — Lineless Pure B&W).
/// Pure #FFFFFF single ink across all blocks, Helvetica Neue Medium title,
/// zero internal horizontal rules, white pushpin icon on pinned chat,
/// and 2-column footer: Goal (left) -> Today (right-most aligned).
class _ZenColorBlockCard extends StatelessWidget {
  final HabitChatRowPreview row;
  final Color blockColor;
  final String goalLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ZenColorBlockCard({
    super.key,
    required this.row,
    required this.blockColor,
    required this.goalLabel,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final habit = row.habit;
    final goal = habit.goal > 0 ? habit.goal : 1;
    final progress = (row.todayTotal / goal).clamp(0.0, 1.0);
    final useDarkInk = blockColor.computeLuminance() > 0.44;
    final ink = useDarkInk ? const Color(0xFF111111) : Colors.white;
    final mutedInk = ink.withValues(alpha: useDarkInk ? 0.68 : 0.78);
    final topLift = Color.lerp(blockColor, Colors.white, 0.11)!;
    final bottomShade = Color.lerp(blockColor, Colors.black, 0.15)!;

    return ZenPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      pressedScale: 0.982,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: blockColor.withValues(alpha: 0.22),
              blurRadius: 18,
              spreadRadius: -4,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [topLift, blockColor, bottomShade],
                stops: const [0.0, 0.45, 1.0],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: useDarkInk ? 0.40 : 0.24),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                // Top glass specular sheen (glossy liquid-glass reflection)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.18),
                            Colors.white.withValues(alpha: 0.05),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.09),
                          ],
                          stops: const [0.0, 0.26, 0.54, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                // Soft top-left specular bloom
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.78, -1.15),
                          radius: 1.35,
                          colors: [
                            Colors.white.withValues(alpha: 0.14),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Crisp inner top-edge specular hairline
                Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
                  height: 1,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.0),
                            Colors.white.withValues(alpha: 0.48),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          habit.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.title2.copyWith(
                            fontSize: 21.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.5,
                            height: 1.15,
                            color: ink,
                          ),
                        ),
                      ),
                      if (row.hasRunningTimer || row.isObsession) ...[
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (row.hasRunningTimer)
                              Container(
                                width: 9,
                                height: 9,
                                margin: EdgeInsets.only(
                                  right: row.isObsession ? 8 : 0,
                                  top: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4ADE80),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ink,
                                    width: 1.6,
                                  ),
                                ),
                              ),
                            if (row.isObsession)
                              Padding(
                                key: Key('obsession_star_${habit.id}'),
                                padding: const EdgeInsets.only(top: 3),
                                child: Transform.rotate(
                                  angle: 0.72,
                                  child: Icon(
                                    CupertinoIcons.pin_fill,
                                    size: 16,
                                    color: ink.withValues(alpha: 0.92),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 28),
                  // Strict 2-column footer: Goal (left) -> Today (right-most aligned)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Goal',
                              style: AppTheme.caption2.copyWith(
                                fontSize: 11,
                                color: mutedInk,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              goalLabel,
                              style: AppTheme.body.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                                color: ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Today',
                            style: AppTheme.caption2.copyWith(
                              fontSize: 11,
                              color: mutedInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                row.todayTotalBadge,
                                style: AppTheme.body.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (row.isMaintenanceMet) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  CupertinoIcons.checkmark,
                                  size: 12,
                                  color: ink,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Subtle bottom progress thread
            SizedBox(
              height: 2.5,
              width: double.infinity,
              child: ColoredBox(
                color: ink.withValues(alpha: 0.14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: progress),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    builder: (context, val, _) {
                      return FractionallySizedBox(
                        widthFactor: val,
                        heightFactor: 1.0,
                        child: ColoredBox(color: ink),
                      );
                    },
                  ),
                ),
              ),
            ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ZenChatRow extends StatelessWidget {
  final HabitChatRowPreview row;
  final Color calendarColor;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ZenChatRow({
    super.key,
    required this.row,
    required this.calendarColor,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final habit = row.habit;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Pure solid circle in the exact Google Calendar event block color
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: calendarColor,
                      ),
                    ),
                    if (row.hasRunningTimer)
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: AppTheme.systemGreen,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.systemBackground,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // Chat-style two-tier hierarchy: Title <-> Time on top, Description <-> Count on bottom
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  habit.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppBrand.isNow
                                      ? AppTheme.editorialItalic.copyWith(
                                          fontSize: 21,
                                          height: 1.12,
                                        )
                                      : AppTheme.headline.copyWith(
                                          fontSize: 16,
                                          height: 1.25,
                                        ),
                                ),
                              ),
                              if (row.isObsession) ...[
                                const SizedBox(width: 5),
                                Text(
                                  '★',
                                  key: Key('obsession_star_${habit.id}'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppBrand.isNow
                                        ? AppTheme.nowOrange
                                        : AppTheme.labelPrimary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (row.isMaintenanceMet) ...[
                          Icon(
                            CupertinoIcons.checkmark,
                            size: 12,
                            color: AppTheme.systemGreen,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          row.todayTotalBadge,
                          style: AppTheme.caption1.copyWith(
                            fontSize: 13,
                            fontFamily: row.todayTotal > 0
                                ? AppTheme.headingFont
                                : AppTheme.bodyFont,
                            color: row.hasRunningTimer
                                ? AppTheme.systemGreen
                                : (row.todayTotal > 0
                                    ? AppTheme.labelPrimary
                                    : AppTheme.labelTertiary),
                            fontWeight: row.todayTotal > 0
                                ? FontWeight.w500
                                : FontWeight.w400,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    if (row.lastActivityPreview.isNotEmpty ||
                        row.activeBottleneckCount > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              row.lastActivityPreview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.subheadline.copyWith(
                                fontSize: 13.5,
                                height: 1.32,
                                color: row.hasRunningTimer
                                    ? AppTheme.systemGreen
                                    : AppTheme.labelSecondary,
                              ),
                            ),
                          ),
                          if (row.activeBottleneckCount > 0) ...[
                            const SizedBox(width: 10),
                            Container(
                              constraints: const BoxConstraints(
                                minWidth: 20,
                                minHeight: 18,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.tertiarySystemBackground,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${row.activeBottleneckCount}',
                                style: AppTheme.caption2.copyWith(
                                  color: AppTheme.labelSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NestedCirclesIconPainter extends CustomPainter {
  final Color color;

  const _NestedCirclesIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final cx = size.width / 2;
    final bottom = size.height - 1.0;

    final outerR = (size.height - 2.0) / 2;
    final midR = outerR * 0.66;
    final innerR = outerR * 0.34;

    canvas.drawCircle(Offset(cx, bottom - outerR), outerR, paint);
    canvas.drawCircle(Offset(cx, bottom - midR), midR, paint);
    canvas.drawCircle(Offset(cx, bottom - innerR), innerR, paint);
  }

  @override
  bool shouldRepaint(covariant _NestedCirclesIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SheetActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SheetActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppTheme.labelPrimary),
            const SizedBox(width: 14),
            Text(
              label,
              style: AppTheme.headline.copyWith(fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
