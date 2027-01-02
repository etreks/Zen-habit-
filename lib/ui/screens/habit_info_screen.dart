import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/models/shared_chat.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';
import 'package:habit_chats/ui/widgets/shared_invite_sheet.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:intl/intl.dart';

/// Opens the Version 5 floating blurred Stats window for a chat.
/// Tap anywhere on the blurred outside space -> opens full normal `HabitInfoScreen`!
/// Returns `true` if the chat was deleted.
Future<bool?> showFloatingHabitStatsOverlay({
  required BuildContext context,
  required AppDatabase db,
  required String habitId,
}) async {
  final result = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Stats',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) => _FloatingHabitStatsDialog(
      db: db,
      habitId: habitId,
    ),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );

  if (result == 'deleted') return true;
  if (result == 'expand' && context.mounted) {
    return Navigator.of(context).push<bool>(
      CupertinoPageRoute(
        builder: (_) => HabitInfoScreen(db: db, habitId: habitId),
      ),
    );
  }
  return false;
}

class _FloatingHabitStatsDialog extends StatefulWidget {
  final AppDatabase db;
  final String habitId;

  const _FloatingHabitStatsDialog({
    required this.db,
    required this.habitId,
  });

  @override
  State<_FloatingHabitStatsDialog> createState() =>
      _FloatingHabitStatsDialogState();
}

class _FloatingHabitStatsDialogState extends State<_FloatingHabitStatsDialog> {
  Habit? _habit;
  HabitStatsSummary? _stats;
  List<BottleneckItem> _bottlenecks = const [];
  Map<String, int> _bnMinutes = const {};
  SharedChatLink? _sharedLink;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final habit = await widget.db.getHabitById(widget.habitId);
    if (habit == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final stats = await widget.db.computeHabitStats(widget.habitId);
    final bns = await widget.db.getBottlenecksForHabit(widget.habitId);
    final activeBns = bns.where((b) => b.isActive).toList();
    final mins = await widget.db.getBottleneckMinutesForHabit(widget.habitId);
    activeBns.sort((a, b) => (mins[b.id] ?? 0).compareTo(mins[a.id] ?? 0));
    final shared = await widget.db.getSharedChatLink(widget.habitId);
    if (mounted) {
      setState(() {
        _habit = habit;
        _stats = stats;
        _bottlenecks = activeBns;
        _bnMinutes = mins;
        _sharedLink = shared;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final habit = _habit;
    final stats = _stats;
    final col = habit != null
        ? GoogleCalendarColors.byId(habit.calendarColorId).color
        : const Color(0xFF09090B);
    final wkKeys = stats?.weeklyTotalsByDate.keys.toList() ?? const <String>[];
    final wkVals = wkKeys.map((k) => stats!.weeklyTotalsByDate[k] ?? 0).toList();
    final maxW = wkVals.fold<int>(30, (m, v) => v > m ? v : m);
    final monthH = stats != null ? (stats.monthlyTotalMinutesOrReps / 60.0) : 0.0;

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop('expand'),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            color: Colors.white.withValues(alpha: 0.72),
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  child: GestureDetector(
                    onTap: () {},
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 540),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0x1009090B),
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.11),
                            blurRadius: 48,
                            offset: const Offset(0, 18),
                            spreadRadius: -10,
                          ),
                        ],
                      ),
                      child: _loading || habit == null || stats == null
                          ? const SizedBox(
                              height: 220,
                              child: Center(
                                child: CupertinoActivityIndicator(radius: 13),
                              ),
                            )
                          : SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Top row: STATS | Edit + ×
                                  Row(
                                    children: [
                                      Text('STATS', style: AppTheme.kicker),
                                      const Spacer(),
                                      ChromaPillButton(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 6,
                                        ),
                                        minHeight: 32,
                                        onTap: () async {
                                          final res = await showChatEditorSheet(
                                            context: context,
                                            db: widget.db,
                                            existingHabit: habit,
                                          );
                                          if (res == null || !mounted) return;
                                          unawaited(
                                            ZenWidgetService.syncFromDatabase(
                                              widget.db,
                                            ),
                                          );
                                          unawaited(
                                            ZenAccountService(db: widget.db)
                                                .syncNow(),
                                          );
                                          if (res.deleted) {
                                            Navigator.of(context).pop('deleted');
                                          } else if (res.saved) {
                                            await _load();
                                          }
                                        },
                                        child: Text(
                                          'Edit',
                                          style: AppTheme.buttonText.copyWith(
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      ChromaPillButton(
                                        iconOnly: true,
                                        minHeight: 32,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                        ),
                                        onTap: () =>
                                            Navigator.of(context).pop('close'),
                                        child: const Icon(
                                          CupertinoIcons.xmark,
                                          size: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 18),

                                  // Tier 1: Biggest Hero Title on Stats
                                  Text(
                                    habit.name,
                                    style: AppTheme.editorialItalic.copyWith(
                                      fontSize: 32,
                                      height: 1.06,
                                      letterSpacing: -0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 22),

                                  // Tier 2: Today / Month / Avg
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _MetricCol(
                                          label: 'TODAY',
                                          value: WeeklyWrappedService.formatCompact(
                                            stats.todayTotalMinutesOrReps,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: _MetricCol(
                                          label: 'MONTH',
                                          value: '${monthH.toStringAsFixed(monthH >= 10 ? 0 : 1)}h',
                                        ),
                                      ),
                                      Expanded(
                                        child: _MetricCol(
                                          label: 'AVG',
                                          value: WeeklyWrappedService.formatCompact(
                                            stats.weeklyAverage.round(),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 24),

                                  // Tier 3: 7-Bar Weekly Rhythm
                                  SizedBox(
                                    height: 92,
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        for (int i = 0; i < wkVals.length; i++) ...[
                                          if (i > 0) const SizedBox(width: 9),
                                          Expanded(
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                Expanded(
                                                  child: Align(
                                                    alignment:
                                                        Alignment.bottomCenter,
                                                    child: FractionallySizedBox(
                                                      heightFactor:
                                                          (wkVals[i] / maxW)
                                                              .clamp(0.08, 1.0),
                                                      widthFactor: 1.0,
                                                      child: Container(
                                                        decoration: BoxDecoration(
                                                          color: i ==
                                                                  wkVals.length -
                                                                      1
                                                              ? col
                                                              : const Color(
                                                                  0xFFEFEFF1,
                                                                ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(3),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 7),
                                                Text(
                                                  const [
                                                    'M',
                                                    'T',
                                                    'W',
                                                    'T',
                                                    'F',
                                                    'S',
                                                    'S',
                                                  ][i % 7],
                                                  style: AppTheme.kicker
                                                      .copyWith(fontSize: 9),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),

                                  if (_bottlenecks.isNotEmpty) ...[
                                    const SizedBox(height: 24),
                                    Text('BOTTLENECKS', style: AppTheme.kicker),
                                    const SizedBox(height: 10),
                                    for (final b in _bottlenecks.take(5))
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                b.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTheme.body.copyWith(
                                                  fontSize: 15.5,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              WeeklyWrappedService.formatCompact(
                                                _bnMinutes[b.id] ?? 0,
                                              ),
                                              style: AppTheme.buttonText
                                                  .copyWith(
                                                fontSize: 12.5,
                                                color: AppTheme.labelSecondary,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],

                                  const SizedBox(height: 20),
                                  Row(
                                    children: [
                                      Text('PEOPLE', style: AppTheme.kicker),
                                      const Spacer(),
                                      ChromaPillButton(
                                        solid: true,
                                        minHeight: 32,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 6,
                                        ),
                                        onTap: () async {
                                          final allBns = await widget.db
                                              .getBottlenecksForHabit(habit.id);
                                          if (!context.mounted) return;
                                          await showCreateSharedInviteSheet(
                                            context: context,
                                            db: widget.db,
                                            habit: habit,
                                            activeBottlenecks: allBns
                                                .where((b) => b.isActive)
                                                .toList(),
                                            allHabitBottlenecks: allBns,
                                          );
                                          await _load();
                                        },
                                        child: Text(
                                          _sharedLink != null
                                              ? 'Manage'
                                              : 'Invite',
                                          style: AppTheme.buttonText.copyWith(
                                            fontSize: 12.5,
                                            color: Colors.white,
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  final String label;
  final String value;

  const _MetricCol({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTheme.kicker.copyWith(fontSize: 9.5)),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTheme.title3.copyWith(
            fontSize: 20,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class HabitInfoScreen extends StatefulWidget {
  final AppDatabase db;
  final String habitId;

  const HabitInfoScreen({
    super.key,
    required this.db,
    required this.habitId,
  });

  @override
  State<HabitInfoScreen> createState() => _HabitInfoScreenState();
}

enum _ProgressionViewMode {
  monthly,
  allTime,
}

class _HabitInfoScreenState extends State<HabitInfoScreen> {
  Habit? _habit;
  List<Habit> _subHabits = [];
  HabitStatsSummary? _stats;
  List<BottleneckItem> _allBottlenecks = [];
  List<BottleneckItem> _overcomeBottlenecks = [];
  SharedChatLink? _sharedLink;
  Map<String, int> _bottleneckMinutes = {};
  final Set<String> _expandedOvercomeIds = <String>{};
  late int _selectedYear;
  late int _selectedMonth;
  int _weekOffset = 0;
  _ProgressionViewMode _progressionMode = _ProgressionViewMode.monthly;
  bool _loading = true;

  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _loadData();
  }

  bool get _canGoNextMonth {
    final now = DateTime.now();
    return _selectedYear < now.year ||
        (_selectedYear == now.year && _selectedMonth < now.month);
  }

  Future<void> _loadData() async {
    final seq = ++_loadSeq;
    final habit = await widget.db.getHabitById(widget.habitId);
    if (habit == null) return;
    final subs = habit.isGroup
        ? await widget.db.getSubHabits(habit.id)
        : <Habit>[];
    final stats = await widget.db.computeHabitStats(
      widget.habitId,
      targetYear: _selectedYear,
      targetMonth: _selectedMonth,
      weekOffset: _weekOffset,
    );
    final allBottlenecks =
        await widget.db.getBottlenecksForHabit(widget.habitId);
    final overcome = allBottlenecks
        .where((b) => b.isOvercome && !b.isArchived)
        .toList();
    final dedicatedMinutes =
        await widget.db.getBottleneckMinutesForHabit(widget.habitId);
    final sharedLink = await widget.db.getSharedChatLink(widget.habitId);

    if (mounted && seq == _loadSeq) {
      setState(() {
        _habit = habit;
        _subHabits = subs;
        _stats = stats;
        _allBottlenecks = allBottlenecks;
        _overcomeBottlenecks = overcome;
        _sharedLink = sharedLink;
        _bottleneckMinutes = dedicatedMinutes;
        _loading = false;
      });
    }
  }

  void _openPhotoViewer(String path) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (ctx, _, __) {
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              iconTheme: const IconThemeData(color: Colors.white),
              elevation: 0,
            ),
            body: Center(
              child: InteractiveViewer(
                minScale: 0.7,
                maxScale: 4.0,
                child: ZenPhotoImage(
                  pathOrUrl: path,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleReopenBottleneck(BottleneckItem item) async {
    await widget.db.updateBottleneck(
      habitId: widget.habitId,
      bottleneckId: item.id,
      isOvercome: false,
    );
    await _loadData();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(ZenAccountService(db: widget.db).syncNow());
  }

  void _changeWeek(int delta) {
    final nextOffset = _weekOffset + delta;
    if (nextOffset > 0) return;
    setState(() {
      _weekOffset = nextOffset;
    });
    _loadData();
  }

  void _changeMonth(int delta) {
    final next = DateTime(_selectedYear, _selectedMonth + delta, 1);
    final now = DateTime.now();
    if (next.year > now.year ||
        (next.year == now.year && next.month > now.month)) {
      return;
    }
    setState(() {
      _selectedYear = next.year;
      _selectedMonth = next.month;
    });
    _loadData();
  }

  String _formatAverage(double value) {
    if (value <= 0) return '0';
    final rounded = (value * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return '${rounded.round()}';
    }
    return rounded.toStringAsFixed(1);
  }

  Future<void> _showEditHabitSheet() async {
    final habit = _habit;
    if (habit == null) return;

    final result = await showChatEditorSheet(
      context: context,
      db: widget.db,
      existingHabit: habit,
    );
    if (result == null) return;
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(ZenAccountService(db: widget.db).syncNow());
    if (result.deleted) {
      if (mounted) {
        Navigator.of(context).pop(true);
      }
      return;
    }
    if (result.saved) {
      await _loadData();
    }
  }

  Widget _buildNavButton({
    required Key key,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Center(
          child: Icon(
            icon,
            size: 15,
            color: enabled ? AppTheme.labelPrimary : AppTheme.labelTertiary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    if (_loading || _habit == null || _stats == null) {
      return Scaffold(
        backgroundColor: AppTheme.systemBackground,
        appBar: AppBar(
          backgroundColor: AppTheme.systemBackground,
          title: const Text('Info'),
        ),
        body: const Center(child: CupertinoActivityIndicator(radius: 13)),
      );
    }

    final habit = _habit!;
    final stats = _stats!;
    final colorSpec = GoogleCalendarColors.byId(habit.calendarColorId);
    final accent = colorSpec.color;
    final unitLabel = habit.type == 'timed' ? 'min' : 'reps';
    final todayProgress = habit.goal > 0
        ? (stats.todayTotalMinutesOrReps / habit.goal).clamp(0.0, 1.0)
        : 0.0;

    final chartPoints = _progressionMode == _ProgressionViewMode.monthly
        ? stats.monthlyProgression
            .map(
              (p) => _ChartPoint(
                keyId: 'month_${p.year}_${p.month}',
                labelKeyId: 'progression_month_${p.year}_${p.month}',
                label: p.label,
                value: p.average,
              ),
            )
            .toList()
        : stats.weeklyAllTimeProgression
            .map(
              (w) => _ChartPoint(
                keyId: 'all_${w.weekStartKey}',
                labelKeyId: 'progression_week_${w.weekStartKey}',
                label: w.label,
                value: w.weekAverage,
              ),
            )
            .toList();

    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.systemBackground,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 66,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: ChromaPillButton(
              iconOnly: true,
              onTap: () => Navigator.of(context).pop(),
              child: const Icon(CupertinoIcons.chevron_back, size: 17),
            ),
          ),
        ),
        title: Text(
          'STATS',
          style: AppTheme.kicker.copyWith(fontSize: 11, letterSpacing: 1.4),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: ChromaPillButton(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                minHeight: 34,
                onTap: _showEditHabitSheet,
                child: Text(
                  'Edit',
                  style: AppTheme.buttonText.copyWith(fontSize: 13),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppTheme.labelPrimary,
        backgroundColor: AppTheme.systemBackground,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 48),
          children: [
            // Tier 1: Unmistakable Hero Title (Biggest on Stats!)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.name,
                    style: AppTheme.editorialItalic.copyWith(
                      fontSize: 36,
                      height: 1.05,
                      letterSpacing: -0.9,
                    ),
                  ),
                  if (habit.purpose.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      habit.purpose,
                      style: AppTheme.subheadline.copyWith(
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: AppTheme.obsidianCardDecoration(radius: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '${stats.todayTotalMinutesOrReps}',
                              style: AppTheme.title2.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              ' / ${habit.goal} $unitLabel today',
                              style: AppTheme.footnote.copyWith(
                                color: AppTheme.labelSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${(todayProgress * 100).round()}%',
                          style: AppTheme.footnote.copyWith(
                            fontFamily: AppTheme.headingFont,
                            color: todayProgress > 0
                                ? accent
                                : AppTheme.labelTertiary,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: SizedBox(
                        height: 2.5,
                        child: LinearProgressIndicator(
                          value: todayProgress,
                          backgroundColor: AppTheme.tertiarySystemBackground,
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Sub-habits section (if any group habit)
            if (_subHabits.isNotEmpty) ...[
              const SizedBox(height: 22),
              CupertinoInsetGroupedSection(
                header: 'Exercises in this group',
                children: _subHabits.map((sub) {
                  return InkWell(
                    onTap: () async {
                      await Navigator.of(context).push(
                        CupertinoPageRoute(
                          builder: (_) => HabitInfoScreen(
                            db: widget.db,
                            habitId: sub.id,
                          ),
                        ),
                      );
                      if (mounted) await _loadData();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              sub.name,
                              style: AppTheme.body,
                            ),
                          ),
                          Text(
                            '${sub.goal} ${sub.goalUnit}/day',
                            style: AppTheme.subheadline,
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            CupertinoIcons.chevron_forward,
                            size: 14,
                            color: AppTheme.labelTertiary,
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 22),

            // Weekly 7-Bar Chart with Previous-Week Navigation & Weekly Average
            CupertinoInsetGroupedSection(
              header: _weekOffset == 0
                  ? 'This week'
                  : (_weekOffset == -1 ? 'Last week' : 'Weekly'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 12, 11),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        HabitDateUtils.formatWeekRange(
                          stats.weeklyTotalsByDate.keys.toList(),
                        ),
                        key: const Key('week_range_label'),
                        style: AppTheme.headline,
                      ),
                      Row(
                        children: [
                          _buildNavButton(
                            key: const Key('prev_week_button'),
                            icon: CupertinoIcons.chevron_left,
                            onPressed: () => _changeWeek(-1),
                          ),
                          const SizedBox(width: 4),
                          _buildNavButton(
                            key: const Key('next_week_button'),
                            icon: CupertinoIcons.chevron_right,
                            onPressed:
                                _weekOffset < 0 ? () => _changeWeek(1) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _MinimalStatCell(
                            label: 'Weekly total',
                            value:
                                '${stats.weeklyTotalMinutesOrReps} $unitLabel',
                            valueKey: const Key('weekly_total_value'),
                          ),
                        ),
                        Container(
                          width: 0.75,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          color: AppTheme.separator,
                        ),
                        Expanded(
                          child: _MinimalStatCell(
                            label: 'Weekly avg',
                            value:
                                '${_formatAverage(stats.weeklyAverage)} $unitLabel',
                            valueKey: const Key('weekly_average_value'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                  child: _WeeklyBarChart(
                    weeklyTotals: stats.weeklyTotalsByDate,
                    unitLabel: unitLabel,
                    accentColor: accent,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Monthly Consistency Grid, Monthly Avg & Streaks
            CupertinoInsetGroupedSection(
              header: 'Monthly consistency',
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 12, 11),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        DateFormat('MMMM yyyy').format(
                          DateTime(_selectedYear, _selectedMonth, 1),
                        ),
                        style: AppTheme.headline,
                      ),
                      Row(
                        children: [
                          _buildNavButton(
                            key: const Key('prev_month_button'),
                            icon: CupertinoIcons.chevron_left,
                            onPressed: () => _changeMonth(-1),
                          ),
                          const SizedBox(width: 4),
                          _buildNavButton(
                            key: const Key('next_month_button'),
                            icon: CupertinoIcons.chevron_right,
                            onPressed:
                                _canGoNextMonth ? () => _changeMonth(1) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _MinimalStatCell(
                            label: 'Monthly avg',
                            value:
                                '${_formatAverage(stats.monthlyAverage)} $unitLabel',
                            valueKey: const Key('monthly_average_value'),
                          ),
                        ),
                        Container(
                          width: 0.75,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          color: AppTheme.separator,
                        ),
                        Expanded(
                          child: _MinimalStatCell(
                            label: 'Current streak',
                            value: '${stats.currentStreak}d',
                          ),
                        ),
                        Container(
                          width: 0.75,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          color: AppTheme.separator,
                        ),
                        Expanded(
                          child: _MinimalStatCell(
                            label: 'Month',
                            value: '${stats.daysShowedUpInMonth}',
                            valueKey: const Key('monthly_days_started_value'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: _MonthlyShowedUpGrid(
                    year: _selectedYear,
                    month: _selectedMonth,
                    showedUpDates: stats.showedUpDates,
                    accentColor: accent,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Progression Graph (Monthly avg & Week-by-week All-time avg)
            CupertinoInsetGroupedSection(
              header: 'Progression',
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppTheme.systemBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.cardBorder,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            key: const Key('progression_mode_monthly'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (_progressionMode !=
                                  _ProgressionViewMode.monthly) {
                                setState(() {
                                  _progressionMode =
                                      _ProgressionViewMode.monthly;
                                });
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: _progressionMode ==
                                        _ProgressionViewMode.monthly
                                    ? AppTheme.tertiarySystemBackground
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(7.5),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Monthly avg',
                                style: AppTheme.footnote.copyWith(
                                  fontFamily: _progressionMode ==
                                          _ProgressionViewMode.monthly
                                      ? AppTheme.headingFont
                                      : AppTheme.bodyFont,
                                  color: _progressionMode ==
                                          _ProgressionViewMode.monthly
                                      ? AppTheme.labelPrimary
                                      : AppTheme.labelTertiary,
                                  fontWeight: _progressionMode ==
                                          _ProgressionViewMode.monthly
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            key: const Key('progression_mode_all_time'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (_progressionMode !=
                                  _ProgressionViewMode.allTime) {
                                setState(() {
                                  _progressionMode =
                                      _ProgressionViewMode.allTime;
                                });
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: _progressionMode ==
                                        _ProgressionViewMode.allTime
                                    ? AppTheme.tertiarySystemBackground
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(7.5),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'All-time avg',
                                style: AppTheme.footnote.copyWith(
                                  fontFamily: _progressionMode ==
                                          _ProgressionViewMode.allTime
                                      ? AppTheme.headingFont
                                      : AppTheme.bodyFont,
                                  color: _progressionMode ==
                                          _ProgressionViewMode.allTime
                                      ? AppTheme.labelPrimary
                                      : AppTheme.labelTertiary,
                                  fontWeight: _progressionMode ==
                                          _ProgressionViewMode.allTime
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '($unitLabel/day)',
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.caption1.copyWith(
                            color: AppTheme.labelTertiary,
                          ),
                        ),
                      ),
                      if (_progressionMode == _ProgressionViewMode.monthly &&
                          stats.monthlyProgression.length >= 2) ...[
                        const SizedBox(width: 8),
                        _buildProgressionTrendText(
                          stats.monthlyProgression,
                          unitLabel,
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                  child: _ProgressionChart(
                    points: chartPoints,
                    adaptiveRange: false,
                    lineColor: accent,
                    formatAverage: _formatAverage,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // People & Shared Invites Section (v5.0.0)
            _buildPeopleSection(habit),

            const SizedBox(height: 22),

            // Overcome Bottlenecks (shown here in Stats instead of under Bottlenecks tab)
            CupertinoInsetGroupedSection(
              key: const Key('stats_overcome_section'),
              header: _overcomeBottlenecks.isEmpty
                  ? 'Overcome'
                  : 'Overcome · ${_overcomeBottlenecks.length}',
              children: _overcomeBottlenecks.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        child: Text(
                          'No bottlenecks overcome yet',
                          style: AppTheme.footnote.copyWith(
                            color: AppTheme.labelTertiary,
                          ),
                        ),
                      ),
                    ]
                  : _overcomeBottlenecks.map((item) {
                      final isExpanded = _expandedOvercomeIds.contains(item.id);
                      final minutes = _bottleneckMinutes[item.id] ?? 0;
                      final dedicatedLabel =
                          BottleneckItem.formatDedicatedTime(minutes);
                      final overcomeDate = item.overcomeAtMs != null
                          ? DateFormat('MMM d').format(
                              DateTime.fromMillisecondsSinceEpoch(
                                item.overcomeAtMs!,
                              ),
                            )
                          : null;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          InkWell(
                            key: Key('stats_overcome_row_${item.id}'),
                            onTap: () {
                              setState(() {
                                if (isExpanded) {
                                  _expandedOvercomeIds.remove(item.id);
                                } else {
                                  _expandedOvercomeIds.add(item.id);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13.5,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    isExpanded
                                        ? CupertinoIcons.chevron_down
                                        : CupertinoIcons.chevron_right,
                                    size: 13,
                                    color: AppTheme.labelSecondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: AppTheme.headline.copyWith(
                                            fontSize: 15,
                                            color: AppTheme.labelPrimary,
                                          ),
                                        ),
                                        if (overcomeDate != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            overcomeDate,
                                            style: AppTheme.caption2,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    dedicatedLabel,
                                    style: AppTheme.footnote.copyWith(
                                      fontFamily: minutes > 0
                                          ? AppTheme.headingFont
                                          : AppTheme.bodyFont,
                                      color: minutes > 0
                                          ? AppTheme.labelPrimary
                                          : AppTheme.labelTertiary,
                                      fontWeight: minutes > 0
                                          ? FontWeight.w500
                                          : FontWeight.w400,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (isExpanded)
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(39, 0, 16, 15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (item.solutionNotes.isNotEmpty)
                                    Text(
                                      item.solutionNotes,
                                      style: AppTheme.subheadline.copyWith(
                                        color: AppTheme.labelPrimary
                                            .withValues(alpha: 0.85),
                                        height: 1.5,
                                      ),
                                    ),
                                  if (item.photoPaths.isNotEmpty) ...[
                                    if (item.solutionNotes.isNotEmpty)
                                      const SizedBox(height: 10),
                                    SizedBox(
                                      height: 72,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: item.photoPaths.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(width: 8),
                                        itemBuilder: (_, idx) {
                                          final path = item.photoPaths[idx];
                                          return GestureDetector(
                                            onTap: () => _openPhotoViewer(path),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: Container(
                                                width: 72,
                                                height: 72,
                                                decoration: BoxDecoration(
                                                  color: AppTheme
                                                      .tertiarySystemBackground,
                                                  border: Border.all(
                                                    color: AppTheme.cardBorder,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: ZenPhotoImage(
                                                  pathOrUrl: path,
                                                  width: 72,
                                                  height: 72,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  GestureDetector(
                                    key: Key(
                                      'stats_bottleneck_reopen_${item.id}',
                                    ),
                                    onTap: () => _handleReopenBottleneck(item),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            AppTheme.tertiarySystemBackground,
                                        borderRadius:
                                            BorderRadius.circular(100),
                                        border: Border.all(
                                          color: AppTheme.cardBorder,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            CupertinoIcons.arrow_uturn_left,
                                            size: 12,
                                            color: AppTheme.labelSecondary,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Reopen',
                                            style: AppTheme.caption1.copyWith(
                                              fontFamily: AppTheme.headingFont,
                                              color: AppTheme.labelSecondary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeopleSection(Habit habit) {
    final link = _sharedLink;
    final isAdmin = link == null || link.isAdmin;
    final members = link?.members ?? const <SharedChatMember>[];
    final activeBns = _allBottlenecks.where((b) => b.isActive).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        key: const Key('info_people_section'),
        decoration: AppTheme.obsidianCardDecoration(radius: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    members.isEmpty ? 'People' : 'People · ${members.length}',
                    style: AppTheme.headline.copyWith(fontSize: 15),
                  ),
                ),
                if (isAdmin)
                  GestureDetector(
                    key: const Key('info_invite_button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      final created = await showCreateSharedInviteSheet(
                        context: context,
                        db: widget.db,
                        habit: habit,
                        activeBottlenecks: activeBns,
                        allHabitBottlenecks: _allBottlenecks,
                      );
                      if (created != null && mounted) {
                        await _loadData();
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.person_badge_plus,
                            size: 14.5,
                            color: AppTheme.labelPrimary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Invite',
                            style: AppTheme.caption1.copyWith(
                              fontFamily: AppTheme.headingFont,
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                              color: AppTheme.labelPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (members.isEmpty)
              Text(
                'Private chat. Create a one-time invite link to share selected bottlenecks with someone while keeping trackers separate.',
                style: AppTheme.caption1.copyWith(
                  fontSize: 13,
                  height: 1.4,
                  color: AppTheme.labelSecondary,
                ),
              )
            else ...[
              for (int i = 0; i < members.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 0.5,
                    color: AppTheme.separator,
                  ),
                InkWell(
                  onTap: (isAdmin && !members[i].isAdmin)
                      ? () async {
                          final changed = await showManageMemberAccessSheet(
                            context: context,
                            db: widget.db,
                            habitId: habit.id,
                            spaceId: link!.spaceId,
                            member: members[i],
                            activeBottlenecks: activeBns,
                          );
                          if (changed && mounted) await _loadData();
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                members[i].email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.body.copyWith(
                                  fontSize: 14.5,
                                  fontWeight: members[i].isAdmin
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                members[i].isAdmin
                                    ? 'Admin · all bottlenecks'
                                    : 'Member · ${members[i].bottleneckCount} shared ${members[i].bottleneckCount == 1 ? 'bottleneck' : 'bottlenecks'}',
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 12,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isAdmin && !members[i].isAdmin)
                          Icon(
                            CupertinoIcons.chevron_right,
                            size: 14,
                            color: AppTheme.labelSecondary,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (!isAdmin) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('info_leave_shared_button'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: () async {
                      await ZenAccountService(db: widget.db).leaveSharedChat(
                        habitId: habit.id,
                        spaceId: link.spaceId,
                      );
                      if (mounted) {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      }
                    },
                    child: Text(
                      'Leave shared chat',
                      style: AppTheme.caption1.copyWith(
                        fontFamily: AppTheme.headingFont,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                        color: AppTheme.systemRed,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProgressionTrendText(
    List<MonthlyProgressionPoint> points,
    String unitLabel,
  ) {
    final prev = points[points.length - 2];
    final latest = points.last;
    final delta = latest.average - prev.average;
    final sign = delta > 0 ? '+' : (delta < 0 ? '-' : '');
    final formattedDelta = _formatAverage(delta.abs());
    final color = delta > 0
        ? AppTheme.systemGreen
        : (delta < 0 ? AppTheme.systemOrange : AppTheme.labelTertiary);

    return Text(
      '$sign$formattedDelta $unitLabel vs ${prev.label}',
      key: const Key('monthly_progression_delta'),
      style: AppTheme.caption1.copyWith(
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _MinimalStatCell extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const _MinimalStatCell({
    required this.label,
    required this.value,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.caption2,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: valueKey,
            maxLines: 1,
            style: AppTheme.title3.copyWith(
              color: AppTheme.labelPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  final Map<String, int> weeklyTotals;
  final String unitLabel;
  final Color accentColor;

  const _WeeklyBarChart({
    required this.weeklyTotals,
    required this.unitLabel,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final entries = weeklyTotals.entries.toList();
    final maxVal = entries.fold<int>(
      0,
      (prev, e) => e.value > prev ? e.value : prev,
    );
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());

    return SizedBox(
      height: 148,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: entries.map((entry) {
          final dateKey = entry.key;
          final val = entry.value;
          final heightRatio = maxVal == 0 ? 0.0 : (val / maxVal);
          final isToday = dateKey == todayKey;

          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  height: 16,
                  child: val > 0
                      ? Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$val',
                              maxLines: 1,
                              style: AppTheme.caption2.copyWith(
                                fontFamily: isToday
                                    ? AppTheme.headingFont
                                    : AppTheme.bodyFont,
                                fontWeight:
                                    isToday ? FontWeight.w500 : FontWeight.w400,
                                color: isToday
                                    ? AppTheme.labelPrimary
                                    : AppTheme.labelSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 6),
                Container(
                  width: 18,
                  height: val > 0 ? (78 * heightRatio + 6) : 3,
                  decoration: BoxDecoration(
                    color: val > 0
                        ? (isToday
                            ? accentColor
                            : accentColor.withValues(alpha: 0.80))
                        : AppTheme.tertiarySystemBackground,
                    borderRadius: BorderRadius.circular(4.5),
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    HabitDateUtils.weekdayShortLabel(dateKey),
                    maxLines: 1,
                    style: AppTheme.caption2.copyWith(
                      fontFamily:
                          isToday ? AppTheme.headingFont : AppTheme.bodyFont,
                      fontWeight: isToday ? FontWeight.w500 : FontWeight.w400,
                      color: isToday
                          ? AppTheme.labelPrimary
                          : AppTheme.labelTertiary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _MonthlyShowedUpGrid extends StatelessWidget {
  final int year;
  final int month;
  final Set<String> showedUpDates;
  final Color accentColor;

  const _MonthlyShowedUpGrid({
    required this.year,
    required this.month,
    required this.showedUpDates,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final totalDays = HabitDateUtils.daysInMonth(year, month);
    final firstDayWeekday = DateTime(year, month, 1).weekday;
    final leadingEmpty = firstDayWeekday - 1;
    const dayHeaders = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final todayKey = HabitDateUtils.toLocalDateKey(DateTime.now());
    final onAccent =
        accentColor.computeLuminance() > 0.52 ? Colors.black : Colors.white;

    return Column(
      children: [
        Row(
          children: dayHeaders
              .map(
                (h) => Expanded(
                  child: Center(
                    child: Text(
                      h,
                      style: AppTheme.caption2.copyWith(
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: leadingEmpty + totalDays,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.15,
          ),
          itemBuilder: (context, index) {
            if (index < leadingEmpty) {
              return const SizedBox.shrink();
            }
            final dayNum = index - leadingEmpty + 1;
            final dateKey =
                '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
            final showedUp = showedUpDates.contains(dateKey);
            final isToday = dateKey == todayKey;

            return Container(
              key: Key('month_day_$dateKey'),
              decoration: BoxDecoration(
                color: showedUp
                    ? accentColor
                    : AppTheme.tertiarySystemBackground,
                borderRadius: BorderRadius.circular(8),
                border: isToday && !showedUp
                    ? Border.all(
                        color: accentColor.withValues(alpha: 0.7),
                        width: 1.2,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                '$dayNum',
                style: AppTheme.caption1.copyWith(
                  fontFamily: showedUp || isToday
                      ? AppTheme.headingFont
                      : AppTheme.bodyFont,
                  fontWeight:
                      showedUp || isToday ? FontWeight.w500 : FontWeight.w400,
                  color: showedUp
                      ? onAccent
                      : (isToday
                          ? AppTheme.labelPrimary
                          : AppTheme.labelTertiary),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ChartPoint {
  final String keyId;
  final String labelKeyId;
  final String label;
  final double value;

  const _ChartPoint({
    required this.keyId,
    required this.labelKeyId,
    required this.label,
    required this.value,
  });
}

class _ProgressionChart extends StatelessWidget {
  final List<_ChartPoint> points;
  final bool adaptiveRange;
  final Color lineColor;
  final String Function(double) formatAverage;

  const _ProgressionChart({
    required this.points,
    required this.adaptiveRange,
    required this.lineColor,
    required this.formatAverage,
  });

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'Log sessions to track progression',
            style: AppTheme.footnote,
          ),
        ),
      );
    }

    double minVal = points.first.value;
    double maxVal = points.first.value;
    for (final p in points) {
      if (p.value < minVal) minVal = p.value;
      if (p.value > maxVal) maxVal = p.value;
    }

    late final double effectiveMin;
    late final double effectiveMax;

    if (maxVal <= 0) {
      effectiveMin = 0.0;
      effectiveMax = 10.0;
    } else if (adaptiveRange && points.length >= 2 && maxVal > minVal) {
      final span = maxVal - minVal;
      final pad = math.max(span * 0.32, maxVal * 0.08);
      effectiveMin = math.max(0.0, minVal - pad);
      effectiveMax = maxVal + pad;
    } else {
      effectiveMin = 0.0;
      effectiveMax = maxVal * 1.18;
    }
    final range = (effectiveMax - effectiveMin).clamp(0.001, double.infinity);

    return LayoutBuilder(
      key: const Key('monthly_progression_chart'),
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final count = points.length;
        const minPointSlotWidth = 58.0;
        const sidePad = 26.0;
        final contentWidth = count > 6
            ? math.max(
                viewportWidth,
                sidePad * 2 + (count - 1) * minPointSlotWidth,
              )
            : viewportWidth;

        const chartHeight = 142.0;
        const topPad = 24.0;
        const bottomPad = 12.0;
        const labelAreaHeight = 24.0;
        final plotHeight = chartHeight - topPad - bottomPad;

        double xForIndex(int i) {
          if (count == 1) return contentWidth / 2;
          final usable =
              (contentWidth - sidePad * 2).clamp(1.0, double.infinity);
          return sidePad + (usable * i / (count - 1));
        }

        double yForValue(double v) {
          final ratio = ((v - effectiveMin) / range).clamp(0.0, 1.0);
          return topPad + plotHeight * (1.0 - ratio);
        }

        final offsets = List.generate(
          count,
          (i) => Offset(xForIndex(i), yForValue(points[i].value)),
        );

        final chartCanvas = SizedBox(
          width: contentWidth,
          height: chartHeight + labelAreaHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                size: Size(contentWidth, chartHeight),
                painter: _ProgressionLinePainter(
                  points: offsets,
                  lineColor: lineColor,
                  gridColor: AppTheme.separator,
                  latestDotColor: AppTheme.labelPrimary,
                  dotBorderColor: AppTheme.secondarySystemBackground,
                  topPad: topPad,
                  bottomY: topPad + plotHeight,
                ),
              ),
              for (int i = 0; i < count; i++)
                Positioned(
                  left: (offsets[i].dx - 24).clamp(0.0, contentWidth - 48),
                  top: (offsets[i].dy - 21).clamp(0.0, chartHeight - 24),
                  width: 48,
                  child: Text(
                    formatAverage(points[i].value),
                    key: Key('progression_value_${points[i].keyId}'),
                    textAlign: TextAlign.center,
                    style: AppTheme.caption2.copyWith(
                      fontFamily: i == count - 1
                          ? AppTheme.headingFont
                          : AppTheme.bodyFont,
                      color: i == count - 1
                          ? AppTheme.labelPrimary
                          : AppTheme.labelSecondary,
                      fontWeight:
                          i == count - 1 ? FontWeight.w500 : FontWeight.w400,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              for (int i = 0; i < count; i++)
                Positioned(
                  left: (offsets[i].dx - 26).clamp(0.0, contentWidth - 52),
                  top: chartHeight + 4,
                  width: 52,
                  child: Text(
                    points[i].label,
                    key: Key(points[i].labelKeyId),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption2.copyWith(
                      fontFamily: i == count - 1
                          ? AppTheme.headingFont
                          : AppTheme.bodyFont,
                      color: i == count - 1
                          ? AppTheme.labelPrimary
                          : AppTheme.labelTertiary,
                      fontWeight:
                          i == count - 1 ? FontWeight.w500 : FontWeight.w400,
                    ),
                  ),
                ),
            ],
          ),
        );

        if (contentWidth > viewportWidth + 1) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            physics: const BouncingScrollPhysics(),
            child: chartCanvas,
          );
        }
        return chartCanvas;
      },
    );
  }
}

class _ProgressionLinePainter extends CustomPainter {
  final List<Offset> points;
  final Color lineColor;
  final Color gridColor;
  final Color latestDotColor;
  final Color dotBorderColor;
  final double topPad;
  final double bottomY;

  const _ProgressionLinePainter({
    required this.points,
    required this.lineColor,
    required this.gridColor,
    required this.latestDotColor,
    required this.dotBorderColor,
    required this.topPad,
    required this.bottomY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.75;
    for (int i = 0; i <= 2; i++) {
      final y = topPad + (bottomY - topPad) * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    if (points.length >= 2) {
      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(points.last.dx, bottomY)
        ..lineTo(points.first.dx, bottomY)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.11),
            lineColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, topPad, size.width, bottomY - topPad));

      canvas.drawPath(areaPath, areaPaint);

      final strokePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(linePath, strokePaint);
    }

    final dotFill = Paint()..color = lineColor;
    final latestDotFill = Paint()..color = latestDotColor;
    final dotBorder = Paint()
      ..color = dotBorderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    for (int i = 0; i < points.length; i++) {
      final pt = points[i];
      final isLatest = i == points.length - 1;
      final radius = isLatest ? 4.0 : 2.8;
      canvas.drawCircle(pt, radius, isLatest ? latestDotFill : dotFill);
      canvas.drawCircle(pt, radius, dotBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressionLinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.latestDotColor != latestDotColor ||
        oldDelegate.dotBorderColor != dotBorderColor;
  }
}
