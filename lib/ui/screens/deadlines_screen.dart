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
import 'package:habit_chats/ui/widgets/zen_voice_note_player.dart';
import 'package:intl/intl.dart';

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
/// Tomorrow -> This Week -> Upcoming.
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
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final upcoming = await widget.db.getUpcomingMilestones(now: now);

    if (mounted) {
      setState(() {
        _upcoming = upcoming;
        _loading = false;
      });
    }
  }

  List<_DeadlineSection> _buildSections() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dateFmt = DateFormat('d MMMM, EEEE');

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

  Future<void> _changeDate(UpcomingMilestoneEntry entry) async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    DateTime current;
    try {
      current = HabitDateUtils.parseLocalDateKey(entry.milestone.dueDateKey);
    } catch (_) {
      current = now;
    }
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now.add(const Duration(days: 365 * 3));
    final initial = current.isBefore(firstDate)
        ? firstDate
        : (current.isAfter(lastDate) ? lastDate : current);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (ctx, child) => Theme(
        data: AppTheme.currentTheme,
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final newDateKey = HabitDateUtils.toLocalDateKey(picked);
    if (newDateKey == entry.milestone.dueDateKey) return;

    final updatedMilestones = entry.bottleneck.milestones
        .map(
          (m) => m.id == entry.milestone.id
              ? m.copyWith(
                  dueDateKey: newDateKey,
                  updatedAtMs: DateTime.now().millisecondsSinceEpoch,
                )
              : m,
        )
        .toList()
      ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));

    final updated = await widget.db.updateBottleneck(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
      milestones: updatedMilestones,
    );
    final sharedLink = await widget.db.getSharedChatLink(entry.habit.id);
    if (updated != null && sharedLink != null) {
      unawaited(
        ZenAccountService(db: widget.db).pushSharedBottleneckEdit(
          habitId: entry.habit.id,
          bottleneck: updated,
        ),
      );
    }
    await _load();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(ZenAccountService(db: widget.db).syncNow());
    if (widget.onChanged != null) {
      unawaited(widget.onChanged!());
    }
  }

  Future<void> _openBottleneck(Habit habit, BottleneckItem bottleneck) async {
    final accent = GoogleCalendarColors.byId(habit.calendarColorId).color;
    final sharedLink = await widget.db.getSharedChatLink(habit.id);
    final trackerNotes = await widget.db.getTrackerNotesForBottleneck(
      habit.id,
      bottleneck.id,
    );
    if (!mounted) return;
    final res = await Navigator.of(context).push<BottleneckPageResult>(
      CupertinoPageRoute(
        builder: (_) => BottleneckPageScreen(
          habitName: habit.name,
          accentColor: accent,
          existing: bottleneck,
          canArchive: !(sharedLink?.isMember ?? false),
          canFocus: false,
          completedTrackerNotes: trackerNotes,
          onAutoSave: (title, solutionNotes, photoPaths, milestones) async {
            final cleanTitle = title.trim();
            if (cleanTitle.isEmpty) return;
            final updated = await widget.db.updateBottleneck(
              habitId: habit.id,
              bottleneckId: bottleneck.id,
              title: cleanTitle,
              solutionNotes: solutionNotes,
              photoPaths: photoPaths,
              milestones: milestones,
            );
            if (updated != null && sharedLink != null) {
              unawaited(
                ZenAccountService(db: widget.db).pushSharedBottleneckEdit(
                  habitId: habit.id,
                  bottleneck: updated,
                ),
              );
            }
            unawaited(ZenAccountService(db: widget.db).syncNow());
          },
        ),
      ),
    );
    if (res == null) return;

    if (!res.discardChanges) {
      BottleneckItem? updated;
      if (res.archived) {
        updated = await widget.db.updateBottleneck(
          habitId: habit.id,
          bottleneckId: bottleneck.id,
          isArchived: true,
        );
      } else if (res.setOvercome != null) {
        updated = await widget.db.updateBottleneck(
          habitId: habit.id,
          bottleneckId: bottleneck.id,
          isOvercome: res.setOvercome!,
        );
      } else if (!res.alreadySaved && res.title.trim().isNotEmpty) {
        updated = await widget.db.updateBottleneck(
          habitId: habit.id,
          bottleneckId: bottleneck.id,
          title: res.title.trim(),
          solutionNotes: res.solutionNotes,
          photoPaths: res.photoPaths,
          milestones: res.milestones,
        );
      }

      if (updated != null && sharedLink != null) {
        unawaited(
          ZenAccountService(db: widget.db).pushSharedBottleneckEdit(
            habitId: habit.id,
            bottleneck: updated,
          ),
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
                        child: SizedBox(
                          height: 52,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                IconButton(
                                  key: const Key('deadlines_back_button'),
                                  icon: Icon(
                                    CupertinoIcons.chevron_back,
                                    size: 21,
                                    color: AppTheme.labelPrimary,
                                  ),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        'Deadlines',
                                        key:
                                            const Key('deadlines_screen_title'),
                                        style: AppTheme.navTitle.copyWith(
                                          height: 1.0,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          summaryParts.join(' · '),
                                          key: const Key(
                                            'deadlines_summary_inline',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.action.copyWith(
                                            height: 1.0,
                                            fontWeight: FontWeight.w400,
                                            color: overdueCount > 0
                                                ? AppTheme.systemRed
                                                : AppTheme.labelSecondary,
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
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  if (sections.isEmpty)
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
                    // Dated sections: Overdue -> Today -> Tomorrow -> This Week -> Upcoming
                    for (final section in sections)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      section.title,
                                      style: AppTheme.action.copyWith(
                                        color: section.titleColor ??
                                            AppTheme.labelPrimary,
                                      ),
                                    ),
                                    if (section.subtitle != null) ...[
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          section.subtitle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.action.copyWith(
                                            fontWeight: FontWeight.w400,
                                            color: AppTheme.labelSecondary,
                                          ),
                                        ),
                                      ),
                                    ] else
                                      const Spacer(),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${section.entries.length}',
                                      style: AppTheme.meta.copyWith(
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
                                    onChangeDate: () => _changeDate(entry),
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
  final VoidCallback onChangeDate;
  final VoidCallback onTap;

  const _DeadlineCard({
    required this.entry,
    required this.dateBadge,
    required this.onComplete,
    required this.onChangeDate,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = GoogleCalendarColors.byId(entry.habit.calendarColorId).color;
    final isOverdue = entry.daysUntilDue < 0;
    final isToday = entry.daysUntilDue == 0;
    final noteText = entry.milestone.note.trim();
    final titleLineH = AppTheme.firstLineHeight(context, AppTheme.reading);
    final metaLineH = AppTheme.firstLineHeight(context, AppTheme.meta);

    return ZenPressable(
      onTap: onTap,
      onLongPress: onChangeDate,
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
              child: SizedBox(
                width: 28,
                height: titleLineH,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    CupertinoIcons.circle,
                    size: 18,
                    color: isOverdue
                        ? AppTheme.systemRed
                        : AppTheme.labelSecondary,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (noteText.isNotEmpty || !entry.milestone.hasAudio)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            noteText.isNotEmpty
                                ? noteText
                                : entry.bottleneck.title,
                            style: AppTheme.reading,
                          ),
                        ),
                        if (!isToday) ...[
                          const SizedBox(width: 12),
                          GestureDetector(
                            key: Key(
                              'global_deadline_date_${entry.milestone.id}',
                            ),
                            behavior: HitTestBehavior.opaque,
                            onTap: onChangeDate,
                            child: Text(
                              dateBadge,
                              style: AppTheme.meta.copyWith(
                                fontFamily: AppTheme.headingFont,
                                color: isOverdue
                                    ? AppTheme.systemRed
                                    : AppTheme.labelSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  if (entry.milestone.hasAudio) ...[
                    if (noteText.isNotEmpty) const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: ZenVoiceNotePlayer(
                            path: entry.milestone.audioPath!,
                            durationSec: entry.milestone.audioDurationSec ?? 1,
                            compact: true,
                          ),
                        ),
                        if (!isToday && noteText.isEmpty) ...[
                          const SizedBox(width: 12),
                          GestureDetector(
                            key: Key(
                              'global_deadline_date_${entry.milestone.id}',
                            ),
                            behavior: HitTestBehavior.opaque,
                            onTap: onChangeDate,
                            child: Text(
                              dateBadge,
                              style: AppTheme.meta.copyWith(
                                fontFamily: AppTheme.headingFont,
                                color: isOverdue
                                    ? AppTheme.systemRed
                                    : AppTheme.labelSecondary,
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
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: metaLineH,
                        child: Center(
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          noteText.isNotEmpty &&
                                  noteText != entry.bottleneck.title
                              ? '${entry.bottleneck.title} · ${entry.habit.name}'
                              : entry.habit.name,
                          style: AppTheme.meta,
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
    );
  }
}
