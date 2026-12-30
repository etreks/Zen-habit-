import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/screens/bottleneck_page_screen.dart';
import 'package:habit_chats/ui/screens/habit_chat_screen.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:intl/intl.dart';

class _UndatedBottleneckEntry {
  final Habit habit;
  final BottleneckItem bottleneck;

  const _UndatedBottleneckEntry({
    required this.habit,
    required this.bottleneck,
  });
}

class _DeadlineSection {
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final List<UpcomingMilestoneEntry> entries;

  const _DeadlineSection({
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.entries,
  });
}

/// Full-page chronological Deadlines screen for Zen (pure dark mode).
/// Lists all pending bottleneck deadlines ordered from Overdue -> Today ->
/// Tomorrow -> This Week -> Later, plus any active undated bottlenecks below.
class DeadlinesScreen extends StatefulWidget {
  final AppDatabase db;
  final GoogleCalendarService calendarService;
  final Future<void> Function()? onChanged;

  const DeadlinesScreen({
    super.key,
    required this.db,
    required this.calendarService,
    this.onChanged,
  });

  @override
  State<DeadlinesScreen> createState() => _DeadlinesScreenState();
}

class _DeadlinesScreenState extends State<DeadlinesScreen> {
  List<UpcomingMilestoneEntry> _upcoming = const [];
  List<_UndatedBottleneckEntry> _undated = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final upcoming = await widget.db.getUpcomingMilestones(now: now);
    final topHabits = await widget.db.getTopLevelHabits();

    final undated = <_UndatedBottleneckEntry>[];
    for (final habit in topHabits) {
      final bottlenecks = await widget.db.getBottlenecksForHabit(habit.id);
      for (final bn in bottlenecks) {
        if (bn.isOvercome) continue;
        final hasPendingMilestone = bn.milestones.any(
          (m) => !m.isCompleted && m.dueDateKey.trim().isNotEmpty,
        );
        if (!hasPendingMilestone) {
          undated.add(_UndatedBottleneckEntry(habit: habit, bottleneck: bn));
        }
      }
    }

    if (mounted) {
      setState(() {
        _upcoming = upcoming;
        _undated = undated;
        _loading = false;
      });
    }
  }

  List<_DeadlineSection> _buildSections() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dateFmt = DateFormat('EEE, MMM d');

    final overdue = <UpcomingMilestoneEntry>[];
    final dueToday = <UpcomingMilestoneEntry>[];
    final dueTomorrow = <UpcomingMilestoneEntry>[];
    final thisWeek = <UpcomingMilestoneEntry>[];
    final later = <UpcomingMilestoneEntry>[];

    for (final entry in _upcoming) {
      final d = entry.daysUntilDue;
      if (d < 0) {
        overdue.add(entry);
      } else if (d == 0) {
        dueToday.add(entry);
      } else if (d == 1) {
        dueTomorrow.add(entry);
      } else if (d <= 7) {
        thisWeek.add(entry);
      } else {
        later.add(entry);
      }
    }

    return [
      if (overdue.isNotEmpty)
        _DeadlineSection(
          title: 'Overdue',
          titleColor: AppTheme.systemRed,
          entries: overdue,
        ),
      if (dueToday.isNotEmpty)
        _DeadlineSection(
          title: 'Today',
          subtitle: dateFmt.format(today),
          entries: dueToday,
        ),
      if (dueTomorrow.isNotEmpty)
        _DeadlineSection(
          title: 'Tomorrow',
          subtitle: dateFmt.format(tomorrow),
          entries: dueTomorrow,
        ),
      if (thisWeek.isNotEmpty)
        _DeadlineSection(
          title: 'This Week',
          entries: thisWeek,
        ),
      if (later.isNotEmpty)
        _DeadlineSection(
          title: 'Upcoming',
          entries: later,
        ),
    ];
  }

  Future<void> _toggleComplete(UpcomingMilestoneEntry entry) async {
    HapticFeedback.selectionClick();
    await widget.db.toggleBottleneckMilestone(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
      milestoneId: entry.milestone.id,
      completed: true,
    );
    await _load();
    if (widget.onChanged != null) {
      unawaited(widget.onChanged!());
    }
  }

  Future<void> _openBottleneck(Habit habit, BottleneckItem bottleneck) async {
    final accent = GoogleCalendarColors.byId(habit.calendarColorId).color;
    final res = await Navigator.of(context).push<BottleneckPageResult>(
      CupertinoPageRoute(
        builder: (_) => BottleneckPageScreen(
          habitName: habit.name,
          accentColor: accent,
          existing: bottleneck,
        ),
      ),
    );
    if (res == null) return;

    if (!res.discardChanges) {
      if (res.deleted) {
        await widget.db.deleteBottleneck(
          habitId: habit.id,
          bottleneckId: bottleneck.id,
        );
        await ZenAccountService(db: widget.db)
            .recordDeletedBottleneckId(bottleneck.id);
      } else if (res.title.trim().isNotEmpty) {
        await widget.db.updateBottleneck(
          habitId: habit.id,
          bottleneckId: bottleneck.id,
          title: res.title.trim(),
          solutionNotes: res.solutionNotes,
          photoPaths: res.photoPaths,
          milestones: res.milestones,
        );
      }

      await _load();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(ZenAccountService(db: widget.db).syncNow());
      if (widget.onChanged != null) {
        unawaited(widget.onChanged!());
      }
    }

    if (!mounted) return;
    if (res.navigateToHome) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else if (res.switchToTracker) {
      await Navigator.of(context).push(
        CupertinoPageRoute(
          builder: (_) => HabitChatScreen(
            db: widget.db,
            calendarService: widget.calendarService,
            habitId: habit.id,
          ),
        ),
      );
      await _load();
    }
  }

  String _formatDateBadge(UpcomingMilestoneEntry entry) {
    final d = entry.daysUntilDue;
    if (d < 0) return 'Overdue ${d.abs()}d';
    if (d == 0) return 'Today';
    if (d == 1) return 'Tomorrow';
    try {
      final dt = HabitDateUtils.parseLocalDateKey(entry.milestone.dueDateKey);
      if (d <= 7) {
        return DateFormat('EEE, MMM d').format(dt);
      }
      return DateFormat('MMM d').format(dt);
    } catch (_) {
      return '${d}d';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = _buildSections();
    final overdueCount = _upcoming.where((e) => e.daysUntilDue < 0).length;
    final todayCount = _upcoming.where((e) => e.daysUntilDue == 0).length;

    final summaryParts = <String>[
      '${_upcoming.length} ${_upcoming.length == 1 ? 'deadline' : 'deadlines'}',
      if (overdueCount > 0) '$overdueCount overdue',
      if (todayCount > 0) '$todayCount today',
    ];

    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 13))
          : RefreshIndicator(
              onRefresh: _load,
              color: AppTheme.labelPrimary,
              backgroundColor: AppTheme.secondarySystemBackground,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // Minimal Swiss top bar
                  SliverToBoxAdapter(
                    child: ZenGlassContainer(
                      borderRadius: BorderRadius.zero,
                      blurSigma: 22,
                      borderColor: Colors.transparent,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 20, 14),
                          child: Row(
                            children: [
                              ZenPressable(
                                key: const Key('deadlines_back_button'),
                                pressedScale: 0.88,
                                onTap: () => Navigator.of(context).pop(),
                                child: SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: Icon(
                                    CupertinoIcons.chevron_back,
                                    size: 21,
                                    color: AppTheme.labelPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Deadlines',
                                      key: const Key('deadlines_screen_title'),
                                      style: AppTheme.largeTitle.copyWith(
                                        fontSize: 25,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      summaryParts.join(' · '),
                                      style: AppTheme.caption1.copyWith(
                                        color: overdueCount > 0
                                            ? AppTheme.systemRed
                                            : AppTheme.labelSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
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
                    ),
                  ),

                  if (sections.isEmpty && _undated.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 36),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.checkmark_circle,
                                size: 32,
                                color: AppTheme.labelSecondary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'All clear',
                                style: AppTheme.title3,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'No upcoming bottleneck deadlines. Add a date inside any bottleneck to see it here.',
                                textAlign: TextAlign.center,
                                style: AppTheme.subheadline,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    if (sections.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.secondarySystemBackground,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              'No dated deadlines yet. Tap any bottleneck below to set a due date.',
                              style: AppTheme.subheadline,
                            ),
                          ),
                        ),
                      ),

                    // Dated sections: Overdue -> Today -> Tomorrow -> This Week -> Upcoming
                    for (final section in sections)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                                child: Row(
                                  children: [
                                    Text(
                                      section.title,
                                      style: AppTheme.footnote.copyWith(
                                        fontFamily: AppTheme.headingFont,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13,
                                        color: section.titleColor ??
                                            AppTheme.labelPrimary,
                                      ),
                                    ),
                                    if (section.subtitle != null) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        section.subtitle!,
                                        style: AppTheme.caption1.copyWith(
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    Text(
                                      '${section.entries.length}',
                                      style: AppTheme.caption1.copyWith(
                                        color: AppTheme.labelSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (final entry in section.entries)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _DeadlineCard(
                                    entry: entry,
                                    dateBadge: _formatDateBadge(entry),
                                    onComplete: () => _toggleComplete(entry),
                                    onTap: () => _openBottleneck(
                                      entry.habit,
                                      entry.bottleneck,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                    // Undated active bottlenecks (so nothing falls through the cracks)
                    if (_undated.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                                child: Row(
                                  children: [
                                    Text(
                                      'No Deadline',
                                      style: AppTheme.footnote.copyWith(
                                        fontFamily: AppTheme.headingFont,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13,
                                        color: AppTheme.labelSecondary,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '${_undated.length}',
                                      style: AppTheme.caption1.copyWith(
                                        color: AppTheme.labelSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (final item in _undated)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _UndatedBottleneckCard(
                                    entry: item,
                                    onTap: () => _openBottleneck(
                                      item.habit,
                                      item.bottleneck,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                    const SliverToBoxAdapter(child: SizedBox(height: 36)),
                  ],
                ],
              ),
            ),
    );
  }
}

class _DeadlineCard extends StatelessWidget {
  final UpcomingMilestoneEntry entry;
  final String dateBadge;
  final VoidCallback onComplete;
  final VoidCallback onTap;

  const _DeadlineCard({
    required this.entry,
    required this.dateBadge,
    required this.onComplete,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = GoogleCalendarColors.byId(entry.habit.calendarColorId).color;
    final isOverdue = entry.daysUntilDue < 0;
    final isToday = entry.daysUntilDue == 0;
    final noteText = entry.milestone.note.trim();

    return ZenPressable(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.secondarySystemBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.fromLTRB(14, 14, 15, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onComplete,
              child: Padding(
                padding: const EdgeInsets.only(top: 1, right: 12),
                child: Icon(
                  CupertinoIcons.circle,
                  size: 20,
                  color: isOverdue
                      ? AppTheme.systemRed
                      : AppTheme.labelSecondary,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    noteText.isNotEmpty ? noteText : entry.bottleneck.title,
                    style: AppTheme.headline.copyWith(
                      fontSize: 15,
                      height: 1.35,
                      color: AppTheme.labelPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          noteText.isNotEmpty &&
                                  noteText != entry.bottleneck.title
                              ? '${entry.bottleneck.title} · ${entry.habit.name}'
                              : entry.habit.name,
                          style: AppTheme.caption1.copyWith(
                            color: AppTheme.labelSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                dateBadge,
                style: AppTheme.caption1.copyWith(
                  fontFamily: AppTheme.headingFont,
                  fontSize: 12,
                  color: isOverdue
                      ? AppTheme.systemRed
                      : (isToday
                          ? AppTheme.labelPrimary
                          : AppTheme.labelSecondary),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UndatedBottleneckCard extends StatelessWidget {
  final _UndatedBottleneckEntry entry;
  final VoidCallback onTap;

  const _UndatedBottleneckCard({
    required this.entry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = GoogleCalendarColors.byId(entry.habit.calendarColorId).color;

    return ZenPressable(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.secondarySystemBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.bottleneck.title,
                    style: AppTheme.headline.copyWith(
                      fontSize: 14.5,
                      height: 1.35,
                      color: AppTheme.labelPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.habit.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption1.copyWith(
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Add date',
              style: AppTheme.caption1.copyWith(
                color: AppTheme.labelSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
