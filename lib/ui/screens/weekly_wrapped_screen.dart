import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/concentration_service.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/ui/widgets/particle_wave_glyph.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Personal Zen Weekly Wrap-Up:
/// Browse every tracked week independently to view:
/// 1. Total Weekly Zen Score Graph (Mon–Sun stacked by chat + all-weeks switcher)
/// 2. #1 Dedicated Bottleneck of that week
/// 3. Your Average Day of that week (24-hour timeline + Morning/Afternoon/Evening/Night)
class WeeklyWrappedScreen extends StatefulWidget {
  final AppDatabase db;
  final DateTime? referenceNow;

  const WeeklyWrappedScreen({
    super.key,
    required this.db,
    this.referenceNow,
  });

  @override
  State<WeeklyWrappedScreen> createState() => _WeeklyWrappedScreenState();
}

class _TodayZenInsight {
  final String dateLabel;
  final int totalMinutes;
  final int blockCount;
  final int targetMinutes;
  final String? topFocusLabel;
  final List<WrappedChatSlice> slices;

  const _TodayZenInsight({
    required this.dateLabel,
    required this.totalMinutes,
    required this.blockCount,
    required this.targetMinutes,
    this.topFocusLabel,
    this.slices = const [],
  });
}

class _WeeklyWrappedScreenState extends State<WeeklyWrappedScreen> {
  WeeklyWrappedHistory? _history;
  _TodayZenInsight? _todayInsight;
  bool _loading = true;
  bool _sharingToday = false;
  int _selectedWeekIndex = 0;
  int _selectedTabIndex = 0; // 0 = Overview, 1 = Obsession
  int? _selectedDayIndex;
  final GlobalKey _todayShareCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<_TodayZenInsight> _buildTodayInsight(DateTime now) async {
    final todayKey = HabitDateUtils.toLocalDateKey(now);
    final habits = await widget.db.getTopLevelHabits();
    final targetMinutes = await widget.db.getDailyZenTargetMinutes();
    final nowMs = now.millisecondsSinceEpoch;

    int totalMinutes = 0;
    int blockCount = 0;
    final slices = <WrappedChatSlice>[];
    final titleMinutes = <String, int>{};

    for (final h in habits) {
      if (h.type != 'timed') continue;
      final sessions = await widget.db.getSessionsForHabit(h.id);
      int chatMins = 0;
      for (final s in sessions) {
        if (s.localDate != todayKey) continue;
        final mins = (s.isStopwatch && s.status == 'running')
            ? math.max(s.totalMinutes, ((nowMs - s.startedAt) ~/ 60000))
            : s.totalMinutes;
        if (mins <= 0 && s.status != 'running') continue;
        chatMins += mins;
        blockCount++;
        final title = s.title.trim().isNotEmpty ? s.title.trim() : h.name;
        titleMinutes[title] = (titleMinutes[title] ?? 0) + math.max(1, mins);
      }
      if (chatMins > 0) {
        totalMinutes += chatMins;
        slices.add(
          WrappedChatSlice(
            habitId: h.id,
            name: h.name,
            color: GoogleCalendarColors.byId(h.calendarColorId).color,
            minutes: chatMins,
          ),
        );
      }
    }
    slices.sort((a, b) => b.minutes.compareTo(a.minutes));

    String? topLabel;
    if (titleMinutes.isNotEmpty) {
      final sorted = titleMinutes.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      topLabel = sorted.first.key;
    } else if (slices.isNotEmpty) {
      topLabel = slices.first.name;
    }

    return _TodayZenInsight(
      dateLabel: DateFormat('d MMMM, EEEE').format(now),
      totalMinutes: totalMinutes,
      blockCount: blockCount,
      targetMinutes: targetMinutes > 0 ? targetMinutes : 240,
      topFocusLabel: topLabel,
      slices: slices,
    );
  }

  Future<void> _shareTodayZenCard() async {
    if (_sharingToday) return;
    HapticFeedback.selectionClick();
    setState(() => _sharingToday = true);
    try {
      final boundary = _todayShareCardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final dateStamp =
          HabitDateUtils.toLocalDateKey(widget.referenceNow ?? DateTime.now());
      final file = File(p.join(tempDir.path, 'todays_zen_$dateStamp.png'));
      await file.writeAsBytes(bytes, flush: true);

      final ins = _todayInsight;
      final caption = ins != null && ins.totalMinutes > 0
          ? "Today's Zen · ${WeeklyWrappedService.formatHHMM(ins.totalMinutes)} focused (${ins.dateLabel})"
          : "Today's Zen · ${ins?.dateLabel ?? ''}";

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: caption,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not export card right now.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharingToday = false);
    }
  }

  Future<void> _load() async {
    final now = widget.referenceNow ?? DateTime.now();
    final history = await WeeklyWrappedService.buildHistory(
      widget.db,
      now: now,
    );
    final todayInsight = await _buildTodayInsight(now);
    unawaited(
      WeeklyWrappedService.markWeekViewed(
        widget.db,
        history.latestCompletedWeekKey,
      ),
    );
    if (mounted) {
      setState(() {
        _history = history;
        _todayInsight = todayInsight;
        _selectedWeekIndex = history.defaultSelectedIndex;
        _selectedDayIndex = null;
        _loading = false;
      });
    }
  }

  void _selectWeek(int index) {
    final history = _history;
    if (history == null) return;
    final clamped = index.clamp(0, history.weeks.length - 1);
    if (clamped == _selectedWeekIndex) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedWeekIndex = clamped;
      _selectedDayIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final history = _history;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZenGlassContainer(
              borderRadius: BorderRadius.zero,
              blurSigma: 24,
              borderColor: Colors.transparent,
              tintColor: AppTheme.glassFill,
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: 52,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        IconButton(
                          key: const Key('wrapped_close_button'),
                          icon: Icon(
                            CupertinoIcons.chevron_back,
                            size: 21,
                            color: AppTheme.labelPrimary,
                          ),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(
                          child: Text(
                            'Weekly Wrap-Up',
                            textAlign: TextAlign.center,
                            style: AppTheme.title3.copyWith(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.32,
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading || history == null
                  ? const Center(child: CupertinoActivityIndicator(radius: 13))
                  : !history.hasAnyData
                      ? _EmptyWrappedState(
                          onClose: () => Navigator.of(context).maybePop(),
                        )
                      : _buildContent(history),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(WeeklyWrappedHistory history) {
    final week = history.weeks[_selectedWeekIndex];
    final canPrev = _selectedWeekIndex > 0;
    final canNext = _selectedWeekIndex < history.weeks.length - 1;

    return SingleChildScrollView(
      key: const Key('wrapped_scroll_view'),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Block 0: Week switcher + scrollable week pills
          _WeekSelectorHeader(
            history: history,
            selectedIndex: _selectedWeekIndex,
            canPrev: canPrev,
            canNext: canNext,
            onPrev: canPrev ? () => _selectWeek(_selectedWeekIndex - 1) : null,
            onNext: canNext ? () => _selectWeek(_selectedWeekIndex + 1) : null,
            onSelectIndex: _selectWeek,
          ),

          const SizedBox(height: 24),

          // Clean boxless ▲ tab switcher: Overview | Obsession
          Row(
            children: [
              _WrappedTabPill(
                key: const Key('wrapped_tab_overview'),
                label: 'Overview',
                selected: _selectedTabIndex == 0,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedTabIndex = 0);
                },
              ),
              const SizedBox(width: 26),
              _WrappedTabPill(
                key: const Key('wrapped_tab_obsession'),
                label: 'Obsession',
                selected: _selectedTabIndex == 1,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedTabIndex = 1);
                },
              ),
            ],
          ),

          const SizedBox(height: 28),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _selectedTabIndex == 1
                ? _ObsessionDissectionView(
                    key: ValueKey('obs_${week.weekStartKey}'),
                    week: week,
                  )
                : Column(
                    key: ValueKey(week.weekStartKey),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Weekly Score + 7-Day Chart (distinct block)
                      ZenFadeSlideIn(
                        index: 0,
                        child: _WeeklyZenScoreCard(
                          week: week,
                          allWeeks: history.weeks,
                          selectedWeekIndex: _selectedWeekIndex,
                          selectedDayIndex: _selectedDayIndex,
                          onSelectDay: (idx) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedDayIndex =
                                  _selectedDayIndex == idx ? null : idx;
                            });
                          },
                          onSelectWeek: _selectWeek,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // 2. Top Bottleneck (distinct block with generous whitespace)
                      ZenFadeSlideIn(
                        index: 1,
                        child: _TopBottleneckCard(week: week),
                      ),

                      const SizedBox(height: 28),

                      // 3. Shareable Insight of Today's Zen (replaces Daily Rhythm)
                      if (_todayInsight != null)
                        ZenFadeSlideIn(
                          index: 2,
                          child: _TodayZenShareCard(
                            repaintKey: _todayShareCardKey,
                            insight: _todayInsight!,
                            sharing: _sharingToday,
                            onShare: _shareTodayZenCard,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _WeekSelectorHeader extends StatelessWidget {
  final WeeklyWrappedHistory history;
  final int selectedIndex;
  final bool canPrev;
  final bool canNext;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final ValueChanged<int> onSelectIndex;

  const _WeekSelectorHeader({
    required this.history,
    required this.selectedIndex,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onSelectIndex,
  });

  @override
  Widget build(BuildContext context) {
    final week = history.weeks[selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: AppTheme.tertiarySystemBackground,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              _NavChevronButton(
                key: const Key('wrapped_prev_week_button'),
                icon: CupertinoIcons.chevron_left,
                enabled: canPrev,
                onTap: onPrev,
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      week.rangeLabel,
                      key: const Key('wrapped_week_range_label'),
                      style: AppTheme.body.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Week ${week.weekNumber} · ${week.chipLabel}',
                      style: AppTheme.caption1.copyWith(
                        fontSize: 12,
                        color: AppTheme.labelSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              _NavChevronButton(
                key: const Key('wrapped_next_week_button'),
                icon: CupertinoIcons.chevron_right,
                enabled: canNext,
                onTap: onNext,
              ),
            ],
          ),
        ),
        if (history.weeks.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              reverse: true,
              physics: const BouncingScrollPhysics(),
              itemCount: history.weeks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, revIdx) {
                final idx = history.weeks.length - 1 - revIdx;
                final w = history.weeks[idx];
                final isSelected = idx == selectedIndex;
                return GestureDetector(
                  key: Key('wrapped_week_chip_${w.weekNumber}'),
                  onTap: () => onSelectIndex(idx),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.labelPrimary
                          : AppTheme.tertiarySystemBackground,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      w.isCurrentWeek ? 'This week' : 'W${w.weekNumber}',
                      style: AppTheme.caption1.copyWith(
                        fontSize: 12.5,
                        color: isSelected
                            ? AppTheme.systemBackground
                            : AppTheme.labelSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _NavChevronButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _NavChevronButton({
    super.key,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Center(
          child: Icon(
            icon,
            size: 16,
            color: enabled ? AppTheme.labelPrimary : AppTheme.labelTertiary,
          ),
        ),
      ),
    );
  }
}

/// 1. Total Weekly Graph of Zen Score (Mon–Sun stacked by chat + All-Weeks trend)
class _WeeklyZenScoreCard extends StatelessWidget {
  final WrappedWeekReport week;
  final List<WrappedWeekReport> allWeeks;
  final int selectedWeekIndex;
  final int? selectedDayIndex;
  final ValueChanged<int> onSelectDay;
  final ValueChanged<int> onSelectWeek;

  const _WeeklyZenScoreCard({
    required this.week,
    required this.allWeeks,
    required this.selectedWeekIndex,
    required this.selectedDayIndex,
    required this.onSelectDay,
    required this.onSelectWeek,
  });

  @override
  Widget build(BuildContext context) {
    final maxDayMinutes = week.dailyBars.fold<int>(
      0,
      (m, d) => d.totalMinutes > m ? d.totalMinutes : m,
    );
    final chartCeiling = math.max(60, maxDayMinutes);
    final avgRatio =
        (week.dailyAvgMinutes / chartCeiling).clamp(0.0, 1.0);
    final selectedDay =
        selectedDayIndex != null ? week.dailyBars[selectedDayIndex!] : null;

    String? deltaLabel;
    Color? deltaColor;
    final delta = week.deltaMinutesFromPrevWeek;
    if (delta != null && delta != 0) {
      final sign = delta > 0 ? '+' : '−';
      deltaLabel =
          '$sign${WeeklyWrappedService.formatCompact(delta.abs())} vs prev week';
      deltaColor =
          delta > 0 ? AppTheme.systemGreen : AppTheme.labelSecondary;
    }

    return Container(
      key: const Key('wrapped_weekly_score_card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: AppTheme.tertiarySystemBackground,
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Weekly score',
                style: AppTheme.subheadline.copyWith(
                  fontSize: 13.5,
                  color: AppTheme.labelSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'Avg ${WeeklyWrappedService.formatCompact(week.dailyAvgMinutes.round())}/day',
                style: AppTheme.caption1.copyWith(
                  fontSize: 12.5,
                  color: AppTheme.labelSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                WeeklyWrappedService.formatHHMM(week.totalMinutes),
                key: const Key('wrapped_week_total_score'),
                style: AppTheme.largeTitle.copyWith(
                  fontSize: 38,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (deltaLabel != null) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    deltaLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption1.copyWith(
                      fontSize: 12.5,
                      color: deltaColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 30),

          // 7-day stacked Mon–Sun bar chart with average dashed line
          SizedBox(
            height: 162,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const barMaxHeight = 114.0;
                const bottomLabelHeight = 24.0; // 8px gap + 16px weekday label
                return Stack(
                  children: [
                    if (week.dailyAvgMinutes > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: bottomLabelHeight + barMaxHeight * avgRatio,
                        child: CustomPaint(
                          size: Size(constraints.maxWidth, 1),
                          painter: _DashedLinePainter(
                            color: AppTheme.labelSecondary.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (int i = 0; i < week.dailyBars.length; i++)
                          Expanded(
                            child: _DailyStackedBarColumn(
                              bar: week.dailyBars[i],
                              chartCeiling: chartCeiling,
                              barMaxHeight: barMaxHeight,
                              selected: selectedDayIndex == i,
                              dimmed: selectedDayIndex != null &&
                                  selectedDayIndex != i,
                              onTap: () => onSelectDay(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),

          // Tapped day breakdown or week chat breakdown (lineless Row 8)
          if (selectedDay != null) ...[
            const SizedBox(height: 26),
            Row(
              children: [
                Text(
                  '${selectedDay.dayName} · ${WeeklyWrappedService.formatHHMM(selectedDay.totalMinutes)}',
                  style: AppTheme.body.copyWith(
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                if (selectedDay.slices.isEmpty)
                  Text(
                    'No blocks',
                    style: AppTheme.caption1.copyWith(
                      color: AppTheme.labelSecondary,
                    ),
                  ),
              ],
            ),
            if (selectedDay.slices.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  for (final sl in selectedDay.slices)
                    _ChatLegendItem(slice: sl),
                ],
              ),
            ],
          ] else if (week.chatBreakdown.isNotEmpty) ...[
            const SizedBox(height: 26),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                for (final sl in week.chatBreakdown) _ChatLegendItem(slice: sl),
              ],
            ),
          ],

          // All-Weeks trajectory strip when 2+ weeks exist
          if (allWeeks.length >= 2) ...[
            const SizedBox(height: 28),
            Row(
              children: [
                Text(
                  'All weeks',
                  style: AppTheme.subheadline.copyWith(
                    fontSize: 13,
                    color: AppTheme.labelSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Tap a week to inspect',
                  style: AppTheme.caption2.copyWith(
                    fontSize: 11.5,
                    color: AppTheme.labelSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _AllWeeksTrendStrip(
              weeks: allWeeks,
              selectedIndex: selectedWeekIndex,
              onSelectWeek: onSelectWeek,
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyStackedBarColumn extends StatelessWidget {
  final WrappedDayBar bar;
  final int chartCeiling;
  final double barMaxHeight;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  const _DailyStackedBarColumn({
    required this.bar,
    required this.chartCeiling,
    required this.barMaxHeight,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final totalHeight = bar.totalMinutes <= 0
        ? 4.0
        : math.max(8.0, (bar.totalMinutes / chartCeiling) * barMaxHeight);

    return GestureDetector(
      key: Key('wrapped_day_bar_${bar.dateKey}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: dimmed ? 0.35 : 1.0,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: 18,
              child: bar.totalMinutes > 0
                  ? Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          WeeklyWrappedService.formatCompact(bar.totalMinutes),
                          maxLines: 1,
                          style: AppTheme.caption2.copyWith(
                            fontFamily: selected || bar.isToday
                                ? AppTheme.headingFont
                                : AppTheme.bodyFont,
                            fontSize: 10.5,
                            color: selected || bar.isToday
                                ? AppTheme.labelPrimary
                                : AppTheme.labelSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: barMaxHeight,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: totalHeight),
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedH, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: SizedBox(
                        width: 22,
                        height: animatedH,
                        child: bar.totalMinutes <= 0
                            ? Container(
                                color: AppTheme.separator,
                              )
                            : Column(
                                children: [
                                  for (final sl in bar.slices)
                                    Expanded(
                                      flex: math.max(1, sl.minutes),
                                      child: Container(color: sl.color),
                                    ),
                                ],
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 16,
              child: Center(
                child: Text(
                  bar.shortDay,
                  style: AppTheme.caption1.copyWith(
                    fontFamily: selected || bar.isToday
                        ? AppTheme.headingFont
                        : AppTheme.bodyFont,
                    fontWeight: selected || bar.isToday
                        ? FontWeight.w500
                        : FontWeight.w400,
                    fontSize: 12,
                    color: selected || bar.isToday
                        ? AppTheme.labelPrimary
                        : AppTheme.labelTertiary,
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

class _AllWeeksTrendStrip extends StatelessWidget {
  final List<WrappedWeekReport> weeks;
  final int selectedIndex;
  final ValueChanged<int> onSelectWeek;

  const _AllWeeksTrendStrip({
    required this.weeks,
    required this.selectedIndex,
    required this.onSelectWeek,
  });

  @override
  Widget build(BuildContext context) {
    final maxMins = weeks.fold<int>(
      60,
      (m, w) => w.totalMinutes > m ? w.totalMinutes : m,
    );

    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true,
        physics: const BouncingScrollPhysics(),
        itemCount: weeks.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, revIdx) {
          final idx = weeks.length - 1 - revIdx;
          final w = weeks[idx];
          final isSelected = idx == selectedIndex;
          final barH = w.totalMinutes <= 0
              ? 4.0
              : math.max(8.0, (w.totalMinutes / maxMins) * 42.0);
          return GestureDetector(
            onTap: () => onSelectWeek(idx),
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 34,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    height: 44,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 14,
                        height: barH,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppTheme.labelPrimary
                              : AppTheme.labelTertiary.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'W${w.weekNumber}',
                    style: AppTheme.caption2.copyWith(
                      fontFamily: isSelected
                          ? AppTheme.headingFont
                          : AppTheme.bodyFont,
                      fontSize: 11,
                      color: isSelected
                          ? AppTheme.labelPrimary
                          : AppTheme.labelTertiary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChatLegendItem extends StatelessWidget {
  final WrappedChatSlice slice;

  const _ChatLegendItem({required this.slice});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: slice.color,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '${slice.name} ',
          style: AppTheme.caption1.copyWith(
            fontSize: 12.5,
            color: AppTheme.labelSecondary,
          ),
        ),
        Text(
          WeeklyWrappedService.formatCompact(slice.minutes),
          style: AppTheme.caption1.copyWith(
            fontFamily: AppTheme.headingFont,
            fontWeight: FontWeight.w500,
            fontSize: 12.5,
            color: AppTheme.labelPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// 2. #1 Dedicated Bottleneck of That Week
class _TopBottleneckCard extends StatelessWidget {
  final WrappedWeekReport week;

  const _TopBottleneckCard({required this.week});

  @override
  Widget build(BuildContext context) {
    final top = week.topBottleneck;
    final shareRatio = (top != null && week.totalMinutes > 0)
        ? (top.minutes / week.totalMinutes).clamp(0.04, 1.0)
        : 0.0;

    return Container(
      key: const Key('wrapped_top_bottleneck_card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: AppTheme.tertiarySystemBackground,
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Top bottleneck',
            style: AppTheme.subheadline.copyWith(
              fontSize: 13.5,
              color: AppTheme.labelSecondary,
            ),
          ),
          const SizedBox(height: 14),
          if (top == null)
            Text(
              'No focus blocks logged this week.',
              style: AppTheme.subheadline.copyWith(
                color: AppTheme.labelSecondary,
              ),
            )
          else ...[
            Text(
              top.title,
              key: const Key('wrapped_top_bottleneck_title'),
              style: AppTheme.title2.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.45,
                height: 1.22,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: top.color,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    top.chatName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.subheadline.copyWith(
                      fontSize: 13.5,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '·',
                  style: AppTheme.subheadline.copyWith(
                    color: AppTheme.labelSecondary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  WeeklyWrappedService.formatCompact(top.minutes),
                  key: const Key('wrapped_top_bottleneck_duration'),
                  style: AppTheme.body.copyWith(
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${top.sessionCount} ${top.sessionCount == 1 ? 'session' : 'sessions'})',
                  style: AppTheme.caption1.copyWith(
                    fontSize: 12.5,
                    color: AppTheme.labelSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: Container(
                height: 3.5,
                color: AppTheme.separator,
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: shareRatio),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (context, val, _) {
                    return FractionallySizedBox(
                      widthFactor: val,
                      heightFactor: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: top.color,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 3. Shareable Insight of Today's Zen (captures to crisp 3x PNG for sharing)
class _TodayZenShareCard extends StatelessWidget {
  final GlobalKey repaintKey;
  final _TodayZenInsight insight;
  final bool sharing;
  final VoidCallback onShare;

  const _TodayZenShareCard({
    required this.repaintKey,
    required this.insight,
    required this.sharing,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final zenPct = insight.targetMinutes > 0
        ? ((insight.totalMinutes / insight.targetMinutes) * 100)
            .clamp(0, 100)
            .round()
        : 0;

    return Column(
      key: const Key('wrapped_today_zen_share_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: repaintKey,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/zen_gradient_bg.png',
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF101012).withValues(alpha: 0.70),
                          const Color(0xFF0A0A0C).withValues(alpha: 0.84),
                          const Color(0xFF080A09).withValues(alpha: 0.88),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 0.8,
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand row: Flower + ZEN on left, date on right
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                            child: Image.asset(
                              'assets/images/zen_lotus.png',
                              width: 22,
                              height: 22,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                            child: Image.asset(
                              'assets/images/zen_wordmark.png',
                              height: 16,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            "Today's Zen",
                            style: AppTheme.caption1.copyWith(
                              fontSize: 12.5,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          insight.dateLabel,
                          style: AppTheme.caption1.copyWith(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.48),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Concentric chat-proportion rings hero
                      Center(
                        child: SizedBox(
                          width: 148,
                          height: 148,
                          child: CustomPaint(
                            painter: _ZenConcentricRingsPainter(
                              slices: insight.slices,
                              totalMinutes: insight.totalMinutes,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    WeeklyWrappedService.formatHHMM(
                                      insight.totalMinutes,
                                    ),
                                    key: const Key('today_zen_share_hours'),
                                    style: AppTheme.title2.copyWith(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white,
                                      letterSpacing: -0.5,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$zenPct% of goal',
                                    style: AppTheme.caption2.copyWith(
                                      fontSize: 11.5,
                                      color:
                                          Colors.white.withValues(alpha: 0.60),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      if (insight.slices.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            for (final sl in insight.slices.take(4))
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: sl.color,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${sl.name} ${WeeklyWrappedService.formatCompact(sl.minutes)}',
                                    style: AppTheme.caption1.copyWith(
                                      fontSize: 12.5,
                                      color:
                                          Colors.white.withValues(alpha: 0.84),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 22),
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      const SizedBox(height: 16),

                      // Clean 3-metric insight footer
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Conscious time',
                                  style: AppTheme.caption2.copyWith(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.54),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  WeeklyWrappedService.formatCompact(
                                    insight.totalMinutes,
                                  ),
                                  style: AppTheme.headline.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Focus blocks',
                                  style: AppTheme.caption2.copyWith(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.54),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${insight.blockCount}',
                                  style: AppTheme.headline.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Top focus',
                                  style: AppTheme.caption2.copyWith(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.54),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  insight.topFocusLabel ?? '—',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.headline.copyWith(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const Key('wrapped_share_today_zen_button'),
          onPressed: sharing ? null : onShare,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.labelPrimary,
            foregroundColor: AppTheme.systemBackground,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: const StadiumBorder(),
          ),
          child: sharing
              ? SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.systemBackground,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.share,
                      size: 16,
                      color: AppTheme.systemBackground,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "Share today's Zen",
                      style: AppTheme.headline.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.systemBackground,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ZenConcentricRingsPainter extends CustomPainter {
  final List<WrappedChatSlice> slices;
  final int totalMinutes;

  const _ZenConcentricRingsPainter({
    required this.slices,
    required this.totalMinutes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width * 0.46;

    // Subtle outer ambient halo ring
    canvas.drawCircle(
      center,
      maxR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.14),
    );

    if (slices.isEmpty || totalMinutes <= 0) {
      canvas.drawCircle(
        center,
        maxR * 0.78,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.10),
      );
      return;
    }

    final topSlices = slices.take(4).toList();
    for (int i = 0; i < topSlices.length; i++) {
      final sl = topSlices[i];
      final ratio = (sl.minutes / totalMinutes).clamp(0.12, 1.0);
      final r = maxR - i * 11.5;
      if (r <= 18) break;

      // Soft translucent fill tint
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.fill
          ..color = sl.color.withValues(alpha: 0.08),
      );

      // Track ring
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..color = sl.color.withValues(alpha: 0.18),
      );

      // Proportional arc
      final sweep = math.pi * 2 * ratio;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -math.pi / 2 + i * 0.45,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..color = sl.color.withValues(alpha: 0.92),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ZenConcentricRingsPainter oldDelegate) =>
      oldDelegate.totalMinutes != totalMinutes ||
      oldDelegate.slices.length != slices.length;
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + dash, size.width), 0),
        paint,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _EmptyWrappedState extends StatelessWidget {
  final VoidCallback onClose;

  const _EmptyWrappedState({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('No Zen Score yet', style: AppTheme.title3),
            const SizedBox(height: 8),
            Text(
              'Complete your first focus block to see your weekly Zen Score graph, top bottleneck, and average day.',
              textAlign: TextAlign.center,
              style: AppTheme.subheadline.copyWith(
                color: AppTheme.labelSecondary,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onClose,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.labelPrimary,
                foregroundColor: AppTheme.systemBackground,
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text(
                'Start focusing',
                style: AppTheme.headline.copyWith(
                  fontSize: 14,
                  color: AppTheme.systemBackground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WrappedTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _WrappedTabPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 160),
            style: AppTheme.body.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: selected ? AppTheme.labelPrimary : AppTheme.labelSecondary,
            ),
            child: Text(label),
          ),
          const SizedBox(height: 5),
          AnimatedOpacity(
            opacity: selected ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 160),
            child: ZenTriangleIndicator(
              color: AppTheme.labelPrimary,
              width: 7,
              height: 4.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ObsessionDissectionView extends StatelessWidget {
  final WrappedWeekReport week;

  const _ObsessionDissectionView({super.key, required this.week});

  @override
  Widget build(BuildContext context) {
    final obs = week.obsessionReport;
    if (obs == null) {
      return Container(
        key: const Key('wrapped_obsession_card'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: AppTheme.tertiarySystemBackground,
        ),
        padding: const EdgeInsets.all(24),
        child: Text(
          'No focus time recorded this week yet.',
          style: AppTheme.subheadline,
        ),
      );
    }

    final maxDay = obs.dailyMinutes.fold<int>(30, (m, v) => v > m ? v : m);
    const shortDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final focusState = obs.totalMinutes <= 0
        ? FocusState.empty
        : (obs.isParticleWeek ? FocusState.particle : FocusState.wave);

    return Column(
      key: const Key('wrapped_obsession_card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZenFadeSlideIn(
          index: 0,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: AppTheme.tertiarySystemBackground,
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      obs.isStarredObsession
                          ? 'Obsession dissection'
                          : 'Top chat dissection',
                      style: AppTheme.subheadline.copyWith(
                        fontSize: 13.5,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                    const Spacer(),
                    ParticleWaveGlyph(
                      state: focusState,
                      color: obs.isParticleWeek
                          ? obs.color
                          : AppTheme.labelSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      obs.totalMinutes <= 0
                          ? 'No focus'
                          : (obs.isParticleWeek ? 'Particle' : 'Wave'),
                      style: AppTheme.caption1.copyWith(
                        color: AppTheme.labelPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  obs.habitName,
                  style: AppTheme.title2.copyWith(
                    fontSize: 25,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  WeeklyWrappedService.formatHHMM(obs.totalMinutes),
                  style: AppTheme.largeTitle.copyWith(
                    fontSize: 36,
                    fontWeight: FontWeight.w500,
                    color: obs.color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: _ObsMetric(
                        label: 'Deepest',
                        value: WeeklyWrappedService.formatCompact(
                          obs.longestSessionMinutes,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _ObsMetric(
                        label: '45m+ blocks',
                        value: '${obs.deepBlocksCount}',
                      ),
                    ),
                    Expanded(
                      child: _ObsMetric(
                        label: 'Deadlines hit',
                        value: '${obs.completedMilestonesCount}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                SizedBox(
                  height: 98,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < 7; i++)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0.0,
                                  end: obs.dailyMinutes[i] <= 0
                                      ? 4.0
                                      : math.max(
                                          8.0,
                                          (obs.dailyMinutes[i] / maxDay) * 66.0,
                                        ),
                                ),
                                duration: const Duration(milliseconds: 360),
                                curve: Curves.easeOutCubic,
                                builder: (context, h, _) {
                                  return Container(
                                    width: 18,
                                    height: h,
                                    decoration: BoxDecoration(
                                      color: obs.dailyMinutes[i] <= 0
                                          ? AppTheme.separator
                                          : obs.color,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                              Text(
                                shortDays[i],
                                style: AppTheme.caption2.copyWith(
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (obs.bottleneckBreakdown.isNotEmpty) ...[
          const SizedBox(height: 28),
          ZenFadeSlideIn(
            index: 1,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: AppTheme.tertiarySystemBackground,
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Where the depth went',
                    style: AppTheme.subheadline.copyWith(
                      fontSize: 13.5,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (int i = 0; i < obs.bottleneckBreakdown.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              obs.bottleneckBreakdown[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body.copyWith(fontSize: 14.5),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            WeeklyWrappedService.formatCompact(
                              obs.bottleneckBreakdown[i].minutes,
                            ),
                            style: AppTheme.body.copyWith(
                              fontSize: 14,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ObsMetric extends StatelessWidget {
  final String label;
  final String value;

  const _ObsMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTheme.title3.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTheme.caption2.copyWith(color: AppTheme.labelSecondary),
        ),
      ],
    );
  }
}
