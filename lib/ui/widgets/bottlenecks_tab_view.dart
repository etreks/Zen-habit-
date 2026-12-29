import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/ui/screens/bottleneck_page_screen.dart';
import 'package:intl/intl.dart';

/// Brutalistic, box-free Notion-like toggle list for a chat's bottlenecks.
/// No bordered card boxes — only crisp 0.75px hairline dividers.
/// Tapping any heading unfolds its interactive notes (`[ ]` checkboxes),
/// milestones (deadlines), photos, and hairline text actions inline.
class BottlenecksTabView extends StatefulWidget {
  final String habitName;
  final Color accentColor;
  final List<BottleneckItem> bottlenecks;
  final Map<String, int> dedicatedMinutesById;
  final String? selectedBottleneckId;
  final Future<void> Function(
    String title,
    String solutionNotes,
    List<String> photoPaths,
    List<BottleneckMilestone> milestones,
  ) onCreate;
  final Future<void> Function(
    BottleneckItem item,
    String title,
    String solutionNotes,
    List<String> photoPaths,
    List<BottleneckMilestone> milestones,
  ) onUpdate;
  final Future<void> Function(
    BottleneckItem item,
    BottleneckMilestone milestone,
    bool completed,
  ) onToggleMilestone;
  final Future<void> Function(BottleneckItem item, bool overcome)
      onToggleOvercome;
  final Future<void> Function(BottleneckItem item) onDelete;
  final void Function(BottleneckItem item) onFocusNow;

  const BottlenecksTabView({
    super.key,
    required this.habitName,
    required this.accentColor,
    required this.bottlenecks,
    required this.dedicatedMinutesById,
    required this.selectedBottleneckId,
    required this.onCreate,
    required this.onUpdate,
    required this.onToggleMilestone,
    required this.onToggleOvercome,
    required this.onDelete,
    required this.onFocusNow,
  });

  @override
  State<BottlenecksTabView> createState() => _BottlenecksTabViewState();
}

class _BottlenecksTabViewState extends State<BottlenecksTabView>
    with AutomaticKeepAliveClientMixin {
  final Set<String> _expandedIds = <String>{};

  @override
  bool get wantKeepAlive => true;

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
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Text(
                    'Photo unavailable',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPageEditor({BottleneckItem? existing}) async {
    final result = await Navigator.of(context).push<BottleneckPageResult>(
      CupertinoPageRoute(
        builder: (_) => BottleneckPageScreen(
          habitName: widget.habitName,
          accentColor: widget.accentColor,
          existing: existing,
        ),
      ),
    );
    if (result == null) return;
    if (result.deleted && existing != null) {
      await widget.onDelete(existing);
      return;
    }
    if (result.title.trim().isEmpty) return;
    if (existing == null) {
      await widget.onCreate(
        result.title,
        result.solutionNotes,
        result.photoPaths,
        result.milestones,
      );
    } else {
      await widget.onUpdate(
        existing,
        result.title,
        result.solutionNotes,
        result.photoPaths,
        result.milestones,
      );
    }
  }

  Future<void> _toggleInlineNoteCheckbox(
    BottleneckItem item,
    int lineIndex,
  ) async {
    final lines = item.solutionNotes.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final line = lines[lineIndex];
    final trimmed = line.trimLeft();
    final indent = line.substring(0, line.length - trimmed.length);
    if (trimmed.startsWith('[ ] ')) {
      lines[lineIndex] = '$indent[x] ${trimmed.substring(4)}';
    } else if (trimmed.startsWith('[x] ') || trimmed.startsWith('[X] ')) {
      lines[lineIndex] = '$indent[ ] ${trimmed.substring(4)}';
    } else {
      return;
    }
    HapticFeedback.selectionClick();
    await widget.onUpdate(
      item,
      item.title,
      lines.join('\n'),
      item.photoPaths,
      item.milestones,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    final active = widget.bottlenecks.where((b) => !b.isOvercome).toList();

    return Stack(
      children: [
        if (active.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'No bottlenecks yet',
                    style: AppBrand.isNow
                        ? AppTheme.editorialItalic.copyWith(fontSize: 24)
                        : AppTheme.headline,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap + to open a page for notes and deadlines.',
                    textAlign: TextAlign.center,
                    style: AppTheme.subheadline,
                  ),
                ],
              ),
            ),
          )
        else
          ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
            children: [
              // Zero boxes: crisp hairline-separated brutalist toggles
              for (int i = 0; i < active.length; i++) ...[
                _BottleneckBrutalistToggle(
                  item: active[i],
                  minutes: widget.dedicatedMinutesById[active[i].id] ?? 0,
                  isExpanded: _expandedIds.contains(active[i].id),
                  isSelectedForTimer:
                      widget.selectedBottleneckId == active[i].id,
                  accentColor: widget.accentColor,
                  onToggleExpand: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (_expandedIds.contains(active[i].id)) {
                        _expandedIds.remove(active[i].id);
                      } else {
                        _expandedIds.add(active[i].id);
                      }
                    });
                  },
                  onToggleNoteCheckbox: (lineIdx) =>
                      _toggleInlineNoteCheckbox(active[i], lineIdx),
                  onToggleMilestone: (m, done) =>
                      widget.onToggleMilestone(active[i], m, done),
                  onFocusNow: () => widget.onFocusNow(active[i]),
                  onEdit: () => _openPageEditor(existing: active[i]),
                  onToggleOvercome: () =>
                      widget.onToggleOvercome(active[i], true),
                  onOpenPhoto: _openPhotoViewer,
                ),
              ],
            ],
          ),

        // Floating + button opening full-page Bottleneck editor
        Positioned(
          right: 20,
          bottom: 22,
          child: SafeArea(
            top: false,
            child: GestureDetector(
              key: const Key('add_bottleneck_fab'),
              onTap: () => _openPageEditor(),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppBrand.isNow
                      ? AppTheme.nowOrange
                      : AppTheme.labelPrimary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  CupertinoIcons.plus,
                  size: 21,
                  color: AppBrand.isNow
                      ? AppTheme.nowCream
                      : AppTheme.systemBackground,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BottleneckBrutalistToggle extends StatelessWidget {
  final BottleneckItem item;
  final int minutes;
  final bool isExpanded;
  final bool isSelectedForTimer;
  final Color accentColor;
  final VoidCallback onToggleExpand;
  final ValueChanged<int> onToggleNoteCheckbox;
  final void Function(BottleneckMilestone m, bool done) onToggleMilestone;
  final VoidCallback onFocusNow;
  final VoidCallback onEdit;
  final VoidCallback onToggleOvercome;
  final void Function(String path) onOpenPhoto;

  const _BottleneckBrutalistToggle({
    required this.item,
    required this.minutes,
    required this.isExpanded,
    required this.isSelectedForTimer,
    required this.accentColor,
    required this.onToggleExpand,
    required this.onToggleNoteCheckbox,
    required this.onToggleMilestone,
    required this.onFocusNow,
    required this.onEdit,
    required this.onToggleOvercome,
    required this.onOpenPhoto,
  });

  String _formatDateShort(String dateKey) {
    try {
      final d = HabitDateUtils.parseLocalDateKey(dateKey);
      return DateFormat('MMM d').format(d);
    } catch (_) {
      return dateKey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dedicatedLabel = BottleneckItem.formatDedicatedTime(minutes);
    final nextMilestone = item.nextPendingMilestone;
    final nextDays = nextMilestone?.daysUntilDue();
    final isOverdue = nextDays != null && nextDays < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: Key('bottleneck_toggle_${item.id}'),
          onTap: onToggleExpand,
          splashColor: Colors.transparent,
          highlightColor: AppTheme.separator.withValues(alpha: 0.4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: AppBrand.isNow
                            ? AppTheme.editorialItalic.copyWith(
                                fontSize: 26,
                                height: 1.15,
                              )
                            : AppTheme.title2.copyWith(
                                fontSize: 22,
                                letterSpacing: -0.45,
                                height: 1.2,
                              ),
                      ),
                      if (isSelectedForTimer ||
                          (nextMilestone != null && nextDays != null)) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isSelectedForTimer) ...[
                              Text(
                                'PINNED',
                                style: AppTheme.eyebrow.copyWith(
                                  fontSize: 10,
                                  color: AppBrand.isNow
                                      ? AppTheme.nowOrange
                                      : AppTheme.adaptiveAccent(accentColor),
                                ),
                              ),
                              if (nextMilestone != null && nextDays != null)
                                const SizedBox(width: 10),
                            ],
                            if (nextMilestone != null && nextDays != null)
                              Text(
                                BottleneckMilestone.formatDaysLabel(nextDays)
                                    .toUpperCase(),
                                style: AppTheme.eyebrow.copyWith(
                                  fontSize: 10,
                                  color: isOverdue
                                      ? AppTheme.systemRed
                                      : AppTheme.labelTertiary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        dedicatedLabel,
                        key: Key('bottleneck_time_${item.id}'),
                        style: AppTheme.eyebrow.copyWith(
                          fontSize: 11.5,
                          letterSpacing: 0.4,
                          color: minutes > 0
                              ? AppTheme.labelPrimary
                              : AppTheme.labelTertiary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: isExpanded ? 0.25 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          CupertinoIcons.chevron_right,
                          size: 12,
                          color: AppTheme.labelTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: isExpanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Divider(
                        height: 0.75,
                        thickness: 0.75,
                        color: AppTheme.separator,
                      ),
                      const SizedBox(height: 14),
                      // Inline notes renderer matching BottleneckPageScreen verbatim
                      if (item.solutionNotes.trim().isNotEmpty)
                        _InteractiveNotesBlock(
                          notes: item.solutionNotes,
                          onToggleLine: onToggleNoteCheckbox,
                        )
                      else if (item.milestones.isEmpty &&
                          item.photoPaths.isEmpty)
                        Text(
                          'Empty page — tap Edit to write.',
                          style: AppTheme.body.copyWith(
                            fontSize: 15.5,
                            color: AppTheme.labelTertiary,
                          ),
                        ),

                      // Inline milestones / deadlines
                      if (item.milestones.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(
                          'DEADLINES',
                          style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
                        ),
                        const SizedBox(height: 8),
                        for (final m in item.milestones)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onToggleMilestone(m, !m.isCompleted);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    m.isCompleted
                                        ? CupertinoIcons
                                            .check_mark_circled_solid
                                        : CupertinoIcons.circle,
                                    size: 17,
                                    color: m.isCompleted
                                        ? AppTheme.systemGreen
                                        : AppTheme.labelTertiary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      m.note,
                                      style: AppTheme.body.copyWith(
                                        fontSize: 15,
                                        color: m.isCompleted
                                            ? AppTheme.labelTertiary
                                            : AppTheme.labelPrimary,
                                        decoration: m.isCompleted
                                            ? TextDecoration.lineThrough
                                            : TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    _formatDateShort(m.dueDateKey).toUpperCase(),
                                    style: AppTheme.eyebrow.copyWith(
                                      fontSize: 10.5,
                                      letterSpacing: 0.6,
                                      color: (!m.isCompleted &&
                                              m.daysUntilDue() < 0)
                                          ? AppTheme.systemRed
                                          : AppTheme.labelTertiary,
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

                      if (item.photoPaths.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 68,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: item.photoPaths.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final path = item.photoPaths[idx];
                              return GestureDetector(
                                onTap: () => onOpenPhoto(path),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    File(path),
                                    width: 68,
                                    height: 68,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 68,
                                      height: 68,
                                      color: AppTheme.tertiarySystemBackground,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        CupertinoIcons.photo,
                                        size: 16,
                                        color: AppTheme.labelTertiary,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      // Minimal brutalist text-only action row in Heimat Mono
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          _InlineActionLink(
                            key: Key('bottleneck_focus_${item.id}'),
                            label: 'Focus',
                            color: AppBrand.isNow
                                ? AppTheme.nowOrange
                                : AppTheme.labelPrimary,
                            onTap: onFocusNow,
                          ),
                          const SizedBox(width: 22),
                          _InlineActionLink(
                            key: Key('bottleneck_edit_${item.id}'),
                            label: 'Edit',
                            color: AppTheme.labelSecondary,
                            onTap: onEdit,
                          ),
                          const SizedBox(width: 22),
                          _InlineActionLink(
                            key: Key('bottleneck_overcome_${item.id}'),
                            label: 'Overcome',
                            color: AppTheme.systemGreen,
                            onTap: onToggleOvercome,
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _InteractiveNotesBlock extends StatelessWidget {
  final String notes;
  final ValueChanged<int> onToggleLine;

  const _InteractiveNotesBlock({
    required this.notes,
    required this.onToggleLine,
  });

  @override
  Widget build(BuildContext context) {
    final lines = notes.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < lines.length; i++) _buildLine(lines[i], i),
      ],
    );
  }

  Widget _buildLine(String raw, int index) {
    final trimmed = raw.trimLeft();
    final isUnchecked = trimmed.startsWith('[ ] ');
    final isChecked = trimmed.startsWith('[x] ') || trimmed.startsWith('[X] ');

    if (isUnchecked || isChecked) {
      final text = trimmed.substring(4);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onToggleLine(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3, right: 10),
                child: Icon(
                  isChecked
                      ? CupertinoIcons.checkmark_square_fill
                      : CupertinoIcons.square,
                  size: 17,
                  color: isChecked
                      ? AppTheme.systemGreen
                      : AppTheme.labelSecondary,
                ),
              ),
              Expanded(
                child: Text(
                  text,
                  style: AppTheme.body.copyWith(
                    fontSize: 15.5,
                    color: isChecked
                        ? AppTheme.labelTertiary
                        : AppTheme.labelPrimary,
                    decoration: isChecked
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (raw.isEmpty) return const SizedBox(height: 10);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Text(
        raw,
        style: AppTheme.body.copyWith(
          fontSize: 15.5,
          color: AppTheme.labelPrimary,
          height: 1.55,
        ),
      ),
    );
  }
}

class _InlineActionLink extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _InlineActionLink({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          label.toUpperCase(),
          style: AppTheme.eyebrow.copyWith(
            fontSize: 11,
            letterSpacing: 1.2,
            color: color,
          ),
        ),
      ),
    );
  }
}
