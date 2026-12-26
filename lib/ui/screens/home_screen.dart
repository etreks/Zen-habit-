import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/services/app_update_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/screens/habit_chat_screen.dart';
import 'package:habit_chats/ui/screens/settings_screen.dart';
import 'package:habit_chats/ui/screens/weekly_wrapped_screen.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/update_dialog.dart';

class HabitChatRowPreview {
  final Habit habit;
  final String lastActivityPreview;
  final String? lastActivityTimeLabel;
  final String todayTotalBadge;
  final int todayTotal;
  final int activeBottleneckCount;
  final bool hasRunningTimer;

  const HabitChatRowPreview({
    required this.habit,
    required this.lastActivityPreview,
    required this.lastActivityTimeLabel,
    required this.todayTotalBadge,
    required this.todayTotal,
    required this.activeBottleneckCount,
    required this.hasRunningTimer,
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
      Session session;
      final existingSessions = await widget.db.getSessionsForHabit(habit.id);
      final targetSession = action.sessionId != null
          ? existingSessions
              .where((s) => s.id == action.sessionId)
              .firstOrNull
          : null;

      if (targetSession != null) {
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

        previews.add(
          HabitChatRowPreview(
            habit: habit,
            lastActivityPreview: lastPreview,
            lastActivityTimeLabel: lastTime,
            todayTotalBadge: _formatDurationCompact(todayTotal),
            todayTotal: todayTotal,
            activeBottleneckCount: activeBottlenecks.length,
            hasRunningTimer: active != null && active.status == 'running',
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

        previews.add(
          HabitChatRowPreview(
            habit: habit,
            lastActivityPreview: lastPreview,
            lastActivityTimeLabel: lastTime,
            todayTotalBadge: '$todayTotal reps',
            todayTotal: todayTotal,
            activeBottleneckCount: activeBottlenecks.length,
            hasRunningTimer: false,
          ),
        );
      }
    }

    final hasUnreadWrapped =
        await WeeklyWrappedService.hasUnreadWeeklyUpdate(widget.db);

    if (mounted) {
      setState(() {
        _rows = previews;
        _todayTotalMinutes = todayTotalMinutes;
        _hasUnreadWrapped = hasUnreadWrapped;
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

  Future<void> _toggleThemeMode() async {
    AppTheme.toggleThemeMode();
    await widget.db.setSetting(
      AppTheme.themeModeSettingKey,
      AppTheme.isDark ? 'dark' : 'light',
    );
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isDark = AppTheme.isDark;

    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      floatingActionButton: _loading
          ? null
          : FloatingActionButton(
              key: const Key('home_add_chat_fab'),
              onPressed: _openCreateChatSheet,
              backgroundColor: AppTheme.labelPrimary,
              foregroundColor: AppTheme.systemBackground,
              elevation: 2,
              shape: const CircleBorder(),
              tooltip: 'New chat',
              child: const Icon(CupertinoIcons.add, size: 22),
            ),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 13))
          : RefreshIndicator(
              onRefresh: _refreshAndSync,
              color: AppTheme.labelPrimary,
              backgroundColor: AppTheme.secondarySystemBackground,
              child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // Minimal single-row Zen header: ZEN + Date on left, Theme & Settings on right
                SliverToBoxAdapter(
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Semantics(
                                  label: 'Zen',
                                  header: true,
                                  child: Image.asset(
                                    'assets/images/zen_wordmark.png',
                                    key: const Key('zen_title_wordmark'),
                                    height: 30,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.centerLeft,
                                    filterQuality: FilterQuality.high,
                                    color: AppTheme.labelPrimary,
                                    colorBlendMode: BlendMode.srcIn,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    _formatTotalHours(_todayTotalMinutes),
                                    key: const Key('zen_total_hours_label'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.caption1.copyWith(
                                      fontSize: 13,
                                      color: AppTheme.labelTertiary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Weekly Wrap-Up nested-circles entry (permanent, 1-tap anytime; subtle dot on weekly update)
                          Semantics(
                            button: true,
                            label: _hasUnreadWrapped
                                ? 'Open Weekly Wrap-Up (new week ready)'
                                : 'Open Weekly Wrap-Up',
                            child: GestureDetector(
                              key: const Key('home_wrapped_button'),
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        WeeklyWrappedScreen(db: widget.db),
                                  ),
                                );
                                await _loadChatRows();
                              },
                              child: SizedBox(
                                width: 36,
                                height: 36,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color:
                                            AppTheme.secondarySystemBackground,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppTheme.cardBorder,
                                          width: 1,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: CustomPaint(
                                        size: const Size(17, 17),
                                        painter: _NestedCirclesIconPainter(
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                    ),
                                    if (_hasUnreadWrapped)
                                      Positioned(
                                        right: 0,
                                        top: 0,
                                        child: Container(
                                          key: const Key(
                                            'home_wrapped_unread_dot',
                                          ),
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: AppTheme.systemGreen,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppTheme.systemBackground,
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
                          const SizedBox(width: 8),
                          // Light / Dark mode toggle button
                          Semantics(
                            button: true,
                            label: isDark
                                ? 'Switch to light mode'
                                : 'Switch to dark mode',
                            child: GestureDetector(
                              key: const Key('theme_toggle_button'),
                              onTap: _toggleThemeMode,
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppTheme.secondarySystemBackground,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.cardBorder,
                                    width: 1,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  isDark
                                      ? CupertinoIcons.sun_max
                                      : CupertinoIcons.moon,
                                  size: 16,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            key: const Key('home_settings_button'),
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SettingsScreen(
                                    db: widget.db,
                                    calendarService: widget.calendarService,
                                  ),
                                ),
                              );
                              await _refreshAndSync();
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppTheme.secondarySystemBackground,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.cardBorder,
                                  width: 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                CupertinoIcons.slider_horizontal_3,
                                size: 16,
                                color: AppTheme.labelSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Clean hairline separating header from full-bleed chat list
                SliverToBoxAdapter(
                  child: Divider(
                    height: 0.75,
                    thickness: 0.75,
                    color: AppTheme.separator,
                  ),
                ),

                // Quiet Swiss in-app update banner when a newer release is available
                if (_availableUpdate != null && !_dismissedUpdateBanner)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
                      child: Container(
                        key: const Key('home_update_banner'),
                        padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
                        decoration: BoxDecoration(
                          color: AppTheme.secondarySystemBackground,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppTheme.cardBorderStrong,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Zen ${_availableUpdate!.version} available',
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
                                  fontFamily: AppTheme.headingFont,
                                  fontWeight: FontWeight.w500,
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
                                  color: AppTheme.labelTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Full-bleed chat-style list (no outer box; strict 20px / 74px / right-20px alignment)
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
                else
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
                              onLongPress: () => _openEditChatSheet(row.habit),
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
                  ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 96),
                ),
              ],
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
                          child: Text(
                            habit.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.headline.copyWith(
                              fontSize: 16,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
