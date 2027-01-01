import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/ui/screens/bottleneck_page_screen.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

/// Pure page-list for a chat's bottlenecks — zero toggles, zero inline preview.
/// Shows only each bottleneck's title (plus subtle separator); tapping opens its page.
class BottlenecksTabView extends StatefulWidget {
  final String habitName;
  final Color accentColor;
  final List<BottleneckItem> bottlenecks;
  final Map<String, int> dedicatedMinutesById;
  final String? selectedBottleneckId;
  final String? pinnedBottleneckId;
  final Future<void> Function(BottleneckItem item, bool pin)? onTogglePin;
  final Future<List<BottleneckCompletedEntry>> Function(BottleneckItem item)?
      loadCompletedTrackerNotes;
  final Future<BottleneckItem?> Function(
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
    this.loadCompletedTrackerNotes,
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
  @override
  bool get wantKeepAlive => true;

  Future<void> _openPageEditor({BottleneckItem? existing}) async {
    final trackerNotes = existing != null &&
            widget.loadCompletedTrackerNotes != null
        ? await widget.loadCompletedTrackerNotes!(existing)
        : const <BottleneckCompletedEntry>[];
    if (!mounted) return;

    BottleneckItem? liveItem = existing;
    final result = await Navigator.of(context).push<BottleneckPageResult>(
      CupertinoPageRoute(
        builder: (_) => BottleneckPageScreen(
          habitName: widget.habitName,
          accentColor: widget.accentColor,
          existing: existing,
          canArchive: widget.canArchive,
          canFocus: existing != null,
          completedTrackerNotes: trackerNotes,
          onAutoSave: (title, solutionNotes, photoPaths, milestones) async {
            final cleanTitle = title.trim();
            if (cleanTitle.isEmpty) return;
            if (liveItem == null) {
              liveItem = await widget.onCreate(
                cleanTitle,
                solutionNotes,
                photoPaths,
                milestones,
              );
            } else {
              await widget.onUpdate(
                liveItem!,
                cleanTitle,
                solutionNotes,
                photoPaths,
                milestones,
              );
            }
          },
        ),
      ),
    );
    if (result == null) return;
    if (result.archived && liveItem != null) {
      await widget.onArchive(liveItem!);
      return;
    }
    if (result.setOvercome != null && liveItem != null) {
      await widget.onToggleOvercome(liveItem!, result.setOvercome!);
      return;
    }
    if (!result.alreadySaved &&
        result.title.trim().isNotEmpty &&
        !result.discardChanges) {
      if (liveItem == null) {
        liveItem = await widget.onCreate(
          result.title,
          result.solutionNotes,
          result.photoPaths,
          result.milestones,
        );
      } else {
        await widget.onUpdate(
          liveItem!,
          result.title,
          result.solutionNotes,
          result.photoPaths,
          result.milestones,
        );
      }
    }
    if (result.focusNow && liveItem != null) {
      widget.onFocusNow(liveItem!);
    } else if (result.navigateToHome) {
      widget.onReturnHome?.call();
    } else if (result.switchToTracker) {
      widget.onSwitchToTracker?.call();
    }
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
                    key: const Key('bottleneck_action_focus'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(ctx).pop('focus'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.play_fill,
                            size: 16,
                            color: AppTheme.labelSecondary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Focus',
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
    } else if (action == 'focus') {
      widget.onFocusNow(item);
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
              child: InkWell(
                key: Key('bottleneck_row_${active[i].id}'),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _openPageEditor(existing: active[i]);
                },
                onLongPress: () => _openBottleneckActionsSheet(active[i]),
                splashColor: Colors.transparent,
                highlightColor: AppTheme.separator.withValues(alpha: 0.25),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          active[i].title,
                          style: AppBrand.isNow
                              ? AppTheme.editorialItalic.copyWith(
                                  fontSize: 26,
                                  height: 1.2,
                                )
                              : AppTheme.title2.copyWith(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: -0.4,
                                  height: 1.28,
                                ),
                        ),
                      ),
                      if (pinnedId == active[i].id) ...[
                        const SizedBox(width: 8),
                        Icon(
                          CupertinoIcons.pin_fill,
                          key: Key('bottleneck_pin_icon_${active[i].id}'),
                          size: 13,
                          color: widget.accentColor,
                        ),
                      ],
                      const SizedBox(width: 12),
                      Builder(
                        builder: (_) {
                          final mins =
                              widget.dedicatedMinutesById[active[i].id] ?? 0;
                          return Text(
                            BottleneckItem.formatDedicatedTime(mins),
                            key: Key('bottleneck_time_${active[i].id}'),
                            style: AppTheme.caption1.copyWith(
                              fontSize: 13.5,
                              fontWeight:
                                  mins > 0 ? FontWeight.w500 : FontWeight.w400,
                              color: mins > 0
                                  ? AppTheme.labelPrimary
                                  : AppTheme.labelTertiary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        // Inline actions: "+ Add new bottleneck" (admin only) + subtle "Invite" (owner/admin)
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
