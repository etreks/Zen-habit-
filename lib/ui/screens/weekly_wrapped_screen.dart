import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/concentration_service.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/ui/widgets/particle_wave_glyph.dart';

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

class _WeeklyWrappedScreenState extends State<WeeklyWrappedScreen> {
  WeeklyWrappedHistory? _history;
  bool _loading = true;
  int _selectedWeekIndex = 0;
  int _selectedTabIndex = 0; // 0 = Overview, 1 = Obsession
  int? _selectedDayIndex;
  int? _selectedHour;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = await WeeklyWrappedService.buildHistory(
      widget.db,
      now: widget.referenceNow,
    );
    unawaited(
      WeeklyWrappedService.markWeekViewed(
        widget.db,
        history.latestCompletedWeekKey,
      ),
    );
    if (mounted) {
      setState(() {
        _history = history;
        _selectedWeekIndex = history.defaultSelectedIndex;
        _selectedDayIndex = null;
        _selectedHour = null;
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
      _selectedHour = null;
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
        appBar: AppBar(
          backgroundColor: AppTheme.systemBackground,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: AppTheme.labelPrimary),
          centerTitle: true,
          title: Text('Zen Score', style: AppTheme.headline),
          leading: IconButton(
            key: const Key('wrapped_close_button'),
            icon: const Icon(CupertinoIcons.chevron_back, size: 22),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        body: _loading || history == null
            ? const Center(child: CupertinoActivityIndicator(radius: 13))
            : !history.hasAnyData
                ? _EmptyWrappedState(
                    onClose: () => Navigator.of(context).maybePop(),
                  )
                : _buildContent(history),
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
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Week switcher bar (< Week N · Date Range >) + scrollable week pills
          _WeekSelectorHeader(
            history: history,
            selectedIndex: _selectedWeekIndex,
            canPrev: canPrev,
            canNext: canNext,
            onPrev: canPrev ? () => _selectWeek(_selectedWeekIndex - 1) : null,
            onNext: canNext ? () => _selectWeek(_selectedWeekIndex + 1) : null,
            onSelectIndex: _selectWeek,
          ),

          const SizedBox(height: 14),

          // Brutalistic 2-tab pill switcher: Overview | Obsession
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
              const SizedBox(width: 8),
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

          const SizedBox(height: 16),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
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
                      // 1. Total Weekly Graph of Zen Score
                      _WeeklyZenScoreCard(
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

                      const SizedBox(height: 16),

                      // 2. #1 Dedicated Bottleneck of That Week
                      _TopBottleneckCard(week: week),

                      const SizedBox(height: 16),

                      // 3. How Your Day Looked (Average of That Week)
                      _AverageDayCard(
                        week: week,
                        selectedHour: _selectedHour,
                        onSelectHour: (h) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedHour = _selectedHour == h ? null : h;
                          });
                        },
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
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: AppTheme.obsidianCardDecoration(radius: 16),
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
                      style: AppTheme.headline.copyWith(
                        fontSize: 15,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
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
          const SizedBox(height: 10),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              reverse: true,
              physics: const BouncingScrollPhysics(),
              itemCount: history.weeks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (context, revIdx) {
                final idx = history.weeks.length - 1 - revIdx;
                final w = history.weeks[idx];
                final isSelected = idx == selectedIndex;
                return GestureDetector(
                  key: Key('wrapped_week_chip_${w.weekNumber}'),
                  onTap: () => onSelectIndex(idx),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.labelPrimary
                          : AppTheme.secondarySystemBackground,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: isSelected
                            ? AppTheme.labelPrimary
                            : AppTheme.cardBorder,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      w.isCurrentWeek ? 'This week' : 'W${w.weekNumber}',
                      style: AppTheme.caption1.copyWith(
                        fontFamily: isSelected
                            ? AppTheme.headingFont
                            : AppTheme.bodyFont,
                        fontWeight:
                            isSelected ? FontWeight.w500 : FontWeight.w400,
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
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: AppTheme.obsidianCardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'WEEKLY ZEN SCORE',
                style: AppTheme.caption2.copyWith(
                  fontFamily: AppTheme.headingFont,
                  letterSpacing: 1.1,
                  fontSize: 11,
                  color: AppTheme.labelTertiary,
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
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                WeeklyWrappedService.formatHHMM(week.totalMinutes),
                key: const Key('wrapped_week_total_score'),
                style: AppTheme.largeTitle.copyWith(
                  fontSize: 34,
                  letterSpacing: -1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (deltaLabel != null) ...[
                const SizedBox(width: 10),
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

          const SizedBox(height: 22),

          // 7-day stacked Mon–Sun bar chart with average dashed line
          SizedBox(
            height: 166,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const barMaxHeight = 110.0;
                return Stack(
                  children: [
                    // Subtle baseline & daily average reference line
                    if (week.dailyAvgMinutes > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 21 + barMaxHeight * (1.0 - avgRatio),
                        child: CustomPaint(
                          size: Size(constraints.maxWidth, 1),
                          painter: _DashedLinePainter(
                            color: AppTheme.labelTertiary.withValues(alpha: 0.45),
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

          // Tapped day breakdown or week chat breakdown
          if (selectedDay != null) ...[
            const SizedBox(height: 14),
            Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
            const SizedBox(height: 11),
            Row(
              children: [
                Text(
                  '${selectedDay.dayName} · ${WeeklyWrappedService.formatHHMM(selectedDay.totalMinutes)}',
                  style: AppTheme.headline.copyWith(
                    fontSize: 13.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                if (selectedDay.slices.isEmpty)
                  Text(
                    'No blocks',
                    style: AppTheme.caption1.copyWith(
                      color: AppTheme.labelTertiary,
                    ),
                  ),
              ],
            ),
            if (selectedDay.slices.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  for (final sl in selectedDay.slices)
                    _ChatLegendItem(slice: sl),
                ],
              ),
            ],
          ] else if (week.chatBreakdown.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
            const SizedBox(height: 11),
            Wrap(
              spacing: 14,
              runSpacing: 7,
              children: [
                for (final sl in week.chatBreakdown) _ChatLegendItem(slice: sl),
              ],
            ),
          ],

          // All-Weeks trajectory strip when 2+ weeks exist (tap any week to jump)
          if (allWeeks.length >= 2) ...[
            const SizedBox(height: 16),
            Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'ALL WEEKS TREND',
                  style: AppTheme.caption2.copyWith(
                    fontFamily: AppTheme.headingFont,
                    letterSpacing: 1.0,
                    fontSize: 10.5,
                    color: AppTheme.labelTertiary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Tap a week to inspect',
                  style: AppTheme.caption2.copyWith(
                    fontSize: 11,
                    color: AppTheme.labelTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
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
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: SizedBox(
                    width: 22,
                    height: totalHeight,
                    child: bar.totalMinutes <= 0
                        ? Container(
                            color: AppTheme.tertiarySystemBackground,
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
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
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
        physics: const BouncingScrollPhysics(),
        itemCount: weeks.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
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
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: AppTheme.obsidianCardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '#1 DEDICATED BOTTLENECK',
            style: AppTheme.caption2.copyWith(
              fontFamily: AppTheme.headingFont,
              letterSpacing: 1.1,
              fontSize: 11,
              color: AppTheme.labelTertiary,
            ),
          ),
          const SizedBox(height: 10),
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
                fontSize: 22,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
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
                const SizedBox(width: 7),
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
                    color: AppTheme.labelTertiary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  WeeklyWrappedService.formatCompact(top.minutes),
                  key: const Key('wrapped_top_bottleneck_duration'),
                  style: AppTheme.headline.copyWith(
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
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: Container(
                height: 5,
                color: AppTheme.tertiarySystemBackground,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: shareRatio,
                  heightFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: top.color,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 3. How Your Day Looked Based Upon Average of That Week
class _AverageDayCard extends StatelessWidget {
  final WrappedWeekReport week;
  final int? selectedHour;
  final ValueChanged<int> onSelectHour;

  const _AverageDayCard({
    required this.week,
    required this.selectedHour,
    required this.onSelectHour,
  });

  @override
  Widget build(BuildContext context) {
    final maxHourAvg = week.hourlyAverage.fold<double>(
      1.0,
      (m, slot) => slot.avgMinutes > m ? slot.avgMinutes : m,
    );
    final maxPeriodAvg = week.periodAverages.fold<double>(
      1.0,
      (m, p) => p.avgMinutes > m ? p.avgMinutes : m,
    );
    final activeSlot =
        selectedHour != null ? week.hourlyAverage[selectedHour!] : null;

    return Container(
      key: const Key('wrapped_average_day_card'),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: AppTheme.obsidianCardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'HOW YOUR AVERAGE DAY LOOKED',
                style: AppTheme.caption2.copyWith(
                  fontFamily: AppTheme.headingFont,
                  letterSpacing: 1.1,
                  fontSize: 11,
                  color: AppTheme.labelTertiary,
                ),
              ),
              const Spacer(),
              Text(
                '${week.activeDaysCount}/${week.elapsedDays} days',
                style: AppTheme.caption1.copyWith(
                  fontSize: 12,
                  color: AppTheme.labelSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!week.hasData)
            Text(
              'Track focus sessions to see your average day unfold.',
              style: AppTheme.subheadline.copyWith(
                color: AppTheme.labelSecondary,
              ),
            )
          else ...[
            // Summary line: active day window & peak hour
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  WeeklyWrappedService.formatHHMM(
                    week.dailyAvgMinutes.round(),
                  ),
                  style: AppTheme.title2.copyWith(
                    fontSize: 24,
                    letterSpacing: -0.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'average per day',
                  style: AppTheme.subheadline.copyWith(
                    fontSize: 13.5,
                    color: AppTheme.labelSecondary,
                  ),
                ),
              ],
            ),
            if (week.avgStartMinuteOfDay != null &&
                week.avgEndMinuteOfDay != null) ...[
              const SizedBox(height: 4),
              Text(
                'Typical window: ${WeeklyWrappedService.formatMinuteOfDay(week.avgStartMinuteOfDay!)} – ${WeeklyWrappedService.formatMinuteOfDay(week.avgEndMinuteOfDay!)}${week.peakHour != null ? ' · Peak ${WeeklyWrappedService.formatHourShort(week.peakHour!)}' : ''}',
                style: AppTheme.caption1.copyWith(
                  fontSize: 12.5,
                  color: AppTheme.labelSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],

            const SizedBox(height: 20),

            // 24-hour average day bar timeline
            SizedBox(
              height: 92,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final slot in week.hourlyAverage)
                    Expanded(
                      child: GestureDetector(
                        key: Key('wrapped_hour_slot_${slot.hour}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelectHour(slot.hour),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1.5),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 140),
                              opacity: selectedHour != null &&
                                      selectedHour != slot.hour
                                  ? 0.32
                                  : 1.0,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: slot.avgMinutes <= 0
                                      ? 3.0
                                      : math.max(
                                          7.0,
                                          (slot.avgMinutes / maxHourAvg) * 86.0,
                                        ),
                                  child: slot.slices.isEmpty
                                      ? Container(
                                          color:
                                              AppTheme.tertiarySystemBackground,
                                        )
                                      : Column(
                                          children: [
                                            for (final sl in slot.slices)
                                              Expanded(
                                                flex: math.max(1, sl.minutes),
                                                child: Container(
                                                  color: sl.color,
                                                ),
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
                ],
              ),
            ),
            const SizedBox(height: 7),
            // 24h axis markers
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final lbl in ['12a', '6a', '12p', '6p', '12a'])
                  Text(
                    lbl,
                    style: AppTheme.caption2.copyWith(
                      fontSize: 10.5,
                      color: AppTheme.labelTertiary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),

            // Selected hour tooltip when tapped
            if (activeSlot != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: AppTheme.tertiarySystemBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text(
                      '${WeeklyWrappedService.formatHourShort(activeSlot.hour)} – ${WeeklyWrappedService.formatHourShort(activeSlot.hour + 1)}',
                      style: AppTheme.headline.copyWith(
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        activeSlot.avgMinutes > 0
                            ? 'avg ${WeeklyWrappedService.formatCompact(activeSlot.avgMinutes.round())}/day${activeSlot.slices.isNotEmpty ? ' · ${activeSlot.slices.first.name}' : ''}'
                            : 'Usually quiet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppTheme.caption1.copyWith(
                          fontSize: 12,
                          color: AppTheme.labelSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 18),
            Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
            const SizedBox(height: 14),

            // Morning / Afternoon / Evening / Night average breakdown
            for (int i = 0; i < week.periodAverages.length; i++) ...[
              if (i > 0) const SizedBox(height: 13),
              _DayPeriodRow(
                period: week.periodAverages[i],
                maxPeriodAvg: maxPeriodAvg,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DayPeriodRow extends StatelessWidget {
  final WrappedDayPeriodAverage period;
  final double maxPeriodAvg;

  const _DayPeriodRow({
    required this.period,
    required this.maxPeriodAvg,
  });

  @override
  Widget build(BuildContext context) {
    final avgRounded = period.avgMinutes.round();
    final ratio = period.avgMinutes <= 0
        ? 0.0
        : (period.avgMinutes / maxPeriodAvg).clamp(0.04, 1.0);
    final fillColor = period.topChatColor ?? AppTheme.labelPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              period.label,
              style: AppTheme.headline.copyWith(
                fontSize: 13.5,
                color: avgRounded > 0
                    ? AppTheme.labelPrimary
                    : AppTheme.labelTertiary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              period.windowLabel,
              style: AppTheme.caption2.copyWith(
                fontSize: 11,
                color: AppTheme.labelTertiary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (period.topChatName != null && avgRounded > 0) ...[
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: fillColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${period.topChatName!} · ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.caption1.copyWith(
                          fontSize: 12,
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                    ),
                  ],
                  Text(
                    avgRounded > 0
                        ? 'avg ${WeeklyWrappedService.formatCompact(avgRounded)}'
                        : '0m',
                    style: AppTheme.caption1.copyWith(
                      fontFamily: avgRounded > 0
                          ? AppTheme.headingFont
                          : AppTheme.bodyFont,
                      fontWeight:
                          avgRounded > 0 ? FontWeight.w500 : FontWeight.w400,
                      fontSize: 12.5,
                      color: avgRounded > 0
                          ? AppTheme.labelPrimary
                          : AppTheme.labelTertiary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: Container(
            height: 4.5,
            color: AppTheme.tertiarySystemBackground,
            alignment: Alignment.centerLeft,
            child: ratio > 0
                ? FractionallySizedBox(
                    widthFactor: ratio,
                    heightFactor: 1,
                    child: Row(
                      children: [
                        for (final sl in period.slices)
                          Expanded(
                            flex: math.max(1, sl.minutes),
                            child: Container(color: sl.color),
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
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
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.labelPrimary
              : AppTheme.secondarySystemBackground,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? AppTheme.labelPrimary : AppTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: AppTheme.caption1.copyWith(
            fontFamily: selected ? AppTheme.headingFont : AppTheme.bodyFont,
            fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
            color:
                selected ? AppTheme.systemBackground : AppTheme.labelSecondary,
          ),
        ),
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
        padding: const EdgeInsets.all(20),
        decoration: AppTheme.obsidianCardDecoration(radius: 20),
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
        Container(
          padding: const EdgeInsets.all(18),
          decoration: AppTheme.obsidianCardDecoration(radius: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    obs.isStarredObsession
                        ? '★ OBSESSION DISSECTION'
                        : '#1 CHAT DISSECTION',
                    style: AppTheme.caption2.copyWith(
                      fontFamily: AppTheme.headingFont,
                      letterSpacing: 1.1,
                      fontSize: 11,
                      color: AppTheme.labelTertiary,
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
                    obs.isParticleWeek ? 'Particle' : 'Wave',
                    style: AppTheme.caption1.copyWith(
                      fontFamily: AppTheme.headingFont,
                      color: AppTheme.labelPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                obs.habitName,
                style: AppTheme.title2.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 4),
              Text(
                WeeklyWrappedService.formatHHMM(obs.totalMinutes),
                style: AppTheme.largeTitle.copyWith(
                  fontSize: 32,
                  color: obs.color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 16),
              Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
              const SizedBox(height: 14),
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
              const SizedBox(height: 18),
              SizedBox(
                height: 92,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < 7; i++)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 18,
                              height: obs.dailyMinutes[i] <= 0
                                  ? 4.0
                                  : math.max(
                                      8.0,
                                      (obs.dailyMinutes[i] / maxDay) * 62.0,
                                    ),
                              decoration: BoxDecoration(
                                color: obs.dailyMinutes[i] <= 0
                                    ? AppTheme.tertiarySystemBackground
                                    : obs.color,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              shortDays[i],
                              style: AppTheme.caption2.copyWith(
                                color: AppTheme.labelTertiary,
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
        if (obs.bottleneckBreakdown.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.obsidianCardDecoration(radius: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'WHERE THE DEPTH WENT',
                  style: AppTheme.caption2.copyWith(
                    fontFamily: AppTheme.headingFont,
                    letterSpacing: 1.1,
                    fontSize: 11,
                    color: AppTheme.labelTertiary,
                  ),
                ),
                const SizedBox(height: 12),
                for (int i = 0; i < obs.bottleneckBreakdown.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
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
                        const SizedBox(width: 10),
                        Text(
                          WeeklyWrappedService.formatCompact(
                            obs.bottleneckBreakdown[i].minutes,
                          ),
                          style: AppTheme.headline.copyWith(
                            fontSize: 13.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < obs.bottleneckBreakdown.length - 1)
                    Divider(
                      height: 0.75,
                      thickness: 0.75,
                      color: AppTheme.separator,
                    ),
                ],
              ],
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
