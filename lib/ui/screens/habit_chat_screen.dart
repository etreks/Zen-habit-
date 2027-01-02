import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/models/shared_chat.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/screens/habit_info_screen.dart';
import 'package:habit_chats/ui/widgets/bottlenecks_tab_view.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';
import 'package:habit_chats/ui/widgets/shared_invite_sheet.dart';
import 'package:habit_chats/ui/widgets/zen_auto_list_formatter.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:habit_chats/ui/widgets/zen_rich_text_controller.dart';

enum _ChatSection { tracker, bottlenecks }

class HabitChatScreen extends StatefulWidget {
  final AppDatabase db;
  final GoogleCalendarService calendarService;
  final String habitId;

  const HabitChatScreen({
    super.key,
    required this.db,
    required this.calendarService,
    required this.habitId,
  });

  @override
  State<HabitChatScreen> createState() => _HabitChatScreenState();
}

class _HabitChatScreenState extends State<HabitChatScreen>
    with WidgetsBindingObserver {
  Habit? _habit;
  Map<String, Habit> _habitsById = {};
  List<Session> _sessions = [];
  List<RepLog> _repLogs = [];
  Session? _activeSession;
  int? _activeStopwatchBlockStartMs;
  bool _tickInFlight = false;

  List<BottleneckItem> _bottlenecks = [];
  Map<String, int> _bottleneckMinutes = {};
  Map<String, String> _sessionNotes = {};
  bool _didInitialScrollToToday = false;
  String? _selectedBottleneckId;
  String? _pinnedBottleneckId;
  SharedChatLink? _sharedLink;
  _ChatSection _section = _ChatSection.tracker;

  late TextEditingController _sessionTitleController;
  int _selectedPreset = 10;
  Timer? _ticker;
  Timer? _sharedPollTimer;
  bool _sharedPollInFlight = false;
  String? _selectedSubHabitId;
  bool _isSubmittingTimedAction = false;

  final ScrollController _scrollController = ScrollController();
  late final PageController _sectionPageController;
  late final ZenAccountService _accountService;

  @override
  void initState() {
    super.initState();
    _accountService = ZenAccountService(db: widget.db);
    _sectionPageController = PageController(initialPage: _section.index);
    WidgetsBinding.instance.addObserver(this);
    _sessionTitleController = TextEditingController();
    _loadInitial();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _onTick();
    });
    _sharedPollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_sharedLink != null && !_sharedPollInFlight) {
        unawaited(_pollSharedChatLive());
      }
    });
  }

  Future<void> _pollSharedChatLive() async {
    final habit = _habit;
    if (habit == null || _sharedLink == null || _sharedPollInFlight) return;
    _sharedPollInFlight = true;
    try {
      final updatedSpace = await _accountService.pullSharedSpaceNow(habit.id);
      if (updatedSpace != null && mounted) {
        await _refreshMessages();
      }
    } finally {
      _sharedPollInFlight = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _sharedPollTimer?.cancel();
    _sessionTitleController.dispose();
    _scrollController.dispose();
    _sectionPageController.dispose();
    super.dispose();
  }

  void _switchSection(_ChatSection target) {
    if (_section != target) {
      setState(() => _section = target);
    }
    if (_sectionPageController.hasClients) {
      _sectionPageController.animateToPage(
        target.index,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reconcileAndRefresh();
    }
  }

  List<int> _parsePresets(String presetsJson) {
    try {
      final list = jsonDecode(presetsJson) as List<dynamic>;
      return list.map((e) => (e as num).toInt()).toList();
    } catch (_) {
      return const [10, 20, 30, 40];
    }
  }

  BottleneckItem? get _selectedBottleneck {
    final id = _selectedBottleneckId;
    if (id == null) return null;
    for (final b in _bottlenecks) {
      if (b.id == id && b.isActive) return b;
    }
    return null;
  }

  Future<void> _loadInitial() async {
    await widget.db.reconcileExpiredTimedSessions();
    final prevHabit = _habit;
    final habit = await widget.db.getHabitById(widget.habitId);
    if (habit == null) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }

    final allHabits = await widget.db.getAllHabits();
    final habitsById = {for (final h in allHabits) h.id: h};
    final subs = habit.isGroup
        ? await widget.db.getSubHabits(habit.id)
        : <Habit>[];
    final lastBottleneckId =
        await widget.db.getLastSelectedBottleneckId(habit.id);

    final presets = _parsePresets(habit.presetsJson);
    if (_sessionTitleController.text.isEmpty ||
        (prevHabit != null &&
            _sessionTitleController.text.trim() ==
                prevHabit.defaultSessionTitle.trim())) {
      _sessionTitleController.text = habit.defaultSessionTitle;
    }

    if (mounted) {
      setState(() {
        _habit = habit;
        _habitsById = habitsById;
        _selectedBottleneckId = lastBottleneckId;
        if (presets.isNotEmpty && !presets.contains(_selectedPreset)) {
          _selectedPreset = presets.first;
        }
        if (subs.isNotEmpty && _selectedSubHabitId == null) {
          _selectedSubHabitId = subs.first.id;
        }
      });
    }

    await _refreshMessages(scrollToBottom: true);
    unawaited(_syncAccountSilently());
  }

  Future<void> _syncAccountSilently() async {
    final accRes = await _accountService.syncNow();
    if (accRes.synced &&
        (accRes.mergedChats > 0 || accRes.mergedSessions > 0) &&
        mounted) {
      await _refreshMessages();
    }
  }

  Future<void> _reconcileAndRefresh() async {
    await widget.db.reconcileExpiredTimedSessions();
    await _refreshMessages();
    unawaited(_syncAccountSilently());
  }

  Future<void> _onTick() async {
    if (!mounted || _habit == null || _tickInFlight) return;
    if (_habit!.type != 'timed') return;

    final prevSession = _activeSession;
    if (prevSession == null) return;

    _tickInFlight = true;
    try {
      final prevStatus = prevSession.status;
      await widget.db.reconcileExpiredTimedSessions();
      if (!mounted || _habit == null) return;
      final latestActive =
          await widget.db.getActiveOrKeepGoingSession(_habit!.id);
      if (!mounted) return;
      if (latestActive?.status != _activeSession?.status ||
          latestActive?.id != _activeSession?.id) {
        if (prevStatus == 'running' &&
            (latestActive == null ||
                latestActive.status == 'awaiting_keep_going')) {
          unawaited(_triggerHapticComplete());
          unawaited(
            NotificationService.instance.cancelOngoingNotification(
              prevSession.id,
            ),
          );
          unawaited(ZenWidgetService.syncFromDatabase(widget.db));
          unawaited(_accountService.syncNow());
        }
        await _refreshMessages(scrollToBottom: true);
      } else {
        setState(() {
          _activeSession = latestActive;
        });
      }
    } finally {
      _tickInFlight = false;
    }
  }

  Future<void> _triggerHapticComplete() async {
    await NotificationService.instance.triggerBlockEndHaptic();
    unawaited(HapticFeedback.heavyImpact());
  }

  Future<void> _refreshMessages({bool scrollToBottom = false}) async {
    final habit = await widget.db.getHabitById(widget.habitId);
    if (habit == null) return;
    final allHabits = await widget.db.getAllHabits();
    final habitsById = {for (final h in allHabits) h.id: h};
    final bottlenecks = await widget.db.getBottlenecksForHabit(habit.id);
    final bottleneckMinutes =
        await widget.db.getBottleneckMinutesForHabit(habit.id);
    final sharedLink = await widget.db.getSharedChatLink(habit.id);

    // Always stay in sync with the persisted last-chosen default bottleneck
    final persistedDefaultId =
        await widget.db.getLastSelectedBottleneckId(habit.id);
    String? validSelectedId = persistedDefaultId;
    if (validSelectedId != null &&
        !bottlenecks.any((b) => b.id == validSelectedId && b.isActive)) {
      validSelectedId = null;
    }
    var validPinnedId = await widget.db.getPinnedBottleneckId(habit.id);
    if (validPinnedId != null &&
        !bottlenecks.any((b) => b.id == validPinnedId && b.isActive)) {
      validPinnedId = null;
    }

    if (habit.type == 'timed') {
      final sessions = await widget.db.getSessionsForHabit(habit.id);
      final sessionNotes = await widget.db.getSessionNotesForHabit(habit.id);
      final active = await widget.db.getActiveOrKeepGoingSession(habit.id);
      int? stopwatchBlockStart;
      if (active != null) {
        final blocks = await widget.db.getBlocksForSession(active.id);
        if (blocks.isNotEmpty) {
          stopwatchBlockStart = blocks.last.startedAt;
        }
      }
      if (mounted) {
        setState(() {
          _habit = habit;
          _habitsById = habitsById;
          _sessions = sessions;
          _sessionNotes = sessionNotes;
          _activeSession = active;
          _activeStopwatchBlockStartMs = stopwatchBlockStart;
          _bottlenecks = bottlenecks;
          _bottleneckMinutes = bottleneckMinutes;
          _selectedBottleneckId = validSelectedId;
          _pinnedBottleneckId = validPinnedId;
          _sharedLink = sharedLink;
        });
      }
    } else {
      final logs = await widget.db.getRepLogsForHabitOrGroup(habit.id);
      if (mounted) {
        setState(() {
          _habit = habit;
          _habitsById = habitsById;
          _repLogs = logs;
          _bottlenecks = bottlenecks;
          _bottleneckMinutes = bottleneckMinutes;
          _selectedBottleneckId = validSelectedId;
          _pinnedBottleneckId = validPinnedId;
          _sharedLink = sharedLink;
        });
      }
    }

    if ((scrollToBottom || !_didInitialScrollToToday) &&
        _section == _ChatSection.tracker) {
      final shouldJump = !_didInitialScrollToToday;
      _didInitialScrollToToday = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients) return;
        final target = _scrollController.position.maxScrollExtent;
        if (shouldJump) {
          _scrollController.jumpTo(target);
        } else {
          _scrollController.animateTo(
            target,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  Future<void> _selectBottleneck(String? bottleneckId) async {
    final habit = _habit;
    if (habit == null) return;
    await widget.db.setLastSelectedBottleneckId(habit.id, bottleneckId);
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_accountService.syncNow());
    if (!mounted) return;
    setState(() {
      _selectedBottleneckId = bottleneckId;
    });
  }

  Future<void> _openBottleneckPickerSheet(Color habitColor) async {
    final active = _bottlenecks.where((b) => b.isActive).toList();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.36),
      builder: (ctx) {
        return ZenGlassContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          blurSigma: 26,
          topBorderOnly: true,
          showShadow: true,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
                  const SizedBox(height: 16),
                  Text('Choose bottleneck', style: AppTheme.title3),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (int i = 0; i < active.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 0.75,
                                thickness: 0.75,
                                color: AppTheme.separator,
                              ),
                            InkWell(
                              key: Key('pick_bottleneck_${active[i].id}'),
                              onTap: () => Navigator.of(ctx).pop(active[i].id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: habitColor,
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Text(
                                        active[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.body,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    if (_selectedBottleneckId ==
                                        active[i].id) ...[
                                      Icon(
                                        CupertinoIcons.checkmark,
                                        size: 16,
                                        color: AppTheme.labelPrimary,
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      BottleneckItem.formatDedicatedTime(
                                        _bottleneckMinutes[active[i].id] ?? 0,
                                      ),
                                      style: AppTheme.caption1.copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (chosen != null) {
      await _selectBottleneck(chosen.isEmpty ? null : chosen);
    }
  }

  Future<void> _handleStartTimedSession() async {
    final habit = _habit;
    if (habit == null || _isSubmittingTimedAction) return;
    _isSubmittingTimedAction = true;

    try {
      final isStopwatch = _selectedPreset == DefaultHabits.stopwatchPresetValue;
      final durationMinutes = isStopwatch ? 0 : _selectedPreset;
      final selectedBottleneck = _selectedBottleneck;
      final customTitle = selectedBottleneck != null
          ? selectedBottleneck.title
          : (_sessionTitleController.text.trim().isEmpty
              ? habit.defaultSessionTitle
              : _sessionTitleController.text.trim());

      final session = await widget.db.startTimedSession(
        habitId: habit.id,
        title: customTitle,
        durationMinutes: durationMinutes,
        isStopwatch: isStopwatch,
        bottleneckId: selectedBottleneck?.id,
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

      await _refreshMessages(scrollToBottom: true);
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_accountService.syncNow());
      unawaited(widget.calendarService.syncAll());
      } finally {
      _isSubmittingTimedAction = false;
    }
  }

  Future<void> _handleFinishStopwatch() async {
    final active = _activeSession;
    if (active == null || _isSubmittingTimedAction) return;
    _isSubmittingTimedAction = true;
    try {
      await widget.db.finishStopwatchSession(sessionId: active.id);
      await NotificationService.instance.cancelSessionNotification(active.id);
      await _refreshMessages(scrollToBottom: true);
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_accountService.syncNow());
      unawaited(widget.calendarService.syncAll());
    } finally {
      _isSubmittingTimedAction = false;
    }
  }

  Future<void> _handleStopGymSession() async {
    final active = _activeSession;
    if (active == null || _isSubmittingTimedAction) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final blockStartMs = _activeStopwatchBlockStartMs ?? active.startedAt;
    final elapsedSec =
        ((nowMs - blockStartMs) / 1000).clamp(0, 86400).toInt();
    final elapsedMin = elapsedSec ~/ 60;
    final remSec = elapsedSec % 60;
    final saveMins = elapsedMin < 1 ? 1 : (elapsedSec / 60).round();
    final elapsedText = elapsedMin >= 60
        ? '${elapsedMin ~/ 60}h ${elapsedMin % 60}m'
        : '${elapsedMin}m ${remSec}s';
    final chatTitle = _habit?.name ?? 'Focus';

    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text('Stop $chatTitle Session?'),
        message: Text('Elapsed so far: $elapsedText'),
        actions: [
          CupertinoActionSheetAction(
            key: const Key('gym_stop_save_action'),
            onPressed: () => Navigator.of(ctx).pop('save'),
            child: Text('Finish & Save ($saveMins min)'),
          ),
          CupertinoActionSheetAction(
            key: const Key('gym_stop_discard_action'),
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop('discard'),
            child: const Text('Discard Session'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: const Text('Keep Running'),
        ),
      ),
    );

    if (action == null || !mounted || _isSubmittingTimedAction) return;
    _isSubmittingTimedAction = true;
    try {
      if (action == 'save') {
        await widget.db.stopTimedSessionEarly(sessionId: active.id);
        await NotificationService.instance.cancelSessionNotification(active.id);
        await _refreshMessages(scrollToBottom: true);
        unawaited(ZenWidgetService.syncFromDatabase(widget.db));
        unawaited(_accountService.syncNow());
        unawaited(widget.calendarService.syncAll());
      } else if (action == 'discard') {
        await widget.db.discardTimedSession(sessionId: active.id);
        await _accountService.recordDeletedSessionId(active.id);
        await NotificationService.instance.cancelSessionNotification(active.id);
        await _refreshMessages(scrollToBottom: true);
        unawaited(ZenWidgetService.syncFromDatabase(widget.db));
        unawaited(_accountService.syncNow());
        unawaited(widget.calendarService.syncAll());
      }
    } finally {
      _isSubmittingTimedAction = false;
    }
  }

  Future<void> _handleKeepGoing(
    int additionalMinutes, {
    bool isStopwatch = false,
  }) async {
    final active = _activeSession;
    final habit = _habit;
    if (active == null || habit == null || _isSubmittingTimedAction) return;
    _isSubmittingTimedAction = true;
    try {
      await NotificationService.instance.cancelSessionNotification(active.id);
      final result = await widget.db.keepGoingSession(
        sessionId: active.id,
        additionalMinutes: additionalMinutes,
        isStopwatch: isStopwatch,
      );

      if (isStopwatch) {
        final blocks = await widget.db.getBlocksForSession(result.session.id);
        final blockStartMs = blocks.isNotEmpty
            ? blocks.last.startedAt
            : result.session.startedAt;
        await NotificationService.instance.showOngoingStopwatchNotification(
          sessionId: result.session.id,
          habitId: habit.id,
          habitName: habit.name,
          sessionTitle: result.session.title,
          startedAt: DateTime.fromMillisecondsSinceEpoch(blockStartMs),
        );
      } else if (result.session.activeBlockEndAt != null) {
        final targetEnd = DateTime.fromMillisecondsSinceEpoch(
          result.session.activeBlockEndAt!,
        );
        await NotificationService.instance.showOngoingCountdownNotification(
          sessionId: result.session.id,
          habitId: habit.id,
          habitName: habit.name,
          sessionTitle: result.session.title,
          targetEndAt: targetEnd,
        );
        await NotificationService.instance.scheduleBlockEndNotification(
          sessionId: result.session.id,
          habitId: habit.id,
          habitName: habit.name,
          sessionTitle: result.session.title,
          targetEndAt: targetEnd,
          totalSessionMinutes: result.session.totalMinutes,
          blockMinutes: additionalMinutes,
        );
      }

      await _refreshMessages(scrollToBottom: true);
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_accountService.syncNow());
      unawaited(widget.calendarService.syncAll());
    } finally {
      _isSubmittingTimedAction = false;
    }
  }

  Future<void> _handleCloseKeepGoingSession() async {
    final active = _activeSession;
    if (active == null || _isSubmittingTimedAction) return;
    _isSubmittingTimedAction = true;
    try {
      await widget.db.closeSession(active.id);
      await NotificationService.instance.cancelSessionNotification(active.id);
      await _refreshMessages();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_accountService.syncNow());
    } finally {
      _isSubmittingTimedAction = false;
    }
  }

  Future<void> _handleQuickLogReps(int reps) async {
    final habit = _habit;
    if (habit == null) return;
    final targetHabitId = habit.isGroup
        ? (_selectedSubHabitId ?? habit.id)
        : habit.id;

    await widget.db.logReps(
      habitId: targetHabitId,
      reps: reps,
    );
    await _refreshMessages(scrollToBottom: true);
  }

  Color _onAccentColor(Color accent) {
    return accent.computeLuminance() > 0.45 ? Colors.black : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final habit = _habit;
    if (habit == null) {
      return Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: const Center(child: CupertinoActivityIndicator(radius: 13)),
      );
    }

    final colorSpec = GoogleCalendarColors.byId(habit.calendarColorId);
    final habitColor = colorSpec.color;
    final unit = habit.type == 'timed' ? 'min' : 'reps';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
      backgroundColor: AppTheme.systemBackground,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Version 5 (Galerie Chroma) top bar: NO chat title when opened!
          // Left: soft-white ‹ pill | Right: 3-bar Stats pill opening floating blurred Stats window
          SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ChromaPillButton(
                        key: const Key('chat_back_button'),
                        iconOnly: true,
                        onTap: () => Navigator.of(context).maybePop(),
                        child: const Icon(
                          CupertinoIcons.chevron_back,
                          size: 17,
                        ),
                      ),
                      ChromaPillButton(
                        key: const Key('chat_info_button'),
                        iconOnly: true,
                        onTap: () async {
                          final deleted = await showFloatingHabitStatsOverlay(
                            context: context,
                            db: widget.db,
                            habitId: habit.id,
                          );
                          if (deleted == true && context.mounted) {
                            Navigator.of(context).pop();
                            return;
                          }
                          await _loadInitial();
                        },
                        child: const ChromaStatsBarsIcon(size: 16),
                      ),
                    ],
                  ),
                ),
                // Centered upright Tracker & Bottlenecks pills + subtle 1px hairline below
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 15),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Color(0x1409090B),
                        width: 1,
                      ),
                    ),
                  ),
                  child: _ZenSlidingSectionSwitcher(
                    pageController: _sectionPageController,
                    fallbackIndex: _section.index,
                    trackerLabel: 'Tracker',
                    bottlenecksLabel: 'Bottlenecks',
                    onSelectTracker: () =>
                        _switchSection(_ChatSection.tracker),
                    onSelectBottlenecks: () =>
                        _switchSection(_ChatSection.bottlenecks),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: PageView(
              controller: _sectionPageController,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) {
                final next = _ChatSection.values[index];
                if (_section != next) {
                  setState(() => _section = next);
                }
              },
              children: [
                _KeepAliveTabPage(
                  child: Stack(
                    children: [
                      Column(
                        children: [
                          _buildDailyGoalProgressStrip(habit, habitColor, unit),
                          Expanded(
                            child: Container(
                              key: const Key('chat_tracker_feed_bg'),
                              color: AppTheme.systemBackground,
                              child: habit.type == 'timed'
                                  ? _buildTimedMessagesList(
                                      habit,
                                      habitColor,
                                      unit,
                                    )
                                  : _buildCountedMessagesList(
                                      habit,
                                      habitColor,
                                      unit,
                                    ),
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: habit.type == 'timed'
                            ? _buildTimedBottomBar(habit, habitColor)
                            : _buildCountedBottomBar(habit, habitColor),
                      ),
                    ],
                  ),
                ),
                BottlenecksTabView(
                  habitName: habit.name,
                  accentColor: habitColor,
                  bottlenecks: _bottlenecks,
                  dedicatedMinutesById: _bottleneckMinutes,
                  selectedBottleneckId: _selectedBottleneckId,
                  pinnedBottleneckId: _pinnedBottleneckId,
                  canAddBottleneck: !(_sharedLink?.isMember ?? false),
                  canArchive: !(_sharedLink?.isMember ?? false),
                  onPollRemote: _sharedLink != null
                      ? (item) async {
                          await _accountService.pullSharedSpaceNow(habit.id);
                          await _refreshMessages();
                          return widget.db.getBottleneckById(habit.id, item.id);
                        }
                      : null,
                  onInvite: (_sharedLink == null || _sharedLink!.isAdmin)
                      ? () async {
                          final created = await showCreateSharedInviteSheet(
                            context: context,
                            db: widget.db,
                            habit: habit,
                            activeBottlenecks: _bottlenecks
                                .where((b) => b.isActive)
                                .toList(),
                            allHabitBottlenecks: _bottlenecks,
                          );
                          if (created != null && mounted) {
                            await _refreshMessages();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'One-time invite link ready to share.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        }
                      : null,
                  onTogglePin: (item, pin) async {
                    await widget.db.setPinnedBottleneckId(
                      habit.id,
                      pin ? item.id : null,
                    );
                    await _refreshMessages();
                    unawaited(_accountService.syncNow());
                  },
                  loadCompletedTrackerNotes: (item) => widget.db
                      .getTrackerNotesForBottleneck(habit.id, item.id),
                  onReturnHome: () {
                    if (mounted) Navigator.of(context).maybePop();
                  },
                  onSwitchToTracker: () {
                    if (mounted) _switchSection(_ChatSection.tracker);
                  },
                  onCreate: (title, solutionNotes, photoPaths, milestones) async {
                    final created = await widget.db.createBottleneck(
                      habitId: habit.id,
                      title: title,
                      solutionNotes: solutionNotes,
                      photoPaths: photoPaths,
                      milestones: milestones,
                    );
                    if (_sharedLink != null) {
                      unawaited(
                        _accountService.pushSharedBottleneckEdit(
                          habitId: habit.id,
                          bottleneck: created,
                        ),
                      );
                    }
                    await _refreshMessages();
                    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
                    unawaited(_accountService.syncNow());
                    return created;
                  },
                  onUpdate: (item, title, solutionNotes, photoPaths, milestones) async {
                    final updated = await widget.db.updateBottleneck(
                      habitId: habit.id,
                      bottleneckId: item.id,
                      title: title,
                      solutionNotes: solutionNotes,
                      photoPaths: photoPaths,
                      milestones: milestones,
                    );
                    if (updated != null && _sharedLink != null) {
                      unawaited(
                        _accountService.pushSharedBottleneckEdit(
                          habitId: habit.id,
                          bottleneck: updated,
                        ),
                      );
                    }
                    await _refreshMessages();
                    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
                    unawaited(_accountService.syncNow());
                  },
                  onToggleMilestone: (item, milestone, completed) async {
                    final updated = await widget.db.toggleBottleneckMilestone(
                      habitId: habit.id,
                      bottleneckId: item.id,
                      milestoneId: milestone.id,
                      completed: completed,
                    );
                    if (updated != null && _sharedLink != null) {
                      unawaited(
                        _accountService.pushSharedBottleneckEdit(
                          habitId: habit.id,
                          bottleneck: updated,
                        ),
                      );
                    }
                    await _refreshMessages();
                    unawaited(_accountService.syncNow());
                  },
                  onToggleOvercome: (item, overcome) async {
                    final updated = await widget.db.updateBottleneck(
                      habitId: habit.id,
                      bottleneckId: item.id,
                      isOvercome: overcome,
                    );
                    if (updated != null && _sharedLink != null) {
                      unawaited(
                        _accountService.pushSharedBottleneckEdit(
                          habitId: habit.id,
                          bottleneck: updated,
                        ),
                      );
                    }
                    await _refreshMessages();
                    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
                    unawaited(_accountService.syncNow());
                  },
                  onArchive: (item) async {
                    final updated = await widget.db.updateBottleneck(
                      habitId: habit.id,
                      bottleneckId: item.id,
                      isArchived: true,
                    );
                    if (updated != null && _sharedLink != null) {
                      unawaited(
                        _accountService.pushSharedBottleneckEdit(
                          habitId: habit.id,
                          bottleneck: updated,
                        ),
                      );
                    }
                    await _refreshMessages();
                    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
                    unawaited(_accountService.syncNow());
                  },
                  onFocusNow: (item) async {
                    await _selectBottleneck(item.id);
                    if (mounted) {
                      _switchSection(_ChatSection.tracker);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }

  static String _formatCompactMinutes(int mins) {
    final safe = mins < 0 ? 0 : mins;
    if (safe == 0) return '0m';
    if (safe >= 60) {
      final h = safe ~/ 60;
      final m = safe % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${safe}m';
  }

  Widget _buildDailyGoalProgressStrip(
    Habit habit,
    Color habitColor,
    String unit,
  ) {
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    int todayDone = 0;
    if (habit.type == 'timed') {
      for (final s in _sessions) {
        if (s.localDate != todayKey) continue;
        if (s.isStopwatch && s.status == 'running') {
          final elapsed = ((nowMs - s.startedAt) ~/ 60000);
          todayDone += elapsed > s.totalMinutes ? elapsed : s.totalMinutes;
        } else {
          todayDone += s.totalMinutes;
        }
      }
    } else {
      for (final l in _repLogs) {
        if (l.localDate == todayKey) todayDone += l.reps;
      }
    }

    final goal = habit.goal > 0 ? habit.goal : 1;
    final remaining = (goal - todayDone).clamp(0, goal);
    final goalMet = todayDone >= goal;

    final doneLabel = habit.type == 'timed'
        ? _formatCompactMinutes(todayDone)
        : '$todayDone $unit';
    final remainingLabel = habit.type == 'timed'
        ? _formatCompactMinutes(remaining)
        : '$remaining $unit';

    return Container(
      key: const Key('chat_daily_goal_progress'),
      color: AppTheme.systemBackground,
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            doneLabel.toUpperCase(),
            style: AppTheme.kicker.copyWith(
              fontSize: 10.5,
              color: AppTheme.labelPrimary,
            ),
          ),
          Text(
            goalMet ? 'GOAL MET' : '${remainingLabel.toUpperCase()} LEFT',
            style: AppTheme.kicker.copyWith(
              fontSize: 10.5,
              color: goalMet ? AppTheme.chromaGreen : AppTheme.labelSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSessionActionsSheet(Session session) async {
    HapticFeedback.mediumImpact();
    final startTime = HabitDateUtils.formatTimeShort(
      DateTime.fromMillisecondsSinceEpoch(session.startedAt),
    );
    final durationLabel = session.isStopwatch && session.status == 'running'
        ? 'Stopwatch'
        : '${session.totalMinutes}m';

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.secondarySystemBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.separator,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        session.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.headline.copyWith(
                          fontSize: 15,
                          color: AppTheme.labelPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$durationLabel · $startTime',
                      style: AppTheme.caption1.copyWith(
                        color: AppTheme.labelSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  key: const Key('session_action_edit_note'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(sheetCtx).pop('edit'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.pencil,
                          size: 18,
                          color: AppTheme.labelPrimary,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Edit Note',
                          style: AppTheme.reading,
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: AppTheme.separator,
                ),
                InkWell(
                  key: const Key('session_action_delete'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(sheetCtx).pop('delete'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.trash,
                          size: 18,
                          color: AppTheme.systemRed,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Delete',
                          style: AppTheme.reading.copyWith(
                            color: AppTheme.systemRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (action == 'edit' && mounted) {
      await _openEditSessionNoteSheet(session);
    } else if (action == 'delete' && mounted) {
      await _handleDeleteSession(session);
    }
  }

  Future<void> _handleDeleteSession(Session session) async {
    HapticFeedback.mediumImpact();
    await NotificationService.instance.cancelSessionNotification(session.id);
    await widget.db.discardTimedSession(sessionId: session.id);
    await _accountService.recordDeletedSessionId(session.id);
    if (_activeSession?.id == session.id) {
      _activeStopwatchBlockStartMs = null;
      _activeSession = null;
    }
    await _refreshMessages();
    unawaited(widget.calendarService.syncAll());
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(_accountService.syncNow());
  }

  Future<void> _openEditSessionNoteSheet(Session session) async {
    final startTime = HabitDateUtils.formatTimeShort(
      DateTime.fromMillisecondsSinceEpoch(session.startedAt),
    );
    final hasExplicit = await widget.db.hasExplicitSessionNote(session.id);
    String initialNote = _sessionNotes[session.id] ?? '';
    if (!hasExplicit && initialNote.isNotEmpty) {
      // If this note is only an auto-snapshot of the bottleneck's main notes,
      // start blank so the user can cleanly write what they did in this block.
      final linkedBnId = await widget.db.getSessionBottleneckId(session.id);
      if (linkedBnId != null) {
        final bn = await widget.db.getBottleneckById(session.habitId, linkedBnId);
        if (bn != null && bn.solutionNotes.trim() == initialNote.trim()) {
          initialNote = '';
        }
      }
    }
    if (!mounted) return;

    final savedText = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.secondarySystemBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _SessionNoteEditorSheet(
        title: '${session.title} · $startTime',
        initialNote: initialNote,
      ),
    );

    if (savedText == null || !mounted) return;
    final trimmed = savedText.trim();
    await widget.db.setSessionBottleneckNote(session.id, trimmed);
    await _refreshMessages();
    unawaited(_accountService.syncNow());
  }

  Widget _buildTimedMessagesList(Habit habit, Color habitColor, String unit) {
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());
    final pastSessions =
        _sessions.where((s) => s.localDate != todayKey).toList();
    final todaySessions =
        _sessions.where((s) => s.localDate == todayKey).toList();

    // Group past sessions chronologically by localDate (oldest -> newest)
    final pastByDate = <String, List<Session>>{};
    for (final s in pastSessions) {
      pastByDate.putIfAbsent(s.localDate, () => <Session>[]).add(s);
    }
    final sortedPastDates = pastByDate.keys.toList()..sort();

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 520.0;

        return SingleChildScrollView(
          key: const Key('chat_history_scroll_view'),
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Historical days sit above Today — hidden by default, revealed by scrolling up
              if (sortedPastDates.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final dateKey in sortedPastDates) ...[
                        _DateHeaderChip(localDateKey: dateKey),
                        for (final session in pastByDate[dateKey]!)
                          _TimedSessionBubble(
                            key: Key('session_bubble_${session.id}'),
                            session: session,
                            accentColor: habitColor,
                            noteText: _sessionNotes[session.id],
                            onLongPress: () =>
                                _openSessionActionsSheet(session),
                          ),
                      ],
                    ],
                  ),
                ),

              // Today viewport stage: fills screen cleanly so default view shows only Today or blank Goal
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewportHeight),
                child: todaySessions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: habitColor,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Ready when you are',
                                style: AppTheme.headline,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Goal: ${habit.goal} $unit',
                                key: const Key('empty_state_goal_label'),
                                textAlign: TextAlign.center,
                                style: AppTheme.subheadline.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 152),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _DateHeaderChip(localDateKey: todayKey),
                            for (final session in todaySessions)
                              _TimedSessionBubble(
                                key: Key('session_bubble_${session.id}'),
                                session: session,
                                accentColor: habitColor,
                                noteText: _sessionNotes[session.id],
                                onLongPress: () =>
                                    _openSessionActionsSheet(session),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCountedMessagesList(Habit habit, Color habitColor, String unit) {
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());
    final todayLogs =
        _repLogs.where((l) => l.localDate == todayKey).toList();

    if (todayLogs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Text(
            'Goal: ${habit.goal} $unit',
            textAlign: TextAlign.center,
            style: AppTheme.subheadline.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      );
    }

    final showExerciseLabel = _habit?.isGroup ?? false;
    final widgets = <Widget>[
      _DateHeaderChip(localDateKey: todayKey),
      for (final log in todayLogs)
        _RepLogBubble(
          repLog: log,
          exerciseName: showExerciseLabel
              ? (_habitsById[log.habitId]?.name ?? log.habitId)
              : null,
          accentColor: habitColor,
        ),
    ];

    return ListView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      children: widgets,
    );
  }

  Widget _buildFloatingMinimalDock({
    required Widget child,
    double? topProgress,
    Color? progressColor,
  }) {
    return ZenGlassContainer(
      borderRadius: BorderRadius.zero,
      blurSigma: 26,
      tintColor: AppTheme.glassFill,
      borderColor: Colors.transparent,
      showShadow: false,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (topProgress != null)
              SizedBox(
                height: 2,
                width: double.infinity,
                child: LinearProgressIndicator(
                  value: topProgress.clamp(0.0, 1.0),
                  backgroundColor: AppTheme.quaternarySystemFill,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    progressColor ?? AppTheme.labelPrimary,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimedBottomBar(Habit habit, Color habitColor) {
    final active = _activeSession;
    final presets = _parsePresets(habit.presetsJson);
    final dockDurations = <int>[
      for (final p in presets)
        p == DefaultHabits.stopwatchPresetValue ? 0 : p,
    ];
    final normalizedDurations =
        dockDurations.isEmpty ? const [10, 20, 30, 40, 0] : dockDurations;
    final selectedDockMin =
        _selectedPreset == DefaultHabits.stopwatchPresetValue
            ? 0
            : _selectedPreset;
    final selectedBn = _selectedBottleneck;

    final isRunningOrKeep = active != null &&
        (active.status == 'running' || active.status == 'awaiting_keep_going');

    String runningClock = '00:00';
    double runningProg = 0.0;
    if (isRunningOrKeep) {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (active.isStopwatch) {
        final startMs = _activeStopwatchBlockStartMs ?? active.startedAt;
        final sec = ((nowMs - startMs) / 1000).clamp(0, 86400 * 10).toInt();
        final hh = sec ~/ 3600;
        final mm = ((sec % 3600) ~/ 60).toString().padLeft(2, '0');
        final ss = (sec % 60).toString().padLeft(2, '0');
        runningClock = hh > 0 ? '$hh:$mm:$ss' : '$mm:$ss';
      } else if (active.status == 'awaiting_keep_going') {
        runningClock = '00:00';
        runningProg = 1.0;
      } else {
        final endMs = active.activeBlockEndAt ?? nowMs;
        final startMs = _activeStopwatchBlockStartMs ?? active.startedAt;
        final totalMs = (endMs - startMs).clamp(1, 86400000);
        runningProg = ((nowMs - startMs) / totalMs).clamp(0.0, 1.0);
        final remSec = ((endMs - nowMs) / 1000).ceil().clamp(0, 86400);
        final hh = remSec ~/ 3600;
        final mm = ((remSec % 3600) ~/ 60).toString().padLeft(2, '0');
        final ss = (remSec % 60).toString().padLeft(2, '0');
        runningClock = hh > 0 ? '$hh:$mm:$ss' : '$mm:$ss';
      }
    }

    return ChromaFloatingBottomDock(
      bottleneckLabel: selectedBn?.title ?? habit.name,
      chatColor: habitColor,
      selectedMinutes: selectedDockMin,
      durationOptions: normalizedDurations,
      showPlusButton: false,
      onPickBottleneck: () => _openBottleneckPickerSheet(habitColor),
      onStart: _handleStartTimedSession,
      onSelectDuration: (mins) {
        HapticFeedback.selectionClick();
        setState(() {
          _selectedPreset =
              mins == 0 ? DefaultHabits.stopwatchPresetValue : mins;
        });
      },
      isRunning: isRunningOrKeep,
      isStopwatch: active?.isStopwatch ?? false,
      isAwaitingKeepGoing: active?.status == 'awaiting_keep_going',
      runningLabel: active?.title ?? habit.name,
      runningClockText: runningClock,
      progressFraction: runningProg,
      onPlus10: (isRunningOrKeep && !(active.isStopwatch))
          ? () => _handleKeepGoing(10)
          : null,
      onFinish: !isRunningOrKeep
          ? null
          : () {
              if (active.status == 'awaiting_keep_going') {
                _handleCloseKeepGoingSession();
              } else if (active.isStopwatch) {
                _handleFinishStopwatch();
              } else {
                _handleStopGymSession();
              }
            },
    );
  }

  Widget _buildCountedBottomBar(Habit habit, Color habitColor) {
    final presets = _parsePresets(habit.presetsJson);
    final repButtons = presets.isEmpty ? const [3, 5, 10] : presets;
    final onAccent = _onAccentColor(habitColor);

    return _buildFloatingMinimalDock(
      child: Row(
        children: repButtons.map((reps) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: CupertinoButton(
                key: Key('quick_log_$reps'),
                padding: const EdgeInsets.symmetric(vertical: 12),
                color: habitColor,
                borderRadius: BorderRadius.circular(100),
                onPressed: () => _handleQuickLogReps(reps),
                child: Text(
                  '+$reps reps',
                  style: AppTheme.headline.copyWith(
                    color: onAccent,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _KeepAliveTabPage extends StatefulWidget {
  final Widget child;

  const _KeepAliveTabPage({required this.child});

  @override
  State<_KeepAliveTabPage> createState() => _KeepAliveTabPageState();
}

class _KeepAliveTabPageState extends State<_KeepAliveTabPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _ZenSlidingSectionSwitcher extends StatelessWidget {
  final PageController pageController;
  final int fallbackIndex;
  final String trackerLabel;
  final String bottlenecksLabel;
  final VoidCallback onSelectTracker;
  final VoidCallback onSelectBottlenecks;

  const _ZenSlidingSectionSwitcher({
    required this.pageController,
    required this.fallbackIndex,
    required this.trackerLabel,
    required this.bottlenecksLabel,
    required this.onSelectTracker,
    required this.onSelectBottlenecks,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: AnimatedBuilder(
        animation: pageController,
        builder: (context, _) {
          final double progress;
          if (pageController.hasClients &&
              pageController.position.hasContentDimensions) {
            progress = (pageController.page ?? fallbackIndex.toDouble())
                .clamp(0.0, 1.0);
          } else {
            progress = fallbackIndex.toDouble();
          }

          final trackerColor = Color.lerp(
            AppTheme.labelPrimary,
            AppTheme.labelSecondary,
            progress,
          )!;
          final bottlenecksColor = Color.lerp(
            AppTheme.labelSecondary,
            AppTheme.labelPrimary,
            progress,
          )!;

          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ZenPressable(
                key: const Key('chat_tab_tracker'),
                pressedScale: 0.97,
                onTap: onSelectTracker,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.pillFill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    trackerLabel,
                    style: AppTheme.body.copyWith(
                      fontSize: 16.5,
                      fontStyle: FontStyle.normal,
                      height: 1.0,
                      color: trackerColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ZenPressable(
                key: const Key('chat_tab_bottlenecks'),
                pressedScale: 0.97,
                onTap: onSelectBottlenecks,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.pillFill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    bottlenecksLabel,
                    style: AppTheme.body.copyWith(
                      fontSize: 16.5,
                      fontStyle: FontStyle.normal,
                      height: 1.0,
                      color: bottlenecksColor,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DateHeaderChip extends StatelessWidget {
  final String localDateKey;

  const _DateHeaderChip({required this.localDateKey});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Text(
          HabitDateUtils.formatDayHeader(localDateKey).toUpperCase(),
          style: AppTheme.kicker.copyWith(
            fontSize: 10.5,
            color: AppTheme.labelSecondary,
          ),
        ),
      ),
    );
  }
}

class _TimedSessionBubble extends StatelessWidget {
  final Session session;
  final Color accentColor;
  final String? noteText;
  final VoidCallback? onLongPress;

  const _TimedSessionBubble({
    super.key,
    required this.session,
    required this.accentColor,
    this.noteText,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final startTime = HabitDateUtils.formatTimeShort(
      DateTime.fromMillisecondsSinceEpoch(session.startedAt),
    );
    final isRunning = session.status == 'running';
    final durationLabel = session.isStopwatch && isRunning
        ? 'Stopwatch'
        : '${session.totalMinutes}m';
    final cleanNote = noteText?.trim() ?? '';
    final hasNote = cleanNote.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onLongPress: onLongPress,
          splashColor: Colors.transparent,
          highlightColor: AppTheme.separator.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Row 8: ZERO circle dots beside completed/sent focus blocks!
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        session.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.headline.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w400,
                          height: 1.24,
                          color: AppTheme.labelPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$durationLabel · $startTime',
                      style: AppTheme.buttonText.copyWith(
                        fontSize: 12.5,
                        color: isRunning
                            ? AppTheme.chromaGreen
                            : AppTheme.labelSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (hasNote)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text.rich(
                      buildZenFormattedTextSpan(
                        cleanNote,
                        AppTheme.focusNote.copyWith(
                          color: AppTheme.labelPrimary.withValues(alpha: 0.78),
                        ),
                      ),
                      key: Key('session_note_body_${session.id}'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RepLogBubble extends StatelessWidget {
  final RepLog repLog;
  final String? exerciseName;
  final Color accentColor;

  const _RepLogBubble({
    required this.repLog,
    required this.exerciseName,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final loggedTime = HabitDateUtils.formatTimeShort(
      DateTime.fromMillisecondsSinceEpoch(repLog.loggedAt),
    );

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3.5),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: AppTheme.secondarySystemBackground,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
          border: Border.all(color: AppTheme.cardBorder, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (exerciseName != null) ...[
              Text(
                exerciseName!,
                style: AppTheme.caption1.copyWith(color: accentColor),
              ),
              const SizedBox(height: 2),
            ],
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '+${repLog.reps} reps',
                  style: AppTheme.headline,
                ),
                const SizedBox(width: 10),
                Text(
                  loggedTime,
                  style: AppTheme.caption2.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionNoteEditorSheet extends StatefulWidget {
  final String title;
  final String initialNote;

  const _SessionNoteEditorSheet({
    required this.title,
    required this.initialNote,
  });

  @override
  State<_SessionNoteEditorSheet> createState() =>
      _SessionNoteEditorSheetState();
}

class _SessionNoteEditorSheetState extends State<_SessionNoteEditorSheet> {
  late final ZenRichTextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = ZenRichTextEditingController(text: widget.initialNote);
    _ctrl.selection = TextSelection.fromPosition(
      TextPosition(offset: _ctrl.text.length),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _insertChecklistLine() {
    HapticFeedback.selectionClick();
    final text = _ctrl.text;
    final sel = _ctrl.selection;
    final cursor = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final before = text.substring(0, cursor);
    final after = text.substring(cursor);
    final needsNewline = before.isNotEmpty && !before.endsWith('\n');
    final prefix = needsNewline ? '\n[ ] ' : '[ ] ';
    final updated = '$before$prefix$after';
    _ctrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(
        offset: before.length + prefix.length,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.separator,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Cancel',
                      style: AppTheme.body.copyWith(
                        fontSize: 15,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.headline.copyWith(
                      fontSize: 15,
                      color: AppTheme.labelPrimary,
                    ),
                  ),
                ),
                GestureDetector(
                  key: const Key('session_note_save_button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(_ctrl.text),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Save',
                      style: AppTheme.headline.copyWith(
                        fontSize: 15,
                        color: AppTheme.labelPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('session_note_editor_input'),
              controller: _ctrl,
              autofocus: true,
              autocorrect: AppTheme.autocorrectEnabled,
              enableSuggestions: AppTheme.autocorrectEnabled,
              minLines: 4,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [ZenAutoListTextInputFormatter()],
              style: AppTheme.focusNote.copyWith(
                fontSize: 15.5,
                height: 1.5,
                color: AppTheme.labelPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Write notes for this focus session…',
                hintStyle: AppTheme.focusNote.copyWith(
                  fontSize: 15.5,
                  height: 1.5,
                  color: AppTheme.labelSecondary,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: ZenPressable(
                onTap: _insertChecklistLine,
                pressedScale: 0.94,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '+ Checklist',
                    style: AppTheme.subheadline.copyWith(
                      fontSize: 14,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
