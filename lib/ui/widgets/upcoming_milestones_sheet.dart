import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';

/// Calm hairline sheet showing every approaching deadline across all chats.
Future<UpcomingMilestoneEntry?> showUpcomingMilestonesSheet({
  required BuildContext context,
  required List<UpcomingMilestoneEntry> entries,
  required Future<void> Function(UpcomingMilestoneEntry entry) onToggleComplete,
}) {
  return showModalBottomSheet<UpcomingMilestoneEntry>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.systemBackground,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final items = List<UpcomingMilestoneEntry>.from(entries);
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                  const SizedBox(height: 18),
                  Text(
                    'Approaching deadlines',
                    style: AppBrand.isNow
                        ? AppTheme.editorialItalic.copyWith(fontSize: 26)
                        : AppTheme.title2,
                  ),
                  const SizedBox(height: 14),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'All clear. No pending deadlines.',
                        style: AppTheme.subheadline,
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 380),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 0.75,
                          thickness: 0.75,
                          color: AppTheme.separator,
                        ),
                        itemBuilder: (_, idx) {
                          final entry = items[idx];
                          final color = GoogleCalendarColors.byId(
                            entry.habit.calendarColorId,
                          ).color;
                          final isOverdue = entry.daysUntilDue < 0;
                          final dueLabel = BottleneckMilestone.formatDaysLabel(
                            entry.daysUntilDue,
                          );

                          return InkWell(
                            onTap: () => Navigator.of(ctx).pop(entry),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () async {
                                      HapticFeedback.selectionClick();
                                      await onToggleComplete(entry);
                                      if (!ctx.mounted) return;
                                      setSheetState(() {
                                        items.removeWhere(
                                          (e) =>
                                              e.milestone.id ==
                                              entry.milestone.id,
                                        );
                                      });
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: Icon(
                                        CupertinoIcons.circle,
                                        size: 19,
                                        color: AppTheme.labelTertiary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: color,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.milestone.note,
                                          style: AppTheme.headline.copyWith(
                                            fontSize: 14.5,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${entry.bottleneck.title} · ${entry.habit.name}',
                                          style: AppTheme.caption1,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    dueLabel,
                                    style: AppTheme.caption1.copyWith(
                                      fontFamily: AppTheme.headingFont,
                                      color: isOverdue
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
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
