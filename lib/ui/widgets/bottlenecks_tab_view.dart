import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/ui/screens/bottleneck_page_screen.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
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
  final String? pinnedBottleneckId;
  final Future<void> Function(BottleneckItem item, bool pin)? onTogglePin;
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
  final Future<void> Function(BottleneckItem item) onArchive;
  final void Function(BottleneckItem item) onFocusNow;
  final VoidCallback? onReturnHome;
  final VoidCallback? onSwitchToTracker;
  final bool canAddBottleneck;
  final bool canArchive;
  final VoidCallback? onInvite;

  const BottlenecksTabView({
    super.key,
    required this.habitName,
    required this.accentColor,
    required this.bottlenecks,
    required this.dedicatedMinutesById,
    required this.selectedBottleneckId,
    this.pinnedBottleneckId,
    this.onTogglePin,
    required this.onCreate,
    required this.onUpdate,
    required this.onToggleMilestone,
    required this.onToggleOvercome,
    required this.onArchive,
    required this.onFocusNow,
    this.onReturnHome,
    this.onSwitchToTracker,
    this.canAddBottleneck = true,
    this.canArchive = true,
    this.onInvite,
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

  Future<void> _openPageEditor({BottleneckItem? existing}) async {
    final result = await Navigator.of(context).push<BottleneckPageResult>(
      CupertinoPageRoute(
        builder: (_) => BottleneckPageScreen(
          habitName: widget.habitName,
          accentColor: widget.accentColor,
          existing: existing,
          canArchive: widget.canArchive,
        ),
      ),
    );
    if (result == null) return;
    if (result.archived && existing != null) {
      await widget.onArchive(existing);
      return;
    }
    if (result.setOvercome != null && existing != null) {
      await widget.onToggleOvercome(existing, result.setOvercome!);
      return;
    }
    if (result.title.trim().isNotEmpty && !result.discardChanges) {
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
    if (result.navigateToHome) {
      widget.onReturnHome?.call();
    } else if (result.switchToTracker) {
      widget.onSwitchToTracker?.call();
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

  Future<void> _openBottleneckActionsSheet(BottleneckItem item) async {
    final isPinned = widget.pinnedBottleneckId == item.id;
    HapticFeedback.mediumImpact();

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.secondarySystemBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.title3.copyWith(fontSize: 17),
                  ),
                  const SizedBox(height: 14),
                  if (widget.onTogglePin != null)
                    InkWell(
                      key: const Key('bottleneck_action_toggle_pin'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(ctx).pop('pin'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isPinned
                                  ? CupertinoIcons.pin_slash
                                  : CupertinoIcons.pin_fill,
                              size: 18,
                              color: isPinned
                                  ? AppTheme.labelSecondary
                                  : widget.accentColor,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              isPinned
                                  ? 'Unpin bottleneck'
                                  : 'Pin bottleneck',
                              style: AppTheme.body.copyWith(
                                fontFamily: AppTheme.headingFont,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  InkWell(
                    key: const Key('bottleneck_action_edit'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(ctx).pop('edit'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.pencil,
                            size: 18,
                            color: AppTheme.labelSecondary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Edit bottleneck',
                            style: AppTheme.body,
                          ),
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

    if (action == 'pin' && widget.onTogglePin != null) {
      HapticFeedback.selectionClick();
      await widget.onTogglePin!(item, !isPinned);
    } else if (action == 'edit') {
      await _openPageEditor(existing: item);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    final active = widget.bottlenecks.where((b) => b.isActive).toList();
    final pinnedId = widget.pinnedBottleneckId;
    if (pinnedId != null) {
      final idx = active.indexWhere((b) => b.id == pinnedId);
      if (idx > 0) {
        final pinned = active.removeAt(idx);
        active.insert(0, pinned);
      }
    }

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(22, 6, 22, 56),
      children: [
        if (active.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 20),
            child: Text(
              'No bottlenecks yet.',
              style: AppTheme.subheadline.copyWith(
                color: AppTheme.labelSecondary,
              ),
            ),
          )
        else
          for (int i = 0; i < active.length; i++) ...[
            if (i > 0)
              Divider(
                key: Key('bottleneck_separator_$i'),
                height: 1,
                thickness: 0.5,
                color: AppTheme.isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
              ),
            ZenFadeSlideIn(
              index: i,
              child: _BottleneckBrutalistToggle(
                item: active[i],
                minutes: widget.dedicatedMinutesById[active[i].id] ?? 0,
                isExpanded: _expandedIds.contains(active[i].id),
                isSelectedForTimer:
                    widget.selectedBottleneckId == active[i].id,
                isPinned: pinnedId == active[i].id,
                accentColor: widget.accentColor,
                onTapItem: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (_expandedIds.contains(active[i].id)) {
                      _expandedIds.remove(active[i].id);
                    } else {
                      _expandedIds.add(active[i].id);
                    }
                  });
                },
                onLongPressItem: () => _openBottleneckActionsSheet(active[i]),
                onCollapse: () {
                  HapticFeedback.selectionClick();
                  setState(() => _expandedIds.remove(active[i].id));
                },
                onToggleNoteCheckbox: (lineIdx) =>
                    _toggleInlineNoteCheckbox(active[i], lineIdx),
                onToggleMilestone: (m, done) =>
                    widget.onToggleMilestone(active[i], m, done),
                onFocusNow: () => widget.onFocusNow(active[i]),
                onEdit: () => _openPageEditor(existing: active[i]),
                onOpenPhoto: _openPhotoViewer,
              ),
            ),
          ],
        // Row 8 inline actions: "+ Add new bottleneck" (admin only) + subtle "Invite" (owner/admin)
        if (widget.canAddBottleneck || widget.onInvite != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(
              children: [
                if (widget.canAddBottleneck)
                  ZenPressable(
                    key: const Key('add_bottleneck_fab'),
                    onTap: () => _openPageEditor(),
                    pressedScale: 0.97,
                    child: Text(
                      '+ Add new bottleneck',
                      style: AppTheme.subheadline.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ),
                if (widget.canAddBottleneck && widget.onInvite != null)
                  const Spacer(),
                if (widget.onInvite != null)
                  ZenPressable(
                    key: const Key('bottlenecks_invite_button'),
                    onTap: widget.onInvite,
                    pressedScale: 0.95,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.person_badge_plus,
                          size: 14.5,
                          color: AppTheme.labelSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Invite',
                          style: AppTheme.subheadline.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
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
    );
  }
}

class _BottleneckBrutalistToggle extends StatelessWidget {
  final BottleneckItem item;
  final int minutes;
  final bool isExpanded;
  final bool isSelectedForTimer;
  final bool isPinned;
  final Color accentColor;
  final VoidCallback onTapItem;
  final VoidCallback onLongPressItem;
  final VoidCallback onCollapse;
  final ValueChanged<int> onToggleNoteCheckbox;
  final void Function(BottleneckMilestone m, bool done) onToggleMilestone;
  final VoidCallback onFocusNow;
  final VoidCallback onEdit;
  final void Function(String path) onOpenPhoto;

  const _BottleneckBrutalistToggle({
    required this.item,
    required this.minutes,
    required this.isExpanded,
    required this.isSelectedForTimer,
    required this.isPinned,
    required this.accentColor,
    required this.onTapItem,
    required this.onLongPressItem,
    required this.onCollapse,
    required this.onToggleNoteCheckbox,
    required this.onToggleMilestone,
    required this.onFocusNow,
    required this.onEdit,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tight compact Row 8 toggle row: solid triangle + crisp underlined title + pin + dedicated time
        InkWell(
          key: Key('bottleneck_toggle_${item.id}'),
          onTap: onTapItem,
          onLongPress: onLongPressItem,
          splashColor: Colors.transparent,
          highlightColor: AppTheme.separator.withValues(alpha: 0.25),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GestureDetector(
                  key: Key('bottleneck_collapse_${item.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: isExpanded ? onCollapse : onTapItem,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 11, top: 2, bottom: 2),
                    child: SizedBox(
                      width: 12,
                      height: 12,
                      child: Center(
                        child: ZenToggleTriangle(
                          color: isPinned
                              ? accentColor
                              : AppTheme.labelPrimary,
                          expanded: isExpanded,
                          size: 8.5,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item.title,
                    style: AppBrand.isNow
                        ? AppTheme.editorialItalic.copyWith(
                            fontSize: 24,
                            height: 1.2,
                          )
                        : AppTheme.headline.copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.22,
                            height: 1.45,
                          ),
                  ),
                ),
                if (isPinned) ...[
                  const SizedBox(width: 8),
                  Icon(
                    CupertinoIcons.pin_fill,
                    key: Key('bottleneck_pin_icon_${item.id}'),
                    size: 13,
                    color: accentColor,
                  ),
                ],
                const SizedBox(width: 10),
                Text(
                  dedicatedLabel,
                  key: Key('bottleneck_time_${item.id}'),
                  style: AppTheme.caption1.copyWith(
                    fontFamily:
                        minutes > 0 ? AppTheme.headingFont : AppTheme.bodyFont,
                    fontWeight: minutes > 0 ? FontWeight.w500 : FontWeight.w400,
                    fontSize: 13,
                    color: minutes > 0
                        ? AppTheme.labelPrimary
                        : AppTheme.labelSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 210),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: isExpanded
              ? Padding(
                  // Indented cleanly under title; pure whitespace separation
                  padding: const EdgeInsets.fromLTRB(23, 10, 0, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        key: Key('bottleneck_preview_body_${item.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onEdit,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (item.solutionNotes.trim().isNotEmpty)
                              _InteractiveNotesBlock(
                                notes: item.solutionNotes,
                                onToggleLine: onToggleNoteCheckbox,
                              )
                            else
                              Text(
                                'Tap here to write notes or add deadlines.',
                                style: AppTheme.body.copyWith(
                                  fontSize: 15,
                                  height: 1.4,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),

                      if (item.photoPaths.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 72,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: item.photoPaths.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (_, idx) {
                              final path = item.photoPaths[idx];
                              return GestureDetector(
                                onTap: () => onOpenPhoto(path),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: ZenPhotoImage(
                                    pathOrUrl: path,
                                    width: 90,
                                    height: 72,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      // Inline deadlines separated purely by open whitespace (zero divider lines!)
                      if (item.milestones.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        Text(
                          'Deadlines',
                          style: AppTheme.caption1.copyWith(
                            fontSize: 12.5,
                            color: AppTheme.labelSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (int mi = 0; mi < item.milestones.length; mi++) ...[
                          if (mi > 0) const SizedBox(height: 12),
                          Builder(
                            builder: (_) {
                              final m = item.milestones[mi];
                              final days = m.daysUntilDue();
                              final overdue = !m.isCompleted && days < 0;
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onToggleMilestone(m, !m.isCompleted);
                                },
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        m.note,
                                        style: AppTheme.body.copyWith(
                                          fontSize: 15,
                                          color: m.isCompleted
                                              ? AppTheme.labelSecondary
                                              : AppTheme.labelPrimary,
                                          decoration: m.isCompleted
                                              ? TextDecoration.lineThrough
                                              : TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      _formatDateShort(m.dueDateKey),
                                      style: AppTheme.caption1.copyWith(
                                        fontSize: 13,
                                        color: AppTheme.labelSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (!m.isCompleted) ...[
                                      Text(
                                        ' · ',
                                        style: AppTheme.caption1.copyWith(
                                          fontSize: 13,
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                      Text(
                                        BottleneckMilestone.formatDaysLabel(
                                          days,
                                        ),
                                        style: AppTheme.caption1.copyWith(
                                          fontFamily: AppTheme.headingFont,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                          color: overdue
                                              ? AppTheme.systemRed
                                              : AppTheme.labelPrimary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ],

                      // Plain text action: Focus only
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _InlineActionLink(
                            key: Key('bottleneck_focus_${item.id}'),
                            label: 'Focus',
                            isPrimary: true,
                            color: AppBrand.isNow
                                ? AppTheme.nowOrange
                                : AppTheme.labelPrimary,
                            onTap: onFocusNow,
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
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 11),
                child: Icon(
                  isChecked
                      ? CupertinoIcons.check_mark_circled_solid
                      : CupertinoIcons.circle,
                  size: 16,
                  color: isChecked
                      ? AppTheme.labelPrimary
                      : AppTheme.labelSecondary,
                ),
              ),
              Expanded(
                child: Text(
                  text,
                  style: AppTheme.body.copyWith(
                    fontSize: 15,
                    color: isChecked
                        ? AppTheme.labelSecondary
                        : AppTheme.labelPrimary,
                    decoration: isChecked
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    height: 1.38,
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        raw,
        style: AppTheme.body.copyWith(
          fontSize: 15,
          color: AppTheme.labelPrimary,
          height: 1.4,
        ),
      ),
    );
  }
}

class _InlineActionLink extends StatelessWidget {
  final String label;
  final Color color;
  final bool isPrimary;
  final VoidCallback onTap;

  const _InlineActionLink({
    super.key,
    required this.label,
    required this.color,
    this.isPrimary = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ZenPressable(
      onTap: onTap,
      pressedScale: 0.94,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          label,
          style: AppTheme.subheadline.copyWith(
            fontFamily: isPrimary ? AppTheme.headingFont : AppTheme.bodyFont,
            fontSize: 14,
            fontWeight: isPrimary ? FontWeight.w500 : FontWeight.w400,
            color: color,
          ),
        ),
      ),
    );
  }
}
